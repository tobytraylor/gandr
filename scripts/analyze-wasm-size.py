#!/usr/bin/env python3
"""Compile controlled size probes; never replace the running prototype assets."""
from collections import defaultdict
import gzip
import hashlib
import json
from pathlib import Path
import re
import shutil
import struct
import subprocess

ROOT = Path(__file__).resolve().parent.parent
OUT = ROOT / 'build/size-analysis'
TOOL = ROOT / '.tools/goose-to-wasm-v2026.6-10-linux-x64'
OUT.mkdir(parents=True, exist_ok=True)
shutil.copyfile(ROOT / 'examples/interop/join.goose', OUT / 'join.goose')
original = (ROOT / 'examples/interop/app.goose').read_text()

def strip_diagnostics(source):
    return source[:source.index('export fn current_generation')] + '\nfn main() {}\n'

def receive_replacement(source, body):
    start = source.index('        var doc: json::Node')
    end = source.index('\n    } else {\n        host_text(selector, if size', start)
    return source[:start] + body + source[end:]

integer_body = '''        let v, valid = parse_int(raw);
        ok = valid;
        value = v;
        if ok {
            text_number(selector, value);
            if slot == 0 { last_first.clear(); last_first.append(raw); }
            else { last_second.clear(); last_second.append(raw); }
        } else { host_text(selector, "Invalid integer response"); }
'''
reader_body = '''        var label: u8[>..] = [];
        ok = decode_response(raw, label, value);
        if ok {
            var summary: u8[>..] = [];
            format(summary, label, ": ", value, " · ", raw.len, " bytes parsed in Goose");
            host_text(selector, summary);
            if slot == 0 { last_first.clear(); last_first.append(raw); }
            else { last_second.clear(); last_second.append(raw); }
        } else { host_text(selector, "Invalid response"); }
'''
reader_function = '''
fn decode_response(raw: const u8[:], label: u8[>..]&, value: i64&) -> bool {
    var r = json::reader(raw);
    var has_value = false;
    var has_label = false;
    var scratch: u8[>..] = [];
    json::each_member(r) { key =>
        if key == "value" { value = json::read_int(r); has_value = true; }
        else if key == "label" {
            let s = json::read_string(r, scratch);
            label.clear();
            label.append(s);
            has_label = true;
        } else { json::skip(r); }
    };
    return json::finish(r) && has_value && has_label;
}
'''
plain = receive_replacement(original, integer_body).replace('import json;\n', '')
reader = receive_replacement(original, reader_body) + reader_function
variants = {
    'empty': ('fn main() {}\n', 'Compiler/module floor; no application behavior.'),
    'scalar_counter': ('var count: i64 = 0;\nexport fn increment() -> i64 { count++; return count; }\nfn main() {}\n', 'Persistent scalar state, no DOM or formatting.'),
    'dom_counter': ('''import std;
extern fn host_text(selector: const u8[:], text: const u8[:]);
var count: i64 = 0;
export fn increment() -> i64 {
    count++;
    var text: u8[>..] = [];
    format(text, count);
    host_text("#count", text);
    return count;
}
fn main() {}
''', 'Persistent state, integer formatting, dynamic string and a DOM import.'),
    'unused_json_import': ('import json;\nfn main() {}\n', 'Check whether importing unused JSON retains its implementation.'),
    'unused_std_import': ('import std;\nfn main() {}\n', 'Check the static-data cost of an unused standard-library import.'),
    'dom_literal': ('''extern fn host_text(selector: const u8[:], text: const u8[:]);
export fn render() { host_text("#count", "Hello"); }
fn main() {}
''', 'DOM slice imports with a literal string, no std import or number formatting.'),
    'full': (original, 'Exact diagnostic application, unchanged.'),
    'no_diagnostics': (strip_diagnostics(original), 'Same UI and protocol, removing introspection exports and growth/bounds probes.'),
    'integer_protocol': (plain, 'Measurement-only alternate wire protocol: integer text instead of general JSON.'),
    'integer_protocol_no_diagnostics': (strip_diagnostics(plain), 'Integer wire protocol with diagnostic exports removed.'),
    'json_reader': (reader, 'Streaming standard-library JSON reader instead of building a general JSON node tree.'),
    'json_reader_no_diagnostics': (strip_diagnostics(reader) + reader_function, 'Streaming JSON reader with diagnostic exports removed.'),
}

def leb(data, at):
    value = shift = 0
    while True:
        byte = data[at]; at += 1
        value |= (byte & 127) << shift
        if byte < 128:
            return value, at
        shift += 7

def string(data, at):
    size, at = leb(data, at)
    return data[at:at + size].decode(), at + size

def inspect(data):
    sections = []
    functions = []
    exports = {}
    names = {}
    signatures = []
    data_segments = []
    at = 8
    for_imports = 0
    while at < len(data):
        begin = at
        kind = data[at]; at += 1
        size, at = leb(data, at)
        end = at + size
        section = {'id': kind, 'payload_bytes': size, 'total_bytes': end - begin}
        if kind == 0:
            name, p = string(data, at)
            section['name'] = name
            if name == 'name':
                while p < end:
                    sub = data[p]; p += 1
                    length, p = leb(data, p)
                    next_sub = p + length
                    if sub == 1:
                        count, p = leb(data, p)
                        for _ in range(count):
                            index, p = leb(data, p)
                            fname, p = string(data, p)
                            names[index] = fname
                    p = next_sub
        elif kind == 2:
            count, p = leb(data, at)
            for _ in range(count):
                _, p = string(data, p)
                _, p = string(data, p)
                ikind = data[p]; p += 1
                if ikind != 0:
                    raise ValueError('Probe parser currently expects function imports only')
                _, p = leb(data, p)
                for_imports += 1
        elif kind == 7:
            count, p = leb(data, at)
            for _ in range(count):
                name, p = string(data, p)
                ekind = data[p]; p += 1
                index, p = leb(data, p)
                if ekind == 0:
                    exports[name] = index
        elif kind == 3:
            count, p = leb(data, at)
            for _ in range(count):
                signature, p = leb(data, p)
                signatures.append(signature)
        elif kind == 10:
            count, p = leb(data, at)
            for ordinal in range(count):
                size, p = leb(data, p)
                functions.append({'index': for_imports + ordinal, 'body_bytes': size})
                p += size
        elif kind == 11:
            count, p = leb(data, at)
            for _ in range(count):
                flags, p = leb(data, p)
                assert flags == 0 and data[p] == 0x41
                offset, p = leb(data, p + 1)
                assert data[p] == 0x0b
                size, p = leb(data, p + 1)
                data_segments.append({'offset': offset, 'bytes': size,
                                      'sha256': hashlib.sha256(data[p:p + size]).hexdigest(),
                                      'preview': ''.join(chr(b) if 32 <= b < 127 else '.' for b in data[p:p + min(size, 70)])})
                p += size
        sections.append(section)
        at = end
    return {'sections': sections, 'functions': functions, 'exports': exports, 'names': names,
            'function_imports': for_imports, 'signatures': signatures, 'data_segments': data_segments}

def size_record(file):
    data = file.read_bytes()
    info = inspect(data)
    return {'bytes': len(data), 'gzip_bytes': len(gzip.compress(data, compresslevel=9, mtime=0)),
            'sha256': hashlib.sha256(data).hexdigest(), 'sections': info['sections'],
            'defined_functions': len(info['functions'])}

report = {'compiler': subprocess.check_output([str(TOOL / 'bin/goosew'), '--version'], text=True).strip(),
          'variants': {}, 'notes': ['Variants are controlled size experiments, not production replacements.',
              'Compressed sizes use gzip level 9. Module bytes exclude browser JavaScript.',
              'Removal deltas are marginal costs and need not be additive.']}
for name, (source, description) in variants.items():
    file = OUT / f'{name}.goose'
    file.write_text(source)
    command = [str(TOOL / 'bin/goosew'), str(file), '--stdlib', str(TOOL / 'stdlib-web'), '-O2',
               '--wasm-max-pages', '256', '--wasm-stats', str(OUT / f'{name}-stats.json'), '-o', str(OUT / f'{name}.wasm')]
    subprocess.run(command, cwd=ROOT, check=True)
    row = size_record(OUT / f'{name}.wasm')
    row['description'] = description
    report['variants'][name] = row
    print(f'{name:36} {row["bytes"]:8,} raw {row["gzip_bytes"]:8,} gzip', flush=True)

# --debug adds a name map. Read it only for function index attribution, and
# require identical function topology before mapping release body sizes.
named = OUT / 'full-named.wasm'
subprocess.run([str(TOOL / 'bin/goosew'), str(OUT / 'full.goose'), '--stdlib', str(TOOL / 'stdlib-web'),
                '-O2', '--debug', '-o', str(named)], cwd=ROOT, check=True)
release = inspect((OUT / 'full.wasm').read_bytes())
debug = inspect(named.read_bytes())
assert release['exports'] == debug['exports']
assert release['function_imports'] == debug['function_imports']
ordinary_count = release['exports']['_start'] - release['function_imports']
assert release['signatures'][:ordinary_count] == debug['signatures'][:ordinary_count]
stats = json.loads((OUT / 'full-stats.json').read_text())
source_by_name = defaultdict(set)
for f in stats['function_names']:
    source_by_name[f['name']].add(Path(f['source']).name)
grouped = defaultdict(int)
for f in release['functions']:
    name = debug['names'].get(f['index'], '<generated helper>')
    sources = source_by_name.get(name, set())
    source = next(iter(sources)) if len(sources) == 1 else '<generated or ambiguous>'
    f['name'] = name
    f['source'] = source
    grouped[source] += f['body_bytes']
report['release_functions'] = sorted(release['functions'], key=lambda f: -f['body_bytes'])
report['code_body_bytes_by_source'] = dict(grouped)
report['data_segments'] = sorted(release['data_segments'], key=lambda s: -s['bytes'])
report['notes'].append('Release body sizes are attributed using a debug name map after checking source-function signature order, import counts, and exported indexes. Debug adds extra abort helpers at the end; unnamed generated helpers are grouped separately.')
report['matches_running_prototype'] = (OUT / 'full.wasm').read_bytes() == (ROOT / 'build/public/app.wasm').read_bytes()
assert report['matches_running_prototype'], 'Analysis baseline differs from the deployed prototype'
stdlib = (TOOL / 'stdlib-web/std.goose').read_text()
table = stdlib[stdlib.index('const float_text::POW10_128:'):]
table = table[table.index('[', table.index('=')) + 1:table.index('];')]
table_bytes = b''.join(struct.pack('<Q', int(n, 16)) for n in re.findall(r'0x[0-9a-fA-F]+', table))
table_hash = hashlib.sha256(table_bytes).hexdigest()
report['identified_static_tables'] = [{'name': 'float_text::POW10_128', 'source': 'stdlib-web/std.goose',
    'bytes': len(table_bytes), 'sha256': table_hash,
    'matched_data_segment': any(s['sha256'] == table_hash for s in release['data_segments'])}]

optimizer = ROOT / '.tools/size-tools/node_modules/.bin/wasm-opt'
if optimizer.exists():
    report['optimizer'] = subprocess.check_output([str(optimizer), '--version'], text=True).strip()
    for name in ['full', 'no_diagnostics', 'json_reader_no_diagnostics', 'integer_protocol_no_diagnostics']:
        file = OUT / f'{name}-oz.wasm'
        subprocess.run([str(optimizer), str(OUT / f'{name}.wasm'), '-Oz', '--enable-multivalue',
                        '--enable-bulk-memory', '--enable-sign-ext', '--enable-nontrapping-float-to-int',
                        '-o', str(file)], check=True)
        row = size_record(file)
        row['description'] = f'Binaryen -Oz post-optimization of {name}; validation required separately.'
        report['variants'][f'{name}_oz'] = row
        print(f'{name + "_oz":36} {row["bytes"]:8,} raw {row["gzip_bytes"]:8,} gzip', flush=True)

target = ROOT / 'results/wasm-size-analysis.json'
target.write_text(json.dumps(report, indent=2) + '\n')
print(f'Report: {target}')

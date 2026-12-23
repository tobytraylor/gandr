#!/usr/bin/env python3
"""Nominal enum parameters in local synchronous helpers of async functions."""
from pathlib import Path
import hashlib
import json
import os
import re
import shutil
import subprocess

ROOT = Path(__file__).resolve().parents[1]
OUT = ROOT / 'build/async-sync-enum-helpers'
OUT.mkdir(parents=True, exist_ok=True)
SOURCE = ROOT / 'examples/async_imports/SyncEnum.gsx'
HELPER = ROOT / 'examples/async_imports/sync_enum_modes.goose'
SUPPORT = ROOT / 'examples/async/capabilities.goose'
WASM = ROOT / '.tools/goose-to-wasm-v2026.6-10-linux-x64'

def run(command, *, name, env=None):
    with (OUT / (name + '.log')).open('w') as stream:
        subprocess.run([str(x) for x in command], cwd=ROOT, stdout=stream,
                       stderr=subprocess.STDOUT, env=env, check=True)

def compile_source(source):
    return subprocess.run([str(ROOT / 'scripts/gsxc'), str(source), '--async', '--support',
                           str(SUPPORT), '--namespace', 'sync_enum_model', '--out', str(OUT)],
                          cwd=ROOT, text=True, capture_output=True)

result = compile_source(SOURCE)
(OUT / 'generation.log').write_text(result.stdout + result.stderr)
assert result.returncode == 0, result.stdout + result.stderr
# Standalone manifest does not currently expose function IDs. The generated
# dispatcher uses authored declaration order, including extern capabilities.
names = re.findall(r'\bfn\s+([A-Za-z_][A-Za-z0-9_]*)\s*\(', SOURCE.read_text())
consume = names.index('Consume')
# Discover the generated text-helper boundary for a malformed internal-frame
# probe; do not assume a frame slot or expression allocation order.
label_id = names.index('label')
app_id = names.index('App')
model_source = (OUT / 'sync_enum_model.goose').read_text()
blocks = re.findall(r'fn eval_(\d+)\(m:Program&,slot:i64\) -> bool \{(.*?)\n\}', model_source, re.S)
label_eval = [(int(expr), body) for expr, body in blocks if f'sync_frame_{label_id}(m,' in body]
assert len(label_eval) == 1, label_eval
label_expr, label_body = label_eval[0]
label_input = int(re.search(r'sync_frame_' + str(label_id) + r'\(m,m.frames\[slot\].values\[(\d+)\]\)', label_body).group(1))
label_output = int(re.search(r'm.frames\[slot\].ready\[(\d+)\]', label_body).group(1))
probe = OUT / 'conformance.goose'
probe.write_text(f'''import std;
import sync_enum_model;
import sync_enum_modes from "{HELPER.parent.as_posix()}";
import async_tasks from "{(ROOT / 'packages/runtime/tasks').as_posix()}";
namespace q=async_tasks;
fn starts(m:sync_enum_model::Program&, out:q::Work[>..]&) {{
    out.clear(); loop {{ let item,ok=q::take_work(m.scope); if !ok {{ break; }}
        if item.kind==q::START {{ out.push(item); }}
    }}
}}
fn main() {{
    var m=sync_enum_model::begin(7); var work:q::Work[>..]=[]; starts(m,work);
    assert(work.len==1 && work[0].request.key==7);
    assert(sync_enum_model::complete(m,work[0].ticket,200,"11")); starts(m,work);
    assert(work.len==1 && work[0].request.key==8 && m.outcome.status==q::PENDING);
    assert(sync_enum_model::complete(m,work[0].ticket,200,"5"));
    assert(m.outcome.status==q::SUCCEEDED && m.outcome.value==62);
    var cold=sync_enum_model::begin(7); starts(cold,work); assert(work.len==1 && work[0].request.key==7);
    assert(sync_enum_model::complete(cold,work[0].ticket,200,"-11")); starts(cold,work); assert(work.len==1 && work[0].request.key==8);
    assert(sync_enum_model::complete(cold,work[0].ticket,200,"5")); assert(cold.outcome.status==q::SUCCEEDED && cold.outcome.value==39);
    for mode in 2 {{
        var consumer=sync_enum_model::begin_function({consume},mode); starts(consumer,work);
        assert(work.len==1 && work[0].request.key==1);
        assert(sync_enum_model::complete(consumer,work[0].ticket,200,"3"));
        assert(consumer.outcome.status==q::SUCCEEDED && consumer.outcome.value==13+10*mode);
    }}
    for bad in [-1 as i64,2,99] {{
        var invalid=sync_enum_model::begin_function({consume},bad); starts(invalid,work);
        assert(invalid.outcome.status==q::FAILED && invalid.outcome.error.kind==q::INVALID && work.len==0);
    }}
    var malformed=sync_enum_model::begin(7); starts(malformed,work);
    assert(work.len==1); assert(sync_enum_model::complete(malformed,work[0].ticket,200,"11")); starts(malformed,work); assert(work.len==1);
    var active:i64=-1; for frame,index in malformed.frames {{ if frame.active && frame.function=={app_id} {{ active=index; }} }} assert(active>=0);
    malformed.frames[active].values[{label_input}]=99; malformed.frames[active].ready[{label_input}]=true; malformed.frames[active].ready[{label_output}]=false;
    let count=malformed.payloads.count; let used=malformed.payloads.used;
    assert(!sync_enum_model::eval_{label_expr}(malformed,active));
    assert(malformed.outcome.status==q::FAILED && malformed.outcome.error.kind==q::INVALID);
    assert(malformed.payloads.count==count && malformed.payloads.used==used && !malformed.frames[active].ready[{label_output}]);
    print("PASS synchronous enum helper parameters: two waits, bool/integer/text results, cold/warm and invalid tags");
}}
''')
run([ROOT / 'scripts/goose', 'build', '--debug', '-o', OUT / 'conformance', probe], name='native-build')
run([OUT / 'conformance'], name='native-run')
run([WASM / 'bin/goosew', probe, '--stdlib', WASM / 'stdlib-web', '-O2', '-o', OUT / 'conformance.wasm'], name='wasm-build')
runner = OUT / 'runner.mjs'
runner.write_text('''import assert from 'node:assert/strict';
import {readFileSync} from 'node:fs';
import {createGooseImports} from '../../packages/browser/vendor/runtime.js';
import {createMemoryAccess} from '../../packages/browser/vendor/memory.js';
const state={memory:null,memory64:false,reserve:null};const memory=createMemoryAccess(state);let output='';
const instance=new WebAssembly.Instance(new WebAssembly.Module(readFileSync(process.env.GANDR_SYNC_ENUM_WASM)),{
 goose:createGooseImports(memory,{writeStdout:b=>output+=new TextDecoder().decode(b),writeStderr:b=>{throw Error(new TextDecoder().decode(b));}}),env:{}});
state.memory=instance.exports.memory;state.reserve=instance.exports['goose.reserve'];instance.exports._start();
assert.match(output,/PASS synchronous enum helper parameters/);console.log(output.trim());
''')
run(['node', runner], name='wasm-run', env=dict(os.environ, GANDR_SYNC_ENUM_WASM=str(OUT / 'conformance.wasm')))

# Direct component calls retain nominal enum values at their typed boundary.
view_out = OUT / 'view'
view_out.mkdir(exist_ok=True)
run([ROOT / 'scripts/gsxc', ROOT / 'examples/async_imports/SyncEnumView.gsx',
     '--async-view', '--functions', SOURCE, '--support', SUPPORT,
     '--support-namespace', 'async_support', '--namespace', 'sync_enum_view', '--out', view_out], name='view-generate')
view_fields = {field['name']: index for index, field in enumerate(json.loads((view_out / 'manifest.json').read_text())['fields'])}
view_probe = view_out / 'conformance.goose'
view_probe.write_text(f'''import std;
import sync_enum_view; import sync_enum_view_owner;
import sync_enum_modes from "{HELPER.parent.as_posix()}";
import async_tasks from "{(ROOT / 'packages/runtime/tasks').as_posix()}";
import async_tasks.async_values;namespace av=async_values;namespace q=async_tasks;
fn main() {{
 var m=sync_enum_view_owner::begin();let first,ok=sync_enum_view_owner::take_work(m);assert(ok && first.kind==q::START && first.request.key==1);
 assert(sync_enum_view_owner::complete(m,first.ticket,200,"11"));let second,ready=sync_enum_view_owner::take_work(m);assert(ready && second.kind==q::START && second.request.key==2);
 assert(sync_enum_view_owner::complete(m,second.ticket,200,"5"));assert(m.status==q::SUCCEEDED);
 assert(m.published.v{view_fields['result']}==62);assert(m.published.v{view_fields['mode']}==sync_enum_modes::Mode.warm);assert(av::view(m.published.v{view_fields['caption']})=="warm π");assert(m.published.v{view_fields['warm']}==1);assert(sync_enum_view::valid(m.published));
 print("PASS typed enum helpers in async-view source memos and owner completion");sync_enum_view_owner::dispose(m);
}}
''')
run([ROOT / 'scripts/goose', 'build', '--debug', '-o', view_out / 'conformance', view_probe], name='view-native-build')
run([view_out / 'conformance'], name='view-native-run')
run([WASM / 'bin/goosew', view_probe, '--stdlib', WASM / 'stdlib-web', '-O2', '-o', view_out / 'conformance.wasm'], name='view-wasm-build')
view_runner = OUT / 'view-runner.mjs'
view_runner.write_text(runner.read_text().replace('/PASS synchronous enum helper parameters/', '/PASS typed enum helpers in async-view/'))
run(['node', view_runner], name='view-wasm-run', env=dict(os.environ, GANDR_SYNC_ENUM_WASM=str(view_out / 'conformance.wasm')))

def inventory():
    return {p.relative_to(OUT).as_posix():hashlib.sha256(p.read_bytes()).hexdigest()
            for p in OUT.rglob('*') if p.is_file()}

saved = inventory()
negative = ROOT / 'build/async-sync-enum-negative'
(negative / 'modes').mkdir(parents=True, exist_ok=True)
shutil.copy2(HELPER, negative / 'modes/sync_enum_modes.goose')
for label, replacement in [('nominal', 'sync_enum_modes::OtherMode.warm'), ('integer', '1')]:
    source = negative / (label + '.gsx')
    source.write_text(SOURCE.read_text().replace('"./sync_enum_modes"', '"./modes"')
                      .replace('relay(false, mode)', f'relay(false, {replacement})', 1))
    rejected = compile_source(source)
    (negative / (label + '.log')).write_text(rejected.stdout + rejected.stderr)
    assert rejected.returncode != 0, label
    assert 'async function argument type does not match its declaration' in rejected.stderr, rejected.stderr
    assert inventory() == saved, f'{label} changed prior valid outputs'
source = negative / 'wrong-return.gsx'
source.write_text(SOURCE.read_text().replace('"./sync_enum_modes"', '"./modes"')
                  .replace('if enabled { return sync_enum_modes::Mode.warm; }',
                           'if enabled { return sync_enum_modes::OtherMode.warm; }'))
rejected = compile_source(source)
(negative / 'wrong-return.log').write_text(rejected.stdout + rejected.stderr)
assert rejected.returncode != 0 and 'synchronous helper return type does not match its declaration' in rejected.stderr, rejected.stderr
assert inventory() == saved, 'wrong nominal return changed prior outputs'
source = negative / 'wrong-imported-enum.gsx'
source.write_text(SOURCE.read_text().replace('"./sync_enum_modes"', '"./modes"')
                  .replace('sync_enum_modes::flip(mode)', 'sync_enum_modes::flip(sync_enum_modes::OtherMode.warm)', 1))
rejected = compile_source(source)
(negative / 'wrong-imported-enum.log').write_text(rejected.stdout + rejected.stderr)
assert rejected.returncode != 0 and 'imported helper argument type does not match its declaration' in rejected.stderr, rejected.stderr
assert inventory() == saved, 'wrong imported enum changed prior outputs'

# Empty enums remain legal metadata, but cannot cross a function boundary.
helper_copy = negative / 'modes/sync_enum_modes.goose'
helper_copy.write_text(HELPER.read_text() + '\nenum Empty {}\n')
unused = negative / 'unused-empty.gsx'
unused.write_text(SOURCE.read_text().replace('"./sync_enum_modes"', '"./modes"'))
unused_out = negative / 'unused-out'
accepted = subprocess.run([str(ROOT / 'scripts/gsxc'), str(unused), '--async',
                           '--support', str(SUPPORT), '--out', str(unused_out)],
                          cwd=ROOT, text=True, capture_output=True)
assert accepted.returncode == 0, accepted.stdout + accepted.stderr
for label, declaration in [
    ('empty-parameter', 'fn empty(value: sync_enum_modes::Empty) -> i64 { return 0; }'),
    ('empty-result', 'fn empty() -> sync_enum_modes::Empty { return sync_enum_modes::Mode.cold; }'),
]:
    source = negative / (label + '.gsx')
    source.write_text(unused.read_text() + '\n' + declaration + '\n')
    rejected = subprocess.run([str(ROOT / 'scripts/gsxc'), str(source), '--async',
                               '--support', str(SUPPORT), '--namespace', 'sync_enum_model',
                               '--out', str(OUT), '--diagnostics', 'json'],
                              cwd=ROOT, text=True, capture_output=True)
    (negative / (label + '.json')).write_text(rejected.stdout)
    assert rejected.returncode != 0 and not rejected.stderr, rejected.stdout + rejected.stderr
    diagnostic = json.loads(rejected.stdout)
    assert diagnostic['code'] == 'GANDR-M004', diagnostic
    assert diagnostic['message'] == 'empty enum cannot be used in a GSX function signature', diagnostic
    assert diagnostic['location']['file'] == str(source), diagnostic
    assert 'declare at least one enum member' in diagnostic['hint'], diagnostic
    assert inventory() == saved, label + ' changed valid outputs'
report = {'status':'passed','nativeAndActualWasm':True,'asyncViewNativeAndWasm':True,'expectedResult':62,'coldResult':39,'zeroArgumentEnumResult':True,
          'enumVariants':[0,1],'invalidTags':[-1,2,99],'nominalRejection':True,
          'malformedTextCallStopsBeforeAllocation':True,'emptySignatureRejection':True,'unusedEmptyMetadata':True,'integerRejection':True,'nominalResultRejection':True,'importedNestedEnumHelpers':True,'importedNominalRejection':True,'enumHelperResult':True,'priorOutputPreserved':True,
          'sourceSha256':hashlib.sha256(SOURCE.read_bytes()).hexdigest(),
          'scope':'defined local synchronous helpers and ordinary scalar/enum Goose calls; imported text/record and RPC gates unchanged'}
(OUT / 'report.json').write_text(json.dumps(report, indent=2)+'\n')
print('PASS native/Wasm synchronous enum helper parameters and nominal output-preserving rejection')

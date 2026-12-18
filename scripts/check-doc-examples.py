#!/usr/bin/env python3
"""Independent failure/provenance checks for the Goose-written documentation tool."""
from pathlib import Path
import hashlib
import json
import os
import subprocess
import tempfile

ROOT = Path(__file__).resolve().parents[1]
TOOL = Path(os.environ.get("GANDR_DOC_TOOL", str(ROOT/"scripts/gsdoc")))
checks = []
def check(name):
    checks.append(name)
    print('PASS documentation:', name, flush=True)

def call(*args):
    return subprocess.run(list(map(str, args)), cwd=ROOT, capture_output=True, text=True)

with tempfile.TemporaryDirectory(prefix='doc-checks-', dir=ROOT/'build') as temp:
    directory = Path(temp)
    number = 0
    def extraction(text, suffix='.md', inline=None):
        global number
        number += 1
        source = directory/f'source-{number}{suffix}'
        source.write_text(text)
        registry = directory/f'registry-{number}.json'
        registry.write_text(json.dumps({'version': 1, 'files': [str(source)], 'inline': inline or []}))
        out = directory/f'extract-{number}'
        result = call(TOOL, 'extract', registry, out)
        return result, out, source, registry

    meta = json.dumps({'id': 'example', 'mode': 'run'})
    program = 'import std;\nfn main() { print("🦆"); }\n'
    text = f'# Heading\n\n```goose {meta}\n{program}```\n\n```output\n🦆\n```\n'
    result, out, source, registry = extraction(text)
    assert result.returncode == 0, result.stderr
    plan = json.loads((out/'plan.json').read_text())
    case = plan['cases'][0]
    assert case['body'] == program and case['line'] == 4 and case['stdout'] == '🦆\n'
    assert case['sourceSha256'] == hashlib.sha256(source.read_bytes()).hexdigest()
    assert [step['kind'] for step in case['commands']] == ['build', 'execute']
    check('original Markdown bytes, Unicode output, line location, hash and process plan agree')

    invalid = [
        ('unclassified fence', '```goose\nfn main() {}\n```\n', 'unclassified'),
        ('missing id', '```goose {"mode":"compile"}\nfn main() {}\n```\n', 'missing string'),
        ('unknown mode', '```goose {"id":"a","mode":"guess"}\ntext\n```\n', 'mode must'),
        ('reasonless skip', '```goose {"id":"a","mode":"skip"}\ntext\n```\n', 'reason'),
        ('unchecked rejection', '```goose {"id":"a","mode":"reject"}\ntext\n```\n', 'diagnostic'),
        ('unknown metadata', '```goose {"id":"a","mode":"compile","typo":true}\ntext\n```\n', 'unknown metadata'),
        ('duplicate metadata', '```goose {"id":"a","id":"b","mode":"compile"}\ntext\n```\n', 'duplicate metadata'),
        ('duplicate ids', text+text, 'duplicate example id'),
        ('unclosed fence', '```goose '+meta+'\n'+program, 'unclosed'),
        ('orphan output', '```output\n42\n```\n', 'output fence'),
        ('compile output assertion', '```goose {"id":"a","mode":"compile"}\nfn main() {}\n```\n```output\n42\n```\n', 'non-run'),
    ]
    for name, data, message in invalid:
        result, *_ = extraction(data)
        assert result.returncode == 2 and message in result.stderr, (name, result.stdout, result.stderr)
        check(name+' fails extraction')

    outer = '````markdown\n```goose\nnot code\n```\n````\n'+text.replace('```', '~~~')
    result, out, *_ = extraction(outer.replace('\n', '\r\n'))
    assert result.returncode == 0 and len(json.loads((out/'plan.json').read_text())['cases']) == 1
    check('longer outer fences, tilde fences and CRLF keep the intended block boundary')

    comments = '\n'.join('/// '+line for line in text.splitlines())+'\nfn main() {}\n'
    result, out, *_ = extraction(comments, '.goose')
    assert result.returncode == 0 and json.loads((out/'plan.json').read_text())['cases'][0]['stdout'] == '🦆\n'
    block = '/**\n'+''.join(' * '+line+'\n' for line in text.splitlines())+' */\nfn main() {}\n'
    result, out, *_ = extraction(block, '.goose')
    assert result.returncode == 0 and json.loads((out/'plan.json').read_text())['cases'][0]['body'] == program
    check('line and block documentation comments preserve code and output after decoration removal')

    fake = 'let value = "/// ```goose not metadata";\n'+comments
    result, out, *_ = extraction(fake, '.goose')
    assert result.returncode == 0 and len(json.loads((out/'plan.json').read_text())['cases']) == 1
    check('comment-looking text inside a quoted string is not a documentation example')

    inline = 'fn App() { return (<code class="language-gsx">{"fn App() { return (<p>Hi</p>); }"}</code>); }'
    result, *_ = extraction(inline, '.gsx')
    assert result.returncode == 2 and 'unclassified inline' in result.stderr
    check('inline website code without a verification association fails')

    def run_example(body, mode='run', **fields):
        metadata = {'id': 'case', 'mode': mode, **fields}
        result, out, source, registry = extraction('```goose '+json.dumps(metadata)+'\n'+body+'\n```\n')
        assert result.returncode == 0, result.stderr
        report = directory/f'run-{source.stem}.json'
        result = call('python3', ROOT/'scripts/test-doc-examples.py', '--registry', registry, '--report', report)
        return result, json.loads(report.read_text()), source, registry

    result, report, source, registry = run_example(program, stdout='🦆\n')
    assert result.returncode == 0 and report['passed'] == 1
    baseline_report = report
    check('a documented native program really builds, executes and matches exact output')
    result, report, *_ = run_example(program, stdout='wrong\n')
    assert result.returncode == 1 and 'stdout differs' in result.stderr
    check('changed expected output fails the runner')
    result, report, *_ = run_example('fn main( {', mode='compile')
    assert result.returncode == 1 and report['failed'] == 1
    check('invalid syntax cannot pass a compile example')
    result, report, *_ = run_example('fn main( {', mode='reject', diagnostic='error')
    assert result.returncode == 0
    result, report, *_ = run_example(program, mode='reject', diagnostic='error')
    assert result.returncode == 1
    result, report, *_ = run_example('fn main( {', mode='reject', diagnostic='NONEXISTENT_DIAGNOSTIC')
    assert result.returncode == 1
    check('expected failures require both actual rejection and the intended diagnostic')

    # Complete registry snippets must execute from their authored location.
    # This keeps relative Goose imports working while retaining an exact
    # generated snapshot for display and hashing.
    helper_dir = directory/'relative-helper'
    helper_dir.mkdir()
    helper = helper_dir/'helper.goose'
    helper.write_text('namespace helper;\nfn answer() { return 7; }\n')
    source = directory/'relative-source.goose'
    source.write_text('import std;\nimport helper from "./relative-helper";\nfn main() { print(helper::answer()); }\n')
    registry = directory/'relative-registry.json'
    registry.write_text(json.dumps({'version': 1, 'files': [], 'inline': [], 'snippets': [{
        'id': 'relative-source', 'file': str(source), 'mode': 'run',
        'component': 'DocRelativeSource', 'stdout': '7\n'}]}))
    out = directory/'relative-extract'
    result = call(TOOL, 'extract', registry, out)
    assert result.returncode == 0, result.stderr
    plan = json.loads((out/'plan.json').read_text())
    relative_case = plan['cases'][0]
    assert relative_case['compileSource'] == str(source)
    assert relative_case['commands'][0]['argv'][-1] == str(source)
    assert Path(relative_case['input']).read_text() == source.read_text()
    report = directory/'relative-report.json'
    result = call('python3', ROOT/'scripts/test-doc-examples.py', '--registry', registry, '--report', report)
    assert result.returncode == 0, result.stderr
    original = source.read_bytes()
    source.write_bytes(original+b'// changed after extraction\n')
    verified = json.loads(report.read_text())
    result = call(TOOL, 'verify', verified['plan'], verified['observations'])
    assert result.returncode == 1 and 'source changed' in result.stderr
    source.write_bytes(original)
    check('complete Goose snippets compile at the canonical path with relative imports and reject source edits')

    plan_path = Path(baseline_report['plan'])
    observations_path = Path(baseline_report['observations'])
    plan = json.loads(plan_path.read_text())
    case = plan['cases'][0]
    original = Path(case['file']).read_bytes()
    Path(case['file']).write_bytes(original+b'\nchanged\n')
    result = call(TOOL, 'verify', plan_path, observations_path)
    assert result.returncode == 1 and 'source changed' in result.stderr
    Path(case['file']).write_bytes(original)
    original = Path(case['input']).read_bytes()
    Path(case['input']).write_bytes(original+b'// changed\n')
    result = call(TOOL, 'verify', plan_path, observations_path)
    assert result.returncode == 1 and 'input changed' in result.stderr
    Path(case['input']).write_bytes(original)
    check('stale documentation and modified compiler inputs invalidate otherwise successful observations')

    observations = json.loads(observations_path.read_text())
    saved = observations_path.read_bytes()
    observations['cases'][0]['steps'].pop()
    observations_path.write_text(json.dumps(observations))
    result = call(TOOL, 'verify', plan_path, observations_path)
    assert result.returncode == 1 and 'missing required' in result.stderr
    observations_path.write_bytes(saved)
    observations = json.loads(saved)
    observations['cases'][0]['steps'][-1]['status'] = 'timeout'
    observations_path.write_text(json.dumps(observations))
    result = call(TOOL, 'verify', plan_path, observations_path)
    assert result.returncode == 1 and 'timed-out' in result.stderr
    observations_path.write_bytes(saved)
    native = Path(case['directory'])/'native'
    native.unlink()
    result = call(TOOL, 'verify', plan_path, observations_path)
    assert result.returncode == 1 and 'no native artifact' in result.stderr
    check('missing execution, timeout status and missing artifacts cannot pass from exit codes alone')

    result, _, _, limit_registry = extraction('```goose {"id":"limit","mode":"run"}\nfn main() { loop {} }\n```\n')
    assert result.returncode == 0
    result = call('python3', ROOT/'scripts/test-doc-examples.py', '--registry', limit_registry,
                  '--timeout', '2', '--report', directory/'timeout.json')
    assert result.returncode == 1 and 'timed-out' in result.stderr
    check('a real nonterminating program is killed at its deadline')
    result, _, _, limit_registry = extraction('```goose {"id":"limit","mode":"run"}\nimport std;\nfn main() { loop { print("output"); } }\n```\n')
    assert result.returncode == 0
    result = call('python3', ROOT/'scripts/test-doc-examples.py', '--registry', limit_registry,
                  '--report', directory/'output-limit.json')
    limited = json.loads((directory/'output-limit.json').read_text())
    observed = json.loads(Path(limited['observations']).read_text())
    assert result.returncode == 1 and observed['cases'][0]['steps'][-1]['status'] == 'output-limit'
    check('a real excessive-output program is stopped and cannot pass')

    publication = directory/'published.gsx'
    publication.write_text('previous verified output')
    result, _, _, bad_registry = extraction('```goose {"id":"bad","mode":"compile"}\nfn main( {\n```\n')
    assert result.returncode == 0
    result = call('python3', ROOT/'scripts/test-doc-examples.py', '--registry', bad_registry,
                  '--site-output', publication, '--report', directory/'unpublished.json')
    assert result.returncode == 1 and publication.read_text() == 'previous verified output'
    check('failed verification preserves the previously published site code')

    # The live site counter must be emitted as both executable GSX and displayed
    # code from one authored file, and the same source is used by the docs page.
    report_name = os.environ.get('GANDR_DOC_RESULTS_DIR','build') + ('/documentation-sanitizer-examples.json' if os.environ.get('GANDR_DOC_TOOL') else '/documentation-examples.json')
    result = call('python3', ROOT/'scripts/test-doc-examples.py', '--report', report_name,
                  '--site-output', publication)
    assert result.returncode == 0, result.stderr
    actual = json.loads((ROOT/report_name).read_text())
    plan = json.loads(Path(actual['plan']).read_text())
    assert actual['passed'] == sum(c['mode']!='skip' for c in plan['cases']) and actual['failed']==0
    assert actual['skipped'] == sum(c['mode']=='skip' for c in plan['cases'])
    assert {'first-counter','documentation-native-output'} <= {c['id'] for c in plan['cases']}
    counter = next(c for c in plan['cases'] if c['id']=='doc-hero-counter')
    boolean = next(c for c in plan['cases'] if c['id']=='doc-bool-callbacks')
    assert boolean['body'] == (ROOT/'examples/reactivity/examples/BoolCallbacks.gsx').read_text()
    display = (Path(actual['plan']).parent/'snippets.gsx').read_text()
    assert counter['body'] == (ROOT/counter['file']).read_text()
    assert counter['body'] in display and json.dumps(counter['body'], ensure_ascii=False) in display
    assert json.dumps(boolean['body'], ensure_ascii=False) in display
    assert '<Counter />' in (ROOT/'website/components.gsx').read_text()
    assert '"ref":"ExampleIntroCounterPlayer"' in (ROOT/'docs/learn/index.md').read_text()
    assert publication.read_text() == display
    check('the real documentation inventory, boolean callback source and shared live/display counter verify end to end')

    wasm = Path(counter['directory'])/'client.wasm'
    original = wasm.read_bytes()
    wasm.write_bytes(b'invalid header')
    result = call(TOOL, 'verify', actual['plan'], actual['observations'])
    assert result.returncode == 1 and 'Wasm header' in result.stderr
    wasm.write_bytes(original)
    result = call(TOOL, 'verify', actual['plan'], actual['observations'])
    assert result.returncode == 0
    check('a claimed successful Wasm build also requires an actual valid artifact')

(ROOT/(os.environ.get('GANDR_DOC_RESULTS_DIR','build')+('/documentation-sanitizer-checks.json' if os.environ.get('GANDR_DOC_TOOL') else '/documentation-checks.json'))).write_text(json.dumps({'checks': checks, 'count': len(checks)}, indent=2)+'\n')
print(f'{len(checks)} documentation checks passed.')

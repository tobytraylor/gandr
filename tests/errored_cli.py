#!/usr/bin/env python3
"""Focused compiler contract checks for the first typed Errored boundary slice."""
from pathlib import Path
import json
import subprocess

ROOT = Path(__file__).resolve().parents[1]
OUT = ROOT / 'build/errored/cli'
OUT.mkdir(parents=True, exist_ok=True)
checks = []

BASE = '''
fn Failure(error: FailureInfo, reset: fn()) {
    return (<div role="alert"><p>{error.message}</p><button onClick={() => reset()}>Retry</button></div>);
}
fn Panel(input: i64) { signal result = loadPair(input); return (<p>{result}</p>); }
fn App() { signal input = 3; return (<Errored fallback={Failure}><Panel input={input} /></Errored>); }
'''


def compile_source(name, source, async_view=True, *, diagnostics=None):
    file = OUT / (name + '.gsx')
    file.write_text(source)
    command = [str(ROOT / 'scripts/gsxc'), str(file)]
    if async_view:
        command += ['--async-view']
    if diagnostics is not None:
        command += ['--diagnostics', diagnostics]
    command += [
        '--functions', 'examples/async/Parallel.gsx',
        '--support', 'build/errored/capabilities.input.goose',
        '--support-namespace', 'errored_support',
        '--namespace', 'errored_model', '--out', str(OUT / name),
    ]
    result = subprocess.run(command, cwd=ROOT, capture_output=True, text=True)
    (OUT / (name + '.log')).write_text(result.stdout + result.stderr)
    return result


def reject(name, source, diagnostic, async_view=True):
    result = compile_source(name, source, async_view)
    assert result.returncode != 0 and diagnostic in result.stderr, (name, result.stdout, result.stderr)
    checks.append(name)


def main():
    result = compile_source('valid', BASE)
    assert result.returncode == 0, result.stderr
    manifest = json.loads((OUT / 'valid/manifest.json').read_text())
    assert manifest['profile'] == 'async-view-errored-v1'
    assert len(manifest.get('errored', [])) == 1
    checks.append('one Errored boundary emits typed ownership metadata')

    reject('fallback-declarations', BASE.replace('return (<div role="alert">', 'signal local = 0; return (<div role="alert">'), 'no declarations')
    reject('fallback-effects', BASE.replace('return (<div role="alert">', 'effect(1) { value => print(value); } return (<div role="alert">'), 'no declarations')
    output = OUT / 'valid'
    def snapshot():
        return {path.relative_to(output): path.read_bytes() for path in output.rglob('*') if path.is_file()}

    before = snapshot()

    def reject_location(source, file, line, token, message):
        result = compile_source('valid', source, diagnostics='json')
        assert result.returncode == 1 and not result.stderr, result.stdout + result.stderr
        diagnostic = json.loads(result.stdout)
        text = file.read_text().splitlines()[line - 1]
        column = text.index(token) + 1
        assert diagnostic['message'] == message, diagnostic
        assert diagnostic['location'] == {'file': str(file), 'line': line, 'column': column,
                                          'columnUnit': 'unicode-codepoint'}, diagnostic
        assert diagnostic['excerpt'] == {'text': text, 'caretColumn': column,
                                         'columnUnit': 'unicode-codepoint'}, diagnostic
        assert snapshot() == before

    unknown = BASE.replace('fallback={Failure}', 'fallback={MissingFailure}')
    reject_location(unknown, OUT / 'valid.gsx', 6, 'MissingFailure', 'unknown Errored fallback component')
    checks.append('unknown fallback points to the authored reference')

    imported = OUT / 'Failure.gsx'
    imported.write_bytes('fn Failure(/* 🦆 */ error: i64, reset: fn()) { return <div>{error}</div>; }\r\n'.encode())
    imported_main = 'import.Failure;\n' + BASE[BASE.index('fn Panel'):]
    reject_location(imported_main, imported, 1, 'i64',
                    'Errored fallback parameters must be (error: FailureInfo, reset: fn())')
    checks.append('imported fallback points to the declared type and retains prior output')
    reject('fallback-reset-name', BASE.replace('reset: fn()', 'retry: fn()'), 'fallback parameters')
    reject('unknown-error-member', BASE.replace('error.message', 'error.private'), 'only category, code and message')
    reject('fallback-write', BASE.replace('reset()', 'input++'), 'may only call reset')
    reject('fallback-nested-component', BASE.replace('<p>{error.message}</p>', '<Panel input={1} />'), 'only intrinsic HTML')
    wrapper = 'fn Wrapped(input: i64) { return (<Errored fallback={Failure}><Panel input={input} /></Errored>); }\n'
    r=compile_source('nested-wrapper',wrapper + BASE.replace('<Panel input={input} /></Errored>', '<Wrapped input={input} /></Errored>'));assert r.returncode==0,r.stderr;assert json.loads((OUT/'nested-wrapper/manifest.json').read_text())['format']==16;checks.append('nested-wrapper')
    r=compile_source('under-loading-wrapper',wrapper + BASE.replace('<Errored fallback={Failure}><Panel input={input} /></Errored>', '<Loading fallback={<p>Wait</p>}><Wrapped input={input} /></Loading>'));assert r.returncode==0,r.stderr;checks.append('under-loading-wrapper')
    show = '<Show when={input > 0}><Panel input={input} /></Show>'
    for position in ('before','after'):
        mark='<Errored fallback={Failure}><Panel input={input} /></Errored>'
        name = 'show-' + position
        result = compile_source(name, BASE.replace(mark, '<main>' + (show + mark if position == 'before' else mark + show) + '</main>'))
        assert result.returncode == 0, result.stdout + result.stderr
        manifest = json.loads((OUT / name / 'manifest.json').read_text())
        assert (manifest['format'], manifest['componentOwnership']) == (9, 5), manifest
        checks.append(name + '-composes-with-errored')
    accepted=BASE.replace('error.message', 'info.message').replace('error: FailureInfo', 'info: FailureInfo').replace('<p>{info.message}</p>', '<p>{info.message} {info.category + info.code}</p>')
    result=compile_source('public-members',accepted); assert result.returncode==0,result.stderr
    tool=ROOT/'.tools/goose-to-wasm-v2026.6-10-linux-x64'
    subprocess.run([str(tool/'bin/goosew'),str(OUT/'public-members/client.goose'),'--stdlib',str(tool/'stdlib-web'),'-O2','--wasm-max-pages','256','-o',str(OUT/'public-members/client.wasm')],cwd=ROOT,check=True)
    checks.append('typed public members and custom error parameter compile through Wasm without Loading')

    probe=OUT/'public-members/probe.goose'
    probe.write_text('''import std;
import errored_model; import errored_model_owner;
import async_tasks from "'''+str(ROOT/'packages/runtime/tasks')+'''";
namespace model=errored_model; namespace owner=errored_model_owner; namespace q=async_tasks;
fn main() {
    var m=owner::begin(); assert(!m.has_view); let a,ok=owner::take_work(m); assert(ok && a.kind==q::START);
    assert(owner::complete(m,a.ticket,500,"")); assert(m.has_view && model::valid(m.published) && m.published.error_visible==1);
    var html:u8[>..]=[]; model::html(html,m.published); assert(find(html,"network request failed")>=0);
    var r=owner::restore(m.published); let unused,started=owner::take_work(r); assert(!started);
    owner::stage(r,0); owner::flush(r); var count=0;
    loop { let w,yes=owner::take_work(r); if !yes { break; } if w.kind==q::START { var body:u8[>..]=[]; format(body,w.request.key); assert(owner::complete(r,w.ticket,200,body)); count++; } }
    assert(count==2 && model::valid(r.published) && r.published.error_visible==0); owner::dispose(r); owner::dispose(m);
}
''')
    subprocess.run([str(ROOT/'scripts/goose'),'build','--debug','-o',str(OUT/'public-members/probe'),str(probe)],cwd=ROOT,check=True)
    subprocess.run([str(OUT/'public-members/probe')],cwd=ROOT,check=True)
    checks.append('Errored without Loading renders initial error, resumes quietly and retries successfully')

    reset_file=OUT/'reset-signal.gsx'
    reset_file.write_text('fn App() { signal reset = 0; return (<button onClick={() => reset++}>{reset}</button>); }\n')
    subprocess.run([str(ROOT/'scripts/gsxc'),str(reset_file),'--namespace','reset_signal','--out',str(OUT/'reset-signal')],cwd=ROOT,check=True)
    checks.append('reset action does not reserve ordinary default-profile signal names')

    reject('default-profile' , BASE, 'require an async profile', False)
    reject('missing-fallback', BASE.replace(' fallback={Failure}', ''), 'Errored requires')
    reject('wrong-fallback', BASE.replace('fallback={Failure}', 'fallback={<p>failed</p>}'), 'fallback')
    reject('multiple-children', BASE.replace('<Panel input={input} />', '<Panel input={input} /><Panel input={input} />'), 'one component child')
    reject('fallback-signal', BASE.replace('<p>{error.message}</p>', '<p>{error.message} {input}</p>'), 'fallback')
    reject('fallback-effect', BASE.replace('<p>{error.message}</p>', '<p>{error.message}</p><Effect />'), 'fallback')
    r=compile_source('nested-errored',BASE.replace('<Panel input={input} />','<Errored fallback={Failure}><Panel input={input} /></Errored>'));assert r.returncode==0,r.stderr;checks.append('nested-errored')
    r=compile_source('errored-under-loading',BASE.replace('<Errored', '<Loading fallback={<p>Wait</p>}><Errored').replace('</Errored>', '</Errored></Loading>'));assert r.returncode==0,r.stderr;checks.append('errored-under-loading')
    (OUT / 'checks.json').write_text(json.dumps({'checks': checks, 'count': len(checks), 'fullSuiteRun': False}, indent=2) + '\n')
    print(len(checks), 'Errored compiler checks passed')


if __name__ == '__main__':
    main()

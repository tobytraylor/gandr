#!/usr/bin/env python3
"""Acceptance, ABI and explicit unsupported-surface checks for Loading."""
from pathlib import Path
import json
import os
import subprocess

ROOT=Path(__file__).resolve().parents[1]
OUT=ROOT/'build/loading/cli';OUT.mkdir(parents=True,exist_ok=True)
SUPPORT=OUT/'capabilities.input.goose'
SUPPORT.write_text((ROOT/'examples/async/signal-capabilities.goose').read_text().replace(
    'namespace async_signal_model_support;', 'namespace loading_support;', 1))
COMPILER=Path(os.environ.get('GANDR_GSXC', ROOT/'scripts/gsxc'))
checks=[]
base='''fn Panel(input:i64) { signal result=loadPair(input); return (<p>{result}</p>); }
fn App() { signal input=3; return (<Loading fallback={<p role="status">Waiting</p>}><Panel input={input} /></Loading>); }
'''


def compile_source(name,source,extra=None, *, options=()):
    file=OUT/(name+'.gsx');file.write_text(source)
    cmd=[str(COMPILER),str(file),'--out',str(OUT/name),'--namespace','loading_check']
    if extra is None:
        cmd+=['--async-view','--functions','examples/async/Parallel.gsx','--support',str(SUPPORT),'--support-namespace','loading_support']
    else:cmd+=extra
    cmd.extend(options)
    result=subprocess.run(cmd,cwd=ROOT,capture_output=True,text=True,env={**os.environ,'GANDR_PROJECT_ROOT':str(ROOT),'GANDR_REPO_ROOT':str(ROOT)})
    (OUT/(name+'.log')).write_text(result.stdout+result.stderr)
    return result


def reject(name,source,expected,extra=None):
    result=compile_source(name,source,extra);assert result.returncode!=0 and expected in result.stderr,(name,result.stdout,result.stderr)
    checks.append(name)
    return result


result=compile_source('static-loading',base);assert result.returncode==0,result.stderr
if COMPILER == ROOT/'scripts/gsxc': COMPILER = ROOT/'build/gsxc'
manifest=json.loads((OUT/'static-loading/manifest.json').read_text())
assert manifest['format']==7 and manifest['componentOwnership']==3 and manifest['profile']=='async-view-loading-v1'
assert len(manifest['loading'])==1 and manifest['loading'][0]['range']==0 and manifest['loading'][0]['fields']==2
checks.append('static Loading produces versioned ownership metadata and range identities')
default_loading = reject('default-profile','fn Panel(){return(<p>Ready</p>);} fn App(){return(<Loading fallback={<p>Wait</p>}><Panel /></Loading>);}','Loading currently requires',[])
assert 'default-profile.gsx:1:52:' in default_loading.stderr, default_loading.stderr
checks.append('default-profile Loading rejection keeps authored tag location')
default_show = compile_source('show-profile-location', 'fn Panel(){return(<p>Ready</p>);} fn App(){return(<Show when={true}><Panel /></Show>);}', [])
assert default_show.returncode != 0 and 'show-profile-location.gsx:1:52:' in default_show.stderr and 'Show currently requires' in default_show.stderr, default_show.stderr
checks.append('default-profile Show rejection keeps authored tag location')
reject('missing-fallback',base.replace(' fallback={<p role="status">Waiting</p>}',''),'Loading requires')
reject('reset-api',base.replace('<Loading fallback=','<Loading on={input} fallback='),'Loading requires')
reject('fallback-expression',base.replace('<p role="status">Waiting</p>','<p>{input}</p>'),'static intrinsic HTML')
reject('fallback-component',base.replace('<p role="status">Waiting</p>','<Panel input={input} />'),'Loading fallback components must be pure static components with no declarations, callbacks or context')
reject('fallback-handler',base.replace('<p role="status">Waiting</p>','<button onClick={() => input++}>Wait</button>'),'fallback attributes currently require')
reject('multiple-children',base.replace('<Panel input={input} />','<Panel input={input} /><Panel input={input} />'),'Loading requires')
reject('intrinsic-child',base.replace('<Panel input={input} />','<p>Ready</p>'),'one component child')
result=compile_source('nested-loading',base.replace('return (<p>{result}</p>);','return (<Loading fallback={<p>Nested</p>}><Empty /></Loading>);')+'fn Empty(){return(<p>Ready</p>);}')
assert result.returncode==0,result.stderr
nested=json.loads((OUT/'nested-loading/manifest.json').read_text())
assert (nested['format'],nested['profile'],nested['componentOwnership'])==(8,'async-view-loading-v2',4)
assert [(b['parent'],b['ancestors'],b['fields']) for b in nested['loading']]==[(-1,1,2),(0,3,0)]
checks.append('nested Loading has versioned nearest-boundary ownership and ancestor metadata')
result=compile_source('nested-show',base.replace('return (<p>{result}</p>);','return (<Show when={true}><Empty /></Show>);')+'fn Empty(){return(<p>Ready</p>);}')
assert result.returncode==0,result.stderr
show=json.loads((OUT/'nested-show/manifest.json').read_text())
assert len(show['loading'])==1 and len(show['branches'])==1
checks.append('direct Show child inside Loading is accepted with branch metadata')
reject('head-ownership',base.replace('<p>{result}</p>','<Title>Pending title</Title>'),'document head components inside Loading')
reject('outside-async-prop','fn Panel(input:i64){return(<p>{input}</p>);} fn App(){signal id=3; signal result=loadPair(id); return(<Loading fallback={<p>Wait</p>}><Panel input={result}/></Loading>);}','async values owned by its child')
many=''.join('<Loading fallback={<p>Wait</p>}><Empty /></Loading>' for _ in range(9))
reject('boundary-capacity','fn Empty(){return(<p>Ready</p>);} fn App(){signal id=3; signal result=loadPair(id); return(<main>'+many+'</main>);}','at most eight Loading')
plain=base.replace('<Loading fallback={<p role="status">Waiting</p>}>','<main>').replace('</Loading>','</main>')
result=compile_source('unchanged-static-profile',plain);assert result.returncode==0,result.stderr
assert json.loads((OUT/'unchanged-static-profile/manifest.json').read_text())['format']==5
checks.append('non-Loading static owner retains manifest format 5')

# Membership errors in imported views and streamed fallback props both retain
# their authored locations. The failing commands reuse the last good output.
output = OUT / 'static-loading'

def snapshot():
    return {path.relative_to(output): path.read_bytes() for path in output.rglob('*') if path.is_file()}

before = snapshot()
component = OUT / 'LoadingPanel.gsx'
invalid = ('fn LoadingPanel() { return (/* 🦆 */ <Loading fallback={<p>Waiting</p>}><div>Bad</div></Loading>); }\n')
component.write_bytes(invalid.replace('\n', '\r\n').encode())

def check_location(result, file, line, text, token, message):
    assert result.returncode == 1 and not result.stderr, result.stdout + result.stderr
    diagnostic = json.loads(result.stdout)
    column = text.index(token) + 1
    assert diagnostic['message'] == message, diagnostic
    assert diagnostic['location'] == {'file': str(file), 'line': line, 'column': column,
                                      'columnUnit': 'unicode-codepoint'}, diagnostic
    assert diagnostic['excerpt'] == {'text': text, 'caretColumn': column,
                                     'columnUnit': 'unicode-codepoint'}, diagnostic
    assert snapshot() == before

root = 'import.LoadingPanel;\nfn App() { return <LoadingPanel />; }\n'
result = compile_source('static-loading', root, options=('--diagnostics', 'json'))
check_location(result, component, 1, invalid.rstrip(), 'div>Bad',
               'Loading requires one component child or a direct Show/Loading/Reveal/Errored boundary')
checks.append('imported Loading child diagnostic retains source and prior output')

invalid = base.replace('<p role="status">Waiting</p>', '<button onClick={() => input++}>Wait</button>')
result = compile_source('static-loading', invalid, options=('--stream-output', '--diagnostics', 'json'))
check_location(result, OUT/'static-loading.gsx', 2, invalid.splitlines()[1], 'onClick',
               'Loading fallback attributes currently require string literals; reactive values and handlers are not supported')
checks.append('stream Loading fallback prop diagnostic retains source and prior output')

(OUT/'checks.json').write_text(json.dumps({'checks':checks,'count':len(checks),'fullSuiteRun':False},indent=2)+'\n')
print(len(checks),'Loading compiler checks passed')

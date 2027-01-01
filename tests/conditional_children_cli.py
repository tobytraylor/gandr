#!/usr/bin/env python3
"""Focused compile-time support/rejection contract; generated fixtures stay in build."""
from pathlib import Path
import subprocess,json
ROOT=Path(__file__).resolve().parents[1];OUT=ROOT/'build/conditional_children/cli';OUT.mkdir(exist_ok=True)
child='fn Panel(input:i64) { signal value=loadPair(input); return (<p>{value}</p>); }\n'
normal='fn App() { signal input=3; signal visible=false; return (<main>__BODY__</main>); }'
cases=[
 ('fallback',child+normal.replace('__BODY__','<Show when={visible} fallback="wait"><Panel input={input}/></Show>'),'exactly one component child'),
 ('numeric-selector',child+normal.replace('__BODY__','<Show when={input}><Panel input={input}/></Show>'),'synchronous boolean'),
 ('intrinsic-child',child+normal.replace('__BODY__','<Show when={visible}><p>text</p></Show>'),'one component child'),
 ('two-children',child+normal.replace('__BODY__','<Show when={visible}><Panel input={input}/><Panel input={input}/></Show>'),'exactly one component child'),
 ('async-selector',child+'fn App() { signal input=3; signal value=loadPair(input); return (<Show when={value > 0}><Panel input={input}/></Show>); }','synchronous boolean'),
 ('nested-show',child+'fn Outer(input:i64) { return (<Show when={true}><Panel input={input}/></Show>); }\n'+normal.replace('__BODY__','<Show when={visible}><Outer input={input}/></Show>'),None),
 ('nested-keyed-ancestor',child+'fn Outer(input:i64) { return (<Show when={true}><Panel input={input}/></Show>); }\n'+normal.replace('__BODY__','<Show keyed={true} when={input}><Outer input={input}/></Show>'),'unkeyed boolean ancestors'),
 ('dynamic-head','fn Panel(input:i64) { signal value=loadPair(input);return (<main><Title>Conditional</Title><p>{value}</p></main>); }\n'+normal.replace('__BODY__','<Show when={visible}><Panel input={input}/></Show>'),'dynamic head ownership'),
 ('branch-limit','fn Empty() { return (<p>empty</p>); }\nfn App() { signal input=3; signal value=loadPair(input); return (<main>'+('<Show when={false}><Empty/></Show>'*9)+'<p>{value}</p></main>); }','at most eight Show'),
]
checks=[]
for name,source,message in cases:
 p=OUT/(name+'.gsx');p.write_text(source)
 r=subprocess.run([str(ROOT/'scripts/gsxc'),str(p),'--async-view','--functions','examples/async/Parallel.gsx','--support','build/conditional_children/capabilities.input.goose','--support-namespace','conditional_support','--out',str(OUT/name)],cwd=ROOT,capture_output=True,text=True)
 (OUT/(name+'.txt')).write_text(r.stdout+r.stderr)
 if message is None:
  assert r.returncode==0,(name,r.stdout,r.stderr); checks.append('nested-show-compiles')
 else:
  assert r.returncode!=0 and message in r.stderr,(name,r.stdout,r.stderr);checks.append(name)
p=OUT/'default-profile.gsx';p.write_text('fn Child() {return (<p/>);} fn App() {signal visible=false;return (<Show when={visible}><Child/></Show>);}')
r=subprocess.run([str(ROOT/'scripts/gsxc'),str(p),'--out',str(OUT/'default-profile')],cwd=ROOT,capture_output=True,text=True);assert r.returncode!=0 and 'requires the async-view profile' in r.stderr,r.stderr;checks.append('default-profile')
manifest=json.loads((ROOT/'build/conditional_children/manifest.json').read_text());assert manifest['format']==6 and manifest['componentOwnership']==2 and len(manifest['branches'])==1
assert manifest['instances'][1]['branch']==0 and manifest['branches'][0]['firstInstance']==1;checks.append('matched-manifest-ownership-ABI')
nested=json.loads((OUT/'nested-show/manifest.json').read_text());assert len(nested['branches'])==2 and nested['branches'][1]['parent']==0;assert nested['instances'][2]['branch']==1;checks.append('nested-show-parent-ancestry')

included = OUT/'IncludedShow.gsx'
caller = OUT/'included-show-app.gsx'
generated = OUT/'included-show'
caller.write_text('import .IncludedShow;\nfn App() { return (<Outer input={3}/>); }\n')
body = child + '''fn Outer(input:i64) {
    return (<Show when={true}><Panel input={input}/></Show>);
}
'''
command = [
    str(ROOT/'scripts/gsxc'), str(caller),
    '--async-view', '--functions', 'examples/async/Parallel.gsx',
    '--support', 'build/conditional_children/capabilities.input.goose',
    '--support-namespace', 'conditional_support', '--out', str(generated),
    '--diagnostics', 'json',
]
included.write_text(body)
result = subprocess.run(command, cwd=ROOT, capture_output=True, text=True)
assert result.returncode == 0, (result.stdout, result.stderr)
def output_bytes():
    return {p.relative_to(generated): p.read_bytes() for p in generated.rglob('*') if p.is_file()}

before = output_bytes()
for selector, token, message in [
    ('when={input}', 'input}', 'Show when requires a synchronous boolean expression, or an integer with keyed'),
    ('keyed={false} when={true}', 'false', 'Show keyed requires literal true; omit it for preserved children'),
]:
    invalid = body.replace('when={true}', selector, 1)
    included.write_text(invalid)
    result = subprocess.run(command, cwd=ROOT, capture_output=True, text=True)
    assert result.returncode == 1 and not result.stderr, (result.stdout, result.stderr)
    record = json.loads(result.stdout)
    source_line = invalid.splitlines()[2]
    column = source_line.index(token) + 1
    assert record['message'] == message, record
    assert record['location'] == {'file': str(included), 'line': 3, 'column': column,
                                  'columnUnit': 'unicode-codepoint'}, record
    assert record['excerpt'] == {'text': source_line, 'caretColumn': column,
                                 'columnUnit': 'unicode-codepoint'}, record
    assert output_bytes() == before
checks += ['included-selector-provenance', 'included-keyed-value-provenance']
(OUT/'checks.json').write_text(json.dumps({'checks':checks,'fullSuiteRun':False},indent=2)+'\n');print(len(checks),'conditional compiler checks passed')

#!/usr/bin/env python3
"""Accepted policy syntax and explicit limits for the first Reveal compiler slice."""
from pathlib import Path
import json,subprocess
ROOT=Path(__file__).resolve().parents[1];OUT=ROOT/'build/reveal-cli';OUT.mkdir(parents=True,exist_ok=True)
checks=[]
BASE='''fn Panel(input: i64) { signal result = loadPair(input); return (<p>{result}</p>); }
fn App() { signal input = 3; return (<Reveal><Loading fallback={<p>First</p>}><Panel input={input} /></Loading><Loading fallback={<p>Second</p>}><Panel input={input + 1} /></Loading></Reveal>); }
'''
def compile(name,source,async_view=True, *, extra_args=()):
    path=OUT/(name+'.gsx');path.write_text(source)
    cmd=[str(ROOT/'scripts/gsxc'),str(path),'--namespace','reveal_cli','--out',str(OUT/name)]
    if async_view:cmd+=['--async-view','--functions','examples/async/Parallel.gsx','--support','build/reveal/capabilities.input.goose','--support-namespace','reveal_support']
    cmd.extend(extra_args)
    r=subprocess.run(cmd,cwd=ROOT,capture_output=True,text=True);(OUT/(name+'.log')).write_text(r.stdout+r.stderr);return r

def accept(name,source,order='sequential',collapsed=False):
    r=compile(name,source);assert r.returncode==0,(name,r.stdout,r.stderr)
    m=json.loads((OUT/name/'manifest.json').read_text());assert m['format']==10 and m['profile']=='async-view-reveal-v1' and m['componentOwnership']==6
    assert m['reveal']==[{'id':0,'order':order,'collapsed':collapsed,'members':[0,1]}]
    checks.append(name)

def reject(name,source,message,async_view=True):
    r=compile(name,source,async_view);assert r.returncode!=0 and message in r.stderr,(name,r.returncode,r.stderr);checks.append(name)

accept('default-sequential',BASE)
for name in ['sequential','together','natural']:
    accept('order-'+name,BASE.replace('<Reveal>',f'<Reveal order="{name}" collapsed={{true}}>'),name,True)
for name in ['forwards','backwards','random']:
    reject('order-'+name,BASE.replace('<Reveal>',f'<Reveal order="{name}">'),'order must be sequential, together or natural')
reject('dynamic-order',BASE.replace('<Reveal>','<Reveal order={input}>'),'order must be a static')
reject('numeric-collapsed',BASE.replace('<Reveal>','<Reveal collapsed={1}>'),'collapsed must be a static boolean')
reject('string-collapsed',BASE.replace('<Reveal>','<Reveal collapsed="true">'),'collapsed must be a static boolean')
reject('duplicate-order',BASE.replace('<Reveal>','<Reveal order="natural" order="together">'),'duplicate attribute order')
reject('legacy-tail',BASE.replace('<Reveal>','<Reveal tail="collapsed">'),'accepts only order and collapsed')
reject('empty-group',BASE[:BASE.index('fn App')]+'''fn App() { signal input = 3; return (<Reveal />); }''','one to eight direct Loading or Reveal children')
reject('arbitrary-child',BASE.replace('<Reveal>','<Reveal><p>Direct text</p>'),'requires direct Loading, Show or Reveal children')
reject('component-slot',BASE.replace('<Reveal>','<Reveal><Panel input={input} />'),'requires direct Loading, Show or Reveal children')
reject('empty-nested-group',BASE.replace('<Reveal>','<Reveal><Reveal />'),'one to eight direct Loading or Reveal children')
wrapper='fn Nested(input: i64) { return (<Reveal><Loading fallback={<p>Nested</p>}><Panel input={input} /></Loading></Reveal>); }\n'
r=compile('loading-severs-membership',wrapper+BASE.replace('<Panel input={input} />','<Nested input={input} />'));assert r.returncode==0,r.stderr
m=json.loads((OUT/'loading-severs-membership/manifest.json').read_text());assert m['reveal'][0]['members']==[0,2] and m['reveal'][1]['members']==[1];checks.append('loading-severs-membership')
reject('default-profile',BASE.replace('loadPair(input)','input'),'Reveal currently requires',False)
failure='fn Failure(error: FailureInfo, reset: fn()) { return (<button onClick={() => reset()}>{error.message}</button>); }\n'
group=BASE[BASE.index('<Reveal>'):BASE.rindex('</Reveal>')+len('</Reveal>')]
for order in ['before','after']:
    error='<Errored fallback={Failure}><Panel input={input} /></Errored>'
    r=compile('error-'+order,failure+BASE.replace(group,'<main>'+(error+group if order=='before' else group+error)+'</main>'));assert r.returncode==0,r.stderr;assert json.loads((OUT/('error-'+order)/'manifest.json').read_text())['format']==13;checks.append('error-'+order)
reject('keyed-mix',BASE.replace(group,'<main>'+group+'<For each={rows} keyed={rowKey}>{row => <p>{row.id}</p>}</For></main>'),'Reveal does not support keyed')
# B127 retains the non-Reveal limits while lifting the explicit Reveal bound.
keyed=BASE.replace('(<Reveal>', '(<main><Show when={input} keyed={true}><Whole input={input} /></Show><Reveal>').replace('</Reveal>);','</Reveal></main>);')
whole='fn Whole(input:i64) { return (<p>{input}</p>); }\n'
r=compile('keyed-integer',whole+keyed);assert r.returncode==0,r.stderr
m=json.loads((OUT/'keyed-integer/manifest.json').read_text());assert (m['format'],m['componentOwnership'],m['profile'])==(11,7,'async-view-reveal-v2');checks.append('keyed-integer')
for name,value in [('false','false'),('dynamic','input'),('numeric','1')]:
    reject('keyed-'+name,(whole+keyed).replace('keyed={true}','keyed={'+value+'}'),'Show keyed requires literal true')
plain=(whole+keyed).replace('<Show when={input} keyed={true}>','<Show when={input > 0} keyed={true}>')
r=compile('keyed-boolean',plain);assert r.returncode==0,r.stderr;checks.append('keyed-boolean')
child='<Loading fallback={<p>Waiting</p>}><Panel input={input} /></Loading>'
head=BASE[:BASE.index('fn App')]
def many(count, reveal=True):
    groups=''.join(('<Reveal>'+child*min(8,count-i)+'</Reveal>') for i in range(0,count,8)) if reveal else child*count
    return head+'fn App() {signal input=3;return (<main>'+groups+'</main>);}'
r=compile('sixteen-reveal-signals',many(16));assert r.returncode==0,r.stderr;checks.append('sixteen-reveal-signals')
reject('seventeen-reveal-signals',many(17),'at most sixteen Loading')
r=compile('five-without-reveal',many(5,False));assert r.returncode==0,(r.stdout,r.stderr);checks.append('five-without-reveal')
deep=head+'fn App(){signal input=3;return ('+'<Reveal>'*9+child+'</Reveal>'*9+');}'
reject('nine-reveal-groups',deep,'at most eight Reveal groups')
# A bad policy in a dotted module belongs to its imported source. A streamed
# view reports the same token in the root file. Both preserve valid outputs.
imported = OUT / 'RevealPanel.gsx'
imported_source = head + (
    'fn RevealPanel(input: i64) { return (/* 🦆 */ '
    '<Reveal order="sequential">' + child + '</Reveal>); }\n'
)
imported.write_text(imported_source)
owner = 'import.RevealPanel;\nfn App() { signal input = 3; return <RevealPanel input={input} />; }\n'
result = compile('imported-order', owner)
assert result.returncode == 0, result.stdout + result.stderr
generated = OUT / 'imported-order'

def snapshot():
    return {path.relative_to(generated): path.read_bytes() for path in generated.rglob('*') if path.is_file()}

before = snapshot()
invalid = imported_source.replace('order="sequential"', 'order="backwards"')
imported.write_bytes(invalid.replace('\n', '\r\n').encode())
for profile in ('client', 'stream'):
    stream = profile == 'stream'
    source = invalid.replace('fn RevealPanel(input: i64) {', 'fn App() { signal input = 3;') if stream else owner
    file = OUT / 'imported-order.gsx' if stream else imported
    line = (source if stream else invalid).splitlines()[1]
    column = line.index('"backwards"') + 1
    args = ('--diagnostics', 'json', '--stream-output') if stream else ('--diagnostics', 'json')
    result = compile('imported-order', source, extra_args=args)
    assert result.returncode == 1 and not result.stderr, result.stdout + result.stderr
    diagnostic = json.loads(result.stdout)
    prefix = 'stream ' if stream else ''
    assert diagnostic['message'] == prefix + 'Reveal order must be sequential, together or natural', diagnostic
    assert diagnostic['location'] == {
        'file': str(file), 'line': 2, 'column': column, 'columnUnit': 'unicode-codepoint',
    }, diagnostic
    assert diagnostic['excerpt'] == {
        'text': line, 'caretColumn': column, 'columnUnit': 'unicode-codepoint',
    }, diagnostic
    assert snapshot() == before
    checks.append(f'order-provenance-{profile}')

(OUT/'checks.json').write_text(json.dumps({'checks':checks,'count':len(checks),'fullSuiteRun':False},indent=2)+'\n')
print(len(checks),'Reveal compiler checks passed')

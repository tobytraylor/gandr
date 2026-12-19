#!/usr/bin/env python3
"""Compile/reject multi-boundary profiles without broad integration sweeps."""
from pathlib import Path
import subprocess,json
ROOT=Path(__file__).resolve().parents[1];OUT=ROOT/'build/nested-errors/cli';OUT.mkdir(parents=True,exist_ok=True);checks=[]
HEAD='''fn Failure(error:FailureInfo,reset:fn()){return(<div role="alert"><p>{error.message}</p><button onClick={()=>reset()}>Retry</button></div>);}
fn Panel(input:i64){signal result=loadPair(input);return(<p>{result}</p>);}
'''
def error(child):return '<Errored fallback={Failure}>'+child+'</Errored>'
def loading(child):return '<Loading fallback={<p>Wait</p>}>'+child+'</Loading>'
PANEL='<Panel input={input}/>'
def compile(name,body,diagnostic=None,head=HEAD):
 source=OUT/(name+'.gsx');source.write_text(head+'fn App(){signal input=3;return('+body+');}')
 r=subprocess.run(['scripts/gsxc',str(source),'--async-view','--functions','examples/async/Parallel.gsx','--support','examples/async/signal-capabilities.goose','--support-namespace','async_signal_model_support','--namespace','nested_cli','--out',str(OUT/name)],cwd=ROOT,capture_output=True,text=True);(OUT/(name+'.log')).write_text(r.stdout+r.stderr)
 if diagnostic:assert r.returncode!=0 and diagnostic in r.stderr,(name,r.stderr)
 else:
  assert r.returncode==0,(name,r.stderr);m=json.loads((OUT/name/'manifest.json').read_text());assert m['format']==16 and m['componentOwnership']==10,(name,m);subprocess.run([str(ROOT/'.tools/goose-to-wasm-v2026.6-10-linux-x64/bin/goosew'),str(OUT/name/'client.goose'),'--stdlib',str(ROOT/'.tools/goose-to-wasm-v2026.6-10-linux-x64/stdlib-web'),'-O2','--wasm-max-pages','256','-o',str(OUT/name/'client.wasm')],cwd=ROOT,check=True)
 checks.append(name)
compile('direct-nesting',error(error(PANEL)))
compile('independent-siblings','<main>'+error(PANEL)+error(PANEL)+'</main>')
compile('nested-loading',error(loading(error(PANEL))))
for policy in ['sequential','together','natural']:
 compile('reveal-'+policy,'<Reveal order="'+policy+'">'+loading(error(error(PANEL)))+loading(error(PANEL))+'</Reveal>')
compile('eight-errors','<Reveal>'+''.join(loading(error(PANEL))for _ in range(8))+'</Reveal>')
compile('ninth-error',error(error(error(error(error(error(error(error(error(PANEL))))))))),'at most eight static Errored')
compile('show-unsupported',error(error('<Show when={input>0}>'+PANEL+'</Show>')),'Errored requires one normal component child')
compile('fallback-still-pure',error(error(PANEL)), 'no declarations',HEAD.replace('return(<div','signal local=0;return(<div'))
compile('fallback-component-unsupported',error(error(PANEL)),'only intrinsic HTML',HEAD.replace('<p>{error.message}</p>',PANEL))
compile('fallback-async-unsupported',error(error(PANEL)),'no declarations',HEAD.replace('return(<div','signal remote=loadPair(1);return(<div'))
(OUT/'checks.json').write_text(json.dumps({'checks':checks,'count':len(checks),'fullSuiteRun':False},indent=2)+'\n');print(len(checks),'nested error compiler checks passed')

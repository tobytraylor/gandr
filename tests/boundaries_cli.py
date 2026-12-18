#!/usr/bin/env python3
"""Compiler diagnostics and ABI checks for direct/error boundary composition."""
from pathlib import Path
import json, subprocess
ROOT=Path(__file__).resolve().parents[1];OUT=ROOT/'build/boundary-cli';OUT.mkdir(parents=True,exist_ok=True);checks=[]
head='''fn Failure(error: FailureInfo, reset: fn()) { return (<button onClick={() => reset()}>{error.message}</button>); }
fn Panel(input:i64) {signal result=loadPair(input);return (<p>{result}</p>);}
'''
loading=lambda child:'<Loading fallback={<p>Waiting</p>}>'+child+'</Loading>'
error=lambda child:'<Errored fallback={Failure}>'+child+'</Errored>'
panel='<Panel input={input} />'
def check(name,body,version=None,diagnostic=None):
 path=OUT/(name+'.gsx');path.write_text(head+'fn App(){signal input=3;return ('+body+');}')
 p=subprocess.run([str(ROOT/'scripts/gsxc'),str(path),'--namespace','boundary_cli','--out',str(OUT/name),'--async-view','--functions','examples/async/Parallel.gsx','--support','build/reveal/capabilities.input.goose','--support-namespace','reveal_support'],cwd=ROOT,capture_output=True,text=True)
 (OUT/(name+'.log')).write_text(p.stdout+p.stderr)
 if diagnostic: assert p.returncode!=0 and diagnostic in p.stderr,(name,p.stderr)
 else:
  assert p.returncode==0,(name,p.stderr)
  m=json.loads((OUT/name/'manifest.json').read_text());assert m['format']==version,(name,m)
  if version==13:assert m['profile']=='async-view-error-composition-v1' and m['componentOwnership']==9 and 'loadingParent' in m['errored'][0]
 checks.append(name)
check('direct-loading',loading(loading(panel)),8)
check('loading-reveal',loading('<Reveal>'+loading(panel)+'</Reveal>'),10)
check('loading-error',loading(error(panel)),13)
check('error-loading',error(loading(panel)),9)
check('error-reveal',error('<Reveal>'+loading(panel)+'</Reveal>'),13)
check('reveal-error-slot','<Reveal>'+loading(error(panel))+'</Reveal>',13)
check('bare-error-slot','<Reveal>'+error(panel)+'</Reveal>',diagnostic='requires direct Loading or Reveal children')
check('nested-errors',error(loading(error(panel))),16)
check('multiple-loading-children',loading(panel+panel),diagnostic='exactly one component child')
check('multiple-error-children',error(panel+panel),diagnostic='exactly one component child')
(OUT/'checks.json').write_text(json.dumps({'checks':checks,'count':len(checks),'fullSuiteRun':False},indent=2)+'\n');print(len(checks),'boundary compiler checks passed')

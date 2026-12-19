#!/usr/bin/env python3
"""Compile the canonical boundary examples; application and adapter code are Goose."""
from pathlib import Path
import argparse,subprocess,json
from example_profile import capture,finish,output_path
ROOT=Path(__file__).resolve().parents[1];TOOL=ROOT/'.tools/goose-to-wasm-v2026.6-10-linux-x64'
PROFILES={'children':('BoundaryChildren','boundary_children','boundary-children'),'loading-error':('LoadingErrored','loading_errored','loading-errored'),'reveal-error':('RevealErrored','reveal_errored','reveal-errored')}
def build(name,entry=None,out=None,public=None):
 source,namespace,slug=PROFILES[name];canonical=entry is None and out is None and public is None
 if canonical:
  before,plan=capture(ROOT,slug);entry=ROOT/plan['entry'];namespace=plan['namespace'];out=output_path(ROOT,plan,'out');public=output_path(ROOT,plan,'publicWasm')
 functions=plan['functions'] if canonical else 'examples/async/Parallel.gsx'
 capability=plan['capabilityTemplate'] if canonical else 'examples/async/signal-capabilities.goose'
 server=plan['serverTemplate'] if canonical else ('examples/async/signal-server.goose' if name=='children' else 'examples/async/errored-server.goose')
 support_namespace=plan['supportNamespace'] if canonical else namespace+'_support'
 folder=out or ROOT/'build'/slug;folder.mkdir(parents=True,exist_ok=True)
 support=folder/'capabilities.input.goose';support.write_text((ROOT/capability).read_text().replace('namespace async_signal_model_support;','namespace '+support_namespace+';',1))
 subprocess.run([str(ROOT/'scripts/gsxc'),str(entry or ROOT/'examples/async'/(source+'.gsx')),'--async-view','--functions',functions,'--support',str(support),'--support-namespace',support_namespace,'--namespace',namespace,'--out',str(folder)],cwd=ROOT,check=True)
 subprocess.run([str(TOOL/'bin/goosew'),str(folder/'client.goose'),'--stdlib',str(TOOL/'stdlib-web'),'-O2','--wasm-max-pages','256','-o',str(public or ROOT/'build/public'/(slug+'.wasm'))],cwd=ROOT,check=True)
 template=(ROOT/server).read_text().replace('errored_server',namespace+'_server').replace('errored_model',namespace).replace('/examples/errored','/examples/'+slug).replace('/errored-boundaries','/'+slug).replace('async_signal_server',namespace+'_server').replace('async_signal_model',namespace).replace('/examples/async-signals','/examples/'+slug).replace('/async-signals','/'+slug).replace('Compiled async signals','Boundary composition').replace('Loading/error boundary APIs and dynamic child ownership are not implemented in this slice.','The same authored GSX supplies native rendering and the resumed Wasm view. Boundaries use existing owned tasks.')
 if canonical and name!='children':
  fail_event=next(e['id'] for e in json.loads((folder/'manifest.json').read_text())['events'] if any('(-' in str(i.get('code','')) for i in e['instructions']))
  template=template.replace('__FAIL_EVENT__',str(fail_event))
 if canonical:(folder/(namespace+'_server.goose')).write_text(template)
 if canonical:finish(ROOT,slug,before,plan)
 return json.loads((folder/'manifest.json').read_text())
if __name__=='__main__':
 parser=argparse.ArgumentParser();parser.add_argument('--profile',choices=PROFILES,default='children');args=parser.parse_args();build(args.profile)

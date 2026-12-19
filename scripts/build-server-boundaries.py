#!/usr/bin/env python3
"""Build separate native/browser server-function boundary modules from real GSX."""
from pathlib import Path
import argparse,json,subprocess
from example_profile import capture,finish,output_path
ROOT=Path(__file__).resolve().parents[1];TOOL=ROOT/'.tools/goose-to-wasm-v2026.6-10-linux-x64'
PROFILES={'loading':('LoadingServer','server_loading','server-loading'),'errored':('ErroredServer','server_errored','server-errored'),'reveal':('RevealServer','server_reveal','server-reveal'),'dashboard':('App','dashboard_model','dashboard')}
def build(profile,entry=None,out=None,public=None):
 source,namespace,slug=PROFILES[profile];canonical=entry is None and out is None and public is None
 if canonical:
  before,plan=capture(ROOT,slug);entry=ROOT/plan['entry'];namespace=plan['namespace'];out=output_path(ROOT,plan,'out');public=output_path(ROOT,plan,'publicWasm')
 folder=out or ROOT/('build/apps/dashboard' if profile=='dashboard' else 'build/'+slug);folder.mkdir(parents=True,exist_ok=True)
 support=folder/'capabilities.input.goose';support.write_text((ROOT/(plan['capabilityTemplate'] if canonical else 'examples/apps/dashboard/capabilities.goose')).read_text().replace('namespace dashboard_model_support;', 'namespace '+namespace+'_support;'))
 subprocess.run([str(ROOT/'scripts/gsxc'),str(entry or ROOT/('examples/apps/dashboard' if profile=='dashboard' else 'examples/server_boundaries')/(source+'.gsx')),'--async-view','--functions',plan['functions'] if canonical else 'examples/apps/dashboard/Functions.gsx','--server-functions',plan['serverFunctions'] if canonical else 'examples/apps/dashboard/Server.gsx','--support',str(support),'--support-namespace',namespace+'_support','--namespace',namespace,'--out',str(folder)],cwd=ROOT,check=True)
 target=public or ROOT/('build/public/apps/dashboard/app.wasm' if profile=='dashboard' else 'build/public/'+slug+'.wasm');target.parent.mkdir(parents=True,exist_ok=True)
 subprocess.run([str(TOOL/'bin/goosew'),str(folder/'client.goose'),'--stdlib',str(TOOL/'stdlib-web'),'-O2','--wasm-max-pages','256','-o',str(target)],cwd=ROOT,check=True)
 m=json.loads((folder/'manifest.json').read_text())
 template=(ROOT/(plan['serverTemplate'] if canonical else ('examples/async/signal-server.goose' if profile=='loading' else 'examples/async/errored-server.goose'))).read_text()
 for old,new in [('async_signal_server',namespace+'_page'),('async_signal_model',namespace),('errored_server',namespace+'_page'),('errored_model',namespace),('/examples/async-signals','/examples/'+slug),('/async-signals','/'+slug),('/examples/errored','/examples/'+slug),('/errored-boundaries','/'+slug)]:template=template.replace(old,new)
 if profile!='loading':
  event=next(e['id'] for e in m['events'] if any('(-' in str(i.get('code','')) for i in e['instructions']));template=template.replace('__FAIL_EVENT__',str(event))
 if profile=='dashboard':
  template=template.replace('/examples/dashboard','/samples/dashboard').replace('/dashboard.wasm','/apps/dashboard/app.wasm').replace('/dashboard/error','/apps/dashboard/error').replace('path != "/dashboard"','path != "/apps/dashboard/"').replace('/customer.css','/apps/dashboard/style.css')
 template=template.replace('from "../../packages/runtime/tasks"','from "'+str(ROOT/'packages/runtime/tasks')+'"')
 if profile=='dashboard':template=template.replace('<body><main>','<body><div class="sample-shell">').replace('</main><script','</div><script')
 (folder/(namespace+'_page.goose')).write_text(template)
 if canonical:finish(ROOT,slug,before,plan)
 return m
if __name__=='__main__':
 p=argparse.ArgumentParser();p.add_argument('--profile',choices=PROFILES,default='loading');a=p.parse_args();build(a.profile)

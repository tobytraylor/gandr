#!/usr/bin/env python3
"""Mixed route build/export and actual native cached-versus-live rendering."""
from pathlib import Path
import gzip,hashlib,subprocess,json,shutil,os,time,urllib.request,re,sys,zlib
WORKERS = '--workers' in sys.argv[1:]
ROOT=Path(__file__).resolve().parents[1];OUT=ROOT/'build/ssg-lsp'/('ssg-workers' if WORKERS else 'ssg');OUT.mkdir(parents=True,exist_ok=True);project=OUT/'project'
if project.exists():shutil.rmtree(project)
shutil.copytree(ROOT/'examples/apps/filesystem-site',project,ignore=shutil.ignore_patterns('build'))
config=project/'build.goose';original=(ROOT/'examples/routing/prerender/build.goose').read_text();config.write_text(original.replace('["/about", "/counter"]','["/about", "/counter", "/fixed"]'))
def workers_config(source):
 if not WORKERS:return source
 anchor = '    assert(write_file_atomic("build/gandr/build-selection", selection));'
 assert source.count(anchor)==1
 return source.replace(anchor,'    selection.append("workers=2\\n");\n'+anchor)
original=workers_config(original)
config.write_text(workers_config(config.read_text()))
config.write_text(config.read_text().replace('fn main() {', 'fn main() {\n    var runs: u8[>..] = [];\n    read_file("config-runs", runs); runs.push(\'x\');\n    assert(write_file_atomic("config-runs", runs));'))
for name in ['fixed','live']:(project/'routes'/f'{name}.gsx').write_text('fn Page() { return <p>42</p>; }\n')
(project/'public').mkdir(exist_ok=True);(project/'public/two..dots.txt').write_text('Ordinary asset filename\n')
env={**os.environ,'GANDR_TEST_RESULTS_DIR':'build'}
def run(label,*args,ok=True,cwd=ROOT):
 r=subprocess.run(list(map(str,args)),cwd=cwd,env=env,capture_output=True,text=True,timeout=180);(OUT/(label+'.log')).write_text(r.stdout+r.stderr);assert (r.returncode==0) if ok else (r.returncode!=0),(label,r.stdout,r.stderr);return r
checks=[];run('build',ROOT/'scripts/gandr','build',project);build=project/'build/gandr';manifest=json.loads((build/'prerender/hosting.json').read_text());static={r['path'] for r in manifest['routes'] if r['mode']=='static'};assert static=={'/about','/counter','/fixed'};assert (build/'prerender/counter/index.html').is_file() and not (build/'prerender/live/index.html').exists();checks.append('Goose configuration selects static URLs while other routes remain server rendered')
assert (project/'config-runs').read_bytes()==b'x';(project/'config-runs').write_bytes(b'')
run('export',ROOT/'scripts/gandr','export',project);exported=build/'static';mixed=OUT/'mixed-static';shutil.rmtree(mixed,ignore_errors=True);shutil.copytree(exported,mixed);assert (exported/'fixed/index.html').is_file() and not (exported/'live/index.html').exists();assert list((exported/'_pages').glob('*.wasm'));checks.append('mixed export emits selected HTML, hosting manifest and interactive browser assets')
issued=json.loads((exported/'hosting.json').read_text());inventory={row['path']:row for row in issued['files']}
for row in [r for r in issued['routes'] if r['mode']=='static']:
 plain=(exported/row['file']).read_bytes();encoded=(exported/row['gzip']['file']).read_bytes()
 assert gzip.decompress(encoded)==plain
 for entry,content in [(row,plain),(row['gzip'],encoded)]:
  assert hashlib.sha256(content).hexdigest()==entry['sha256']==inventory[entry['file']]['sha256']
checks.append('each static page has matching identity and gzip bytes and inventory receipts')
assert (project/'config-runs').read_bytes()==b'x';checks.append('export executes build configuration once before rendering selected artifacts')
validator=ROOT/'extensions/adapters/cloudflare/validate_static_export.py'
rejected=run('mixed-static-deployment','python3',validator,exported,ok=False);assert 'server fallback' in rejected.stderr;checks.append('static-only deployment rejects a mixed export instead of dropping server routes')
# Native serving must use built HTML for fixed routes, with live request-time execution elsewhere.
# Test-only tracing in the actual generated host: no model or policy is replaced.
host=(build/'site_application.goose').read_text();match=re.search(r'(?m)^fn document\([^\n]+\)\s*->\s*bool\s*\{',host);assert match;anchor=match.group(0)
(build/'instrumented.goose').write_text(host.replace(anchor,anchor+'\n    write_stderr(str("RENDER:",id,"\\n"));'))
(build/'instrumented.build').write_text((build/'site_application.build').read_text())
run('instrument-native',ROOT/'scripts/goose','build','--debug','-o',build/'proof-native',build/'instrumented.goose')
stale=run('stale-renderer',build/'proof-native','5588','128',ok=False,cwd=build);assert 'renderer changed' in stale.stdout+stale.stderr;checks.append('a changed native renderer cannot serve stale prerender state')
run('instrument-prerender',build/'proof-native','--prerender',build/'proof-prerender',cwd=build);shutil.rmtree(build/'prerender');(build/'proof-prerender').rename(build/'prerender')
with (OUT/'server.log').open('wb') as log:
 server=subprocess.Popen([str(build/'proof-native'),'5588','128'],cwd=build,env=env,stdout=log,stderr=subprocess.STDOUT)
 try:
  for _ in range(60):
   if server.poll() is not None:raise AssertionError((OUT/'server.log').read_text())
   try:urllib.request.urlopen('http://127.0.0.1:5588/health',timeout=.2);break
   except OSError:time.sleep(.1)
  def get(route):return urllib.request.urlopen('http://127.0.0.1:5588'+route,timeout=3).read()
  fixed=(build/'prerender/fixed/index.html').read_bytes();assert get('/fixed')==fixed;live1=get('/live');live2=get('/live');(OUT/'live-first.html').write_bytes(live1);(OUT/'live-second.html').write_bytes(live2);assert b'42' in live1 and live1==live2,(live1,live2);assert get('/fixed')==fixed;assert (OUT/'server.log').read_text().count('RENDER:')==2;checks.append('static requests bypass component execution; server requests still render on every request')
  wasm_url=re.search(rb'data-wasm="(/_pages/[^"]+\.wasm)"',get('/counter')).group(1).decode()
  assert get(wasm_url)==(mixed/wasm_url.lstrip('/')).read_bytes()
  checks.append('native Wasm delivery matches the static export bytes')
  if WORKERS:
   assert '2 independent workers' in (OUT/'server.log').read_text()
   checks.append('built-in filesystem host starts two native workers and serves both cached and live routes')
   for coding,decode in [('gzip',gzip.decompress),('deflate',zlib.decompress)]:
    request=urllib.request.Request('http://127.0.0.1:5588/live',headers={'Accept-Encoding':coding+', identity;q=0'})
    with urllib.request.urlopen(request,timeout=3) as response:
     assert response.headers['Content-Encoding']==coding
     assert decode(response.read())==live1
   checks.append('live filesystem workers negotiate gzip and deflate with identity excluded')
 finally:server.terminate();server.wait(timeout=5)
if WORKERS:
 assert server.returncode == 0
 configured=config.read_text()
 config.write_text(configured.replace('workers=2\\n','workers=2\\nhost=components.gsx\\n'))
 rejected=run('custom-host-workers',ROOT/'scripts/gandr','check',project,ok=False)
 assert 'filesystem-site workers require the built-in native host' in rejected.stdout+rejected.stderr
 config.write_text(configured)
 rejected=run('watch-workers',ROOT/'scripts/gandr','dev','--watch',project,ok=False)
 assert 'application workers require a non-watch native build' in rejected.stdout+rejected.stderr
 checks.append('custom hosts and development watch reject a multi-worker filesystem selection')
# Re-selecting a route retires its old generated static file on next success.
config.write_text(config.read_text().replace('["/about", "/counter", "/fixed"]','["/counter"]'));run('reselect',ROOT/'scripts/gandr','build',project);assert not (build/'prerender/fixed/index.html').exists();checks.append('successful rebuild removes retired prerender output')
config.write_text(config.read_text().replace('["/counter"]','["/not-a-route"]'));before=(build/'prerender/hosting.json').read_bytes();bad=run('unknown',ROOT/'scripts/gandr','check',project,ok=False);assert 'not a discovered route' in bad.stdout+bad.stderr;assert (build/'prerender/hosting.json').read_bytes()==before;checks.append('unknown selection fails check and retains published static tree')
config.write_text(config.read_text().replace('["/not-a-route"]','["/counter", "/counter"]'));bad=run('duplicate',ROOT/'scripts/gandr','check',project,ok=False);assert 'duplicate' in bad.stdout+bad.stderr;checks.append('duplicate route selection rejects')
# The existing no-selection export remains available; * also marks server delivery static.
legacy=(ROOT/'examples/apps/filesystem-site/build.goose').read_text();config.write_text(workers_config(legacy));run('legacy-export',ROOT/'scripts/gandr','export',project)
legacy_manifest=json.loads((build/'static/hosting.json').read_text());assert all(r['mode']=='static' for r in legacy_manifest['routes']) and legacy_manifest['serverFallback'] is False;checks.append('legacy whole-site export retains all supported routes without a backend fallback')
run('static-deployment','python3',validator,build/'static')
wasm=next((build/'static/_pages').glob('*.wasm'));saved=wasm.read_bytes();wasm.write_bytes(bytes([saved[0]^1])+saved[1:])
try:
 bad=run('corrupt-deployment-wasm','python3',validator,build/'static',ok=False);assert 'SHA-256 does not match' in bad.stderr
finally:wasm.write_bytes(saved)
checks.append('static-only deployment validates the generated browser asset inventory')
config.write_text(original.replace('["/about", "/counter"]','["*"]'));run('all-static',ROOT/'scripts/gandr','build',project);all_manifest=json.loads((build/'prerender/hosting.json').read_text());assert all(r['mode']=='static' for r in all_manifest['routes']) and not all_manifest['serverFallback'];checks.append('wildcard selection prerenders every discovered route for native static delivery')
(OUT/'report.json').write_text(json.dumps({'checks':checks,'project':str(project),'fullSuiteRun':False},indent=2)+'\n');print(len(checks),'per-route prerender checks passed')

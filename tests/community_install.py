#!/usr/bin/env python3
"""Installed/offline qualification of the community dependencies and templates."""
from pathlib import Path
import hashlib,json,os,shutil,subprocess,tempfile
ROOT=Path(__file__).resolve().parents[1]
selected_sdk=Path(os.environ.get('GANDR_COMMUNITY_TEST_SDK',str(ROOT/'build/tool-dist'))).expanduser().resolve()
selected_out=Path(os.environ.get('GANDR_COMMUNITY_TEST_OUT',str(ROOT/'build/community-adoption'))).expanduser().resolve()
selected_out.mkdir(parents=True,exist_ok=True);OUT=selected_out
work=Path(tempfile.mkdtemp(prefix='gandr community installed '));bundle=work/'tool bundle';shutil.copytree(selected_sdk,bundle)
manifest=json.loads((bundle/'manifest.json').read_text())
def verify_bundle():
 for path,record in manifest['files'].items():
  assert hashlib.sha256((bundle/path).read_bytes()).hexdigest()==record['sha256'],path
verify_bundle()
for name in ['goose-text','goose-argparse']:
 component=manifest['components'][name];assert (bundle/component['license']).is_file()
# Only existing native prerequisites and shell utilities are available to consumers.
binpath=work/'prerequisites';binpath.mkdir()
for name in ['bash','dirname','uname','pkg-config','gcc','as','ld','sed','cp','mkdir','mktemp','rm']:
 target=shutil.which(name);assert target,name;(binpath/name).symlink_to(target)
env={**os.environ,'PATH':str(binpath)}
assert not shutil.which('node',path=env['PATH']) and not shutil.which('python3',path=env['PATH'])
logs=OUT/'installed-logs';logs.mkdir(exist_ok=True)
def run(label,*argv,ok=True):
 r=subprocess.run([str(bundle/'gandr'),*map(str,argv)],cwd=work,env=env,capture_output=True)
 (logs/(label+'.stdout')).write_bytes(r.stdout);(logs/(label+'.stderr')).write_bytes(r.stderr)
 assert (r.returncode==0) if ok else (r.returncode==2),(label,r.returncode,r.stdout,r.stderr)
 return r
run('help','-h');version_result=run('version','--version');run('unknown','--unknown',ok=False)
invalid=work/'must not exist';run('invalid-template','new',invalid,'--template=nope',ok=False);assert not invalid.exists()
minimal=work/'minimal app';run('minimal-new','new',minimal,'--template=minimal')
for source in (ROOT/'templates/minimal').rglob('*'):
 if source.is_file():assert (minimal/source.relative_to(ROOT/'templates/minimal')).read_bytes()==source.read_bytes()
run('minimal-check','check',minimal);run('minimal-build','build',minimal);run('minimal-warm','build',minimal)
report=json.loads((minimal/'build/gandr/build-report.json').read_text());assert all(x['status']=='reused' for x in report['stages']),report
# A separately authored UTF-8 page forces the generated model to include the
# shipped library; it cannot silently rely on checkout-only runtime sources.
utf8=work/'utf8 app';run('utf8-new','new',utf8)
(utf8/'src/App.gsx').write_text('fn App() { signal greeting = "café 🦢"; return <><p>{greeting}</p><button onClick={() => greeting = "世界"}>Change</button></>; }\n')
run('utf8-build','build',utf8)
model=utf8/'build/gandr/generated/app_model.goose';assert 'goose-text (Apache-2.0)' in model.read_text()
# Even an upstream comment edit is a byte dependency of the generator/cache.
upstream=bundle/'framework/packages/runtime/tasks/third_party/goose_text/text.goose';original=upstream.read_bytes();upstream.write_bytes(original+b'\n// installed cache qualification\n')
run('dependency-edit','build',utf8)
changed=json.loads((utf8/'build/gandr/build-report.json').read_text());assert changed['stages'][0]['status']=='built',changed
upstream.write_bytes(original);run('dependency-restored','build',utf8)
verify_bundle()
site=work/'filesystem site';run('site-new','new',site,'--template','filesystem-site');run('site-check','check',site);run('site-build','build',site);run('site-export','export',site)
assert (site/'build/gandr/static/index.html').is_file()
summary={'work':str(work),'bundle':str(bundle),'minimal':str(minimal),'utf8':str(utf8),'site':str(site),'sdkSource':str(selected_sdk),'candidateVersion':version_result.stdout.decode(errors='replace').strip(),'manifestIdentity':hashlib.sha256((bundle/'manifest.json').read_bytes()).hexdigest(),'manifestFormat':manifest.get('format'),'manifestPlatform':manifest.get('platform'),'manifestRuntime':manifest.get('runtime'),'relocatedBundleVerifiedAfterRestore':True,'noConsumerPythonNode':True,'manifestFiles':len(manifest['files']),'dependencyEditInvalidates':True,'templates':['minimal','filesystem-site'],'fullSuiteRun':False}
(OUT/'installed-checks.json').write_text(json.dumps(summary,indent=2)+'\n')
print('Installed community dependencies and both templates: new/check/build/export, warm reuse and dependency invalidation passed')

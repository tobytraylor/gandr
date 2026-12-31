#!/usr/bin/env python3
"""Real subprocess proof for persistent website prerequisite cache contracts."""
from pathlib import Path
import json
import os
import subprocess
import sys
import tempfile

ROOT=Path(__file__).resolve().parents[1]
HELPER=ROOT/'website/buildtools'
OUT=ROOT/'build/website-persistent-dec17';OUT.mkdir(parents=True,exist_ok=True)
observations=[]
with tempfile.TemporaryDirectory(prefix='website-prerequisite-',dir=ROOT/'build') as raw:
    root=Path(raw);(root/'src').mkdir();(root/'build/private').mkdir(parents=True);(root/'build/public').mkdir()
    source=root/'src/input';source.write_text('one')
    (root/'build/gsxc').write_bytes(b'compiler-one')
    counter=root/'build/count';artifact=root/'build/private/value';public=root/'build/public/page.wasm'
    stage='''from pathlib import Path
import sys
r=Path(sys.argv[1]);p=r/'build/count';p.write_text(str(int(p.read_text())+1) if p.exists() else '1')
(r/'build/private/value').write_text((r/'src/input').read_text());(r/'build/public/page.wasm').write_bytes(b'wasm')
'''
    driver=root/'driver.py'
    driver.write_text('''from pathlib import Path
import json,sys
sys.path.insert(0,sys.argv[1]);from session import BuildSession
root=Path(sys.argv[2]);mode=sys.argv[3];code=sys.argv[4]
s=BuildSession(root,force=mode=='force')
cmd=[sys.executable,'-c',code,str(root)]
key=sys.argv[5] if len(sys.argv)>5 else 'fixture'
outputs=['build/private','build/public/page.wasm']+(['build/packages/db'] if key=='database-reads' else [])
reused=s.run(key,cmd,outputs,persistent=True,output_dirs=[p for p in outputs if p in ['build/private','build/packages/db']])
if mode=='same-session-edit':
    (root/'src/input').write_text('same-process source edit')
    reused=s.run(key,cmd,outputs,persistent=True,output_dirs=[p for p in outputs if p in ['build/private','build/packages/db']])
print(json.dumps({'reused':reused,'result':s.last_result}))
''')
    env={**os.environ};env.pop('GANDR_WEBSITE_BUILD_SESSION',None)
    def run(label,mode='normal',code=stage,good=True):
        result=subprocess.run([sys.executable,str(driver),str(HELPER),str(root),mode,code],cwd=root,env=env,capture_output=True,text=True)
        assert (result.returncode==0)==good,(label,result.stdout,result.stderr)
        observed=json.loads(result.stdout.splitlines()[-1]) if good else None
        observations.append({'check':label,'exit':result.returncode,'observed':observed})
        return observed
    assert run('first process builds')['reused'] is False
    marker=root/'build/cache/website-prerequisites/fixture.json';stamp=marker.stat().st_mtime_ns
    assert run('second separate process reuses')['reused'] is True
    assert counter.read_text()=='1' and marker.stat().st_mtime_ns==stamp
    public.unlink();assert run('missing public artifact rebuilds')['reused'] is False
    public.write_bytes(b'tampered');assert run('changed public artifact rebuilds')['reused'] is False
    (root/'build/private/extra').write_text('unexpected');assert run('directory inventory change rebuilds')['reused'] is False
    source.write_text('two');assert run('authored source edit rebuilds')['reused'] is False
    (root/'build/gsxc').write_bytes(b'compiler-two');assert run('compiler bytes edit rebuilds')['reused'] is False
    env['CPATH']='/different/include';assert run('build environment change rebuilds')['reused'] is False
    assert run('unchanged environment reuses')['reused'] is True
    assert run('fresh verification override',mode='force')['reused'] is False
    assert run('forced success refreshes ordinary cache')['reused'] is True
    # Render-only docs do not invalidate example builds; the UI guide does.
    docs=root/'docs/learn';docs.mkdir(parents=True);(docs/'intro.md').write_text('# edited prose')
    assert run('documentation-only edit preserves prerequisite cache')['reused'] is True
    guide=root/'docs/extensions/ui';guide.mkdir(parents=True);(guide/'guide.md').write_text('UI guide input')
    assert run('extension guide edit invalidates')['reused'] is False
    before=marker.read_bytes()
    run('failed command keeps prior marker',code='raise SystemExit(7)',good=False)
    assert marker.read_bytes()==before
    assert run('valid prior entry still reusable')['reused'] is True
    run('mid-command source edit rejects',code="from pathlib import Path;Path('src/input').write_text('raced')",good=False)
    assert marker.read_bytes()==before
    assert run('recovery after source edit')['reused'] is False
    # Required outputs cannot be replaced by a zero-exit no-op.
    public.unlink();run('zero exit without required output rejects',code='pass',good=False)
    assert run('missing-output failure recovers')['reused'] is False
    marker.write_text('{invalid');assert run('corrupt cache marker rebuilds')['reused'] is False
    # Native artifacts retain executable bits as part of directory identity.
    artifact.chmod(0o755);assert run('output executable-mode edit rebuilds')['reused'] is False
    assert run('final reuse')['reused'] is True
    assert run('same-session fingerprint detects source edits',mode='same-session-edit')['reused'] is False
    # Forced verification executes once within an outer/inner build session.
    env['GANDR_WEBSITE_BUILD_SESSION']=str(root/'build/fresh-session.json')
    count_before=int(counter.read_text())
    assert run('forced session first execution',mode='force')['reused'] is False
    assert run('forced session duplicate reuses',mode='force')['reused'] is True
    assert int(counter.read_text())==count_before+1
    env.pop('GANDR_WEBSITE_BUILD_SESSION')
    driver_text=driver.read_text()
    # No environment values are written to the marker.
    stored=marker.read_text();assert '/different/include' not in stored
# The same coordinator can scope inputs to a feature rather than the repository.
with tempfile.TemporaryDirectory(prefix='website-scoped-cache-', dir=ROOT/'build') as raw:
    root=Path(raw);(root/'src').mkdir();(root/'build/private').mkdir(parents=True);(root/'build/public').mkdir()
    (root/'src/input').write_text('one')
    (root/'unrelated').write_text('page one')
    scoped_driver=driver_text.replace('output_dirs=[p for p in outputs',
                                     "source_prefixes=['src'],output_dirs=[p for p in outputs")
    driver=root/'driver.py';driver.write_text(scoped_driver)
    def scoped_run():
        result=subprocess.run([sys.executable,str(driver),str(HELPER),str(root),'normal',stage],
                              cwd=root,env=env,capture_output=True,text=True,check=True)
        return json.loads(result.stdout.splitlines()[-1])['reused']
    assert scoped_run() is False
    assert scoped_run() is True
    (root/'unrelated').write_text('page two');assert scoped_run() is True
    (root/'src/new-import').write_text('added');assert scoped_run() is False
    (root/'src/new-import').unlink();assert scoped_run() is False
    (root/'src/input').write_text('two');assert scoped_run() is False
    observations.append({'check':'scoped inputs ignore unrelated edits and track changed/added/deleted imports','passed':True})
# The actual producer API follows its recipe helpers, without all-tests/scripts
# invalidation, and fingerprints the website-only command environment.
with tempfile.TemporaryDirectory(prefix='website-producer-',dir=ROOT/'build') as raw:
    root=Path(raw)
    for folder in ('scripts','tests','website/host','packages/runtime/streams','build/public'):
        (root/folder).mkdir(parents=True,exist_ok=True)
    (root/'packages/runtime/streams/input.goose').write_text('stream one')
    recipe=root/'scripts/build-streams.py'
    recipe.write_text("""from pathlib import Path
import os
from producer_helper import prefix
r=Path(__file__).resolve().parents[1]
assert os.environ['GANDR_WEBSITE_ARTIFACTS_ONLY']=='1'
p=r/'build/count';p.write_text(str(int(p.read_text())+1) if p.exists() else '1')
(r/'build/public/streams.wasm').write_text(prefix+(r/'packages/runtime/streams/input.goose').read_text())
""")
    helper=root/'scripts/producer_helper.py';helper.write_text("prefix='one:'\n")
    driver=root/'driver.py';driver.write_text("""import sys
from pathlib import Path
sys.path.insert(0,sys.argv[1])
from session import BuildSession
print(BuildSession(Path(sys.argv[2])).producer('streams-demo'))
""")
    def producer_run():
        done=subprocess.run([sys.executable,str(driver),str(HELPER),str(root)],
                            cwd=root,env=env,capture_output=True,text=True,check=True)
        return done.stdout.splitlines()[-1]=='True'
    assert not producer_run()
    assert producer_run()
    (root/'tests/unrelated.py').write_text('changed test')
    (root/'scripts/unrelated.py').write_text('changed recipe')
    (root/'website/host/unrelated.goose').write_text('changed host')
    (root/'website/host/reactor.goose').write_text('website-only host')
    catalog=root/'website/examples/catalog.goose';catalog.parent.mkdir();catalog.write_text('website-only catalog')
    assert producer_run() and (root/'build/count').read_text()=='1'
    helper.write_text("prefix='two:'\n");assert not producer_run()
    helper.write_text("from pathlib import Path\nprefix=(Path(__file__).resolve().parents[1]/'website/examples/catalog.goose').read_text()\n")
    assert not producer_run()
    catalog.write_text('now a declared producer input');assert not producer_run()
    (root/'website/host/reactor.goose').write_text('another website-only edit');assert producer_run()
    (root/'build/public/streams.wasm').write_text('corrupt');assert not producer_run()
    (root/'packages/runtime/streams/extra.goose').write_text('new import');assert not producer_run()
    assert producer_run()
    observations.append({'check':'producer tracks local recipe imports, application inventory, output bytes; ignores unrelated tests/scripts/hosts','passed':True})
# SQLite dependency discovery is not guessed: the first run has no metadata,
# and cacheable runs then track real header/library bytes and linker aliases.
with tempfile.TemporaryDirectory(prefix='website-sqlite-cache-',dir=ROOT/'build') as raw:
    root=Path(raw);(root/'build/private').mkdir(parents=True);(root/'build/public').mkdir()
    external=root/'build/external';external.mkdir();(external/'sqlite3.h').write_text('header')
    (external/'libsqlite3.so.1').write_text('library-one');(external/'libsqlite3.so').symlink_to('libsqlite3.so.1')
    driver=root/'driver.py';driver.write_text(driver_text)
    sql_stage="""from pathlib import Path
import json,hashlib,sys
r=Path(sys.argv[1]);x=r/'build/external';lib=(x/'libsqlite3.so').resolve();h=x/'sqlite3.h'
p=r/'build/count';p.write_text(str(int(p.read_text())+1) if p.exists() else '1')
(r/'build/private/value').write_bytes(lib.read_bytes());(r/'build/public/page.wasm').write_bytes(b'wasm')
m=r/'build/packages/db';m.mkdir(parents=True,exist_ok=True)
(m/'dependencies.json').write_text(json.dumps({'externalInputs':{str(p):hashlib.sha256(p.read_bytes()).hexdigest() for p in [lib,h]}}))
"""
    def sql_run(label):
        result=subprocess.run([sys.executable,str(driver),str(HELPER),str(root),'normal',sql_stage,'database-reads'],
                              cwd=root,env=env,capture_output=True,text=True)
        assert result.returncode==0,(label,result.stdout,result.stderr)
        observed=json.loads(result.stdout.splitlines()[-1]);observations.append({'check':label,'observed':observed})
        return observed
    assert sql_run('undiscovered SQLite runs uncached')['reused'] is False
    assert sql_run('discovered SQLite primes cache')['reused'] is False
    assert sql_run('unchanged SQLite reuses')['reused'] is True
    (external/'sqlite3.h').write_text('changed header')
    assert sql_run('SQLite header edit invalidates')['reused'] is False
    (external/'libsqlite3.so.2').write_text('library-two')
    (external/'libsqlite3.so').unlink();(external/'libsqlite3.so').symlink_to('libsqlite3.so.2')
    assert sql_run('SQLite linker alias edit invalidates')['reused'] is False
    assert (root/'build/private/value').read_text()=='library-two'
# Existing file-only callers must not accept a directory in place of a file.
sys.path.insert(0,str(ROOT/'scripts'))
from gandr_build_cache import run_cached_stage
with tempfile.TemporaryDirectory(prefix='cache-output-kinds-',dir=ROOT/'build') as raw:
    root=Path(raw);source=root/'source';source.write_text('input');output=root/'expected-file'
    try:
        run_cached_stage('file',inputs=[source],outputs=[output],context={},root=root,
                         run=lambda:output.mkdir())
    except FileNotFoundError:pass
    else:raise AssertionError('file-output contract accepted a directory')
    assert not (root/'build/cache/stages/file.json').exists()
    observations.append({'check':'legacy file contract rejects directory','passed':True})
(OUT/'persistent-proof.json').write_text(json.dumps({'passed':True,'checks':observations,'separateProcesses':True,'fullSuiteRun':False,'listenersStarted':False},indent=2)+'\n')
print('PASS persistent website cache:',len(observations),'real process observations')

#!/usr/bin/env python3
"""Focused Linux installer/update and two-project SDK dispatch proof.

Release fixtures share the current compiler binaries; this proves version
selection and installation, not compatibility between historical releases.
"""
import argparse
import hashlib
import http.server
import importlib.util
import json
import os
from pathlib import Path
import shutil
import subprocess
import threading
ROOT=Path(__file__).resolve().parents[1]

def main():
    parser=argparse.ArgumentParser();parser.add_argument('--bundle',type=Path,default=ROOT/'build/tool-dist');parser.add_argument('--output',type=Path,default=ROOT/'build/sdk-install-proof');args=parser.parse_args()
    out=args.output.resolve()
    if out==ROOT/'build' or not out.is_relative_to(ROOT/'build'):
        parser.error('installer proof output must be a directory below build/')
    if out.exists():
        attempts=ROOT/'build/sdk-install-attempts';attempts.mkdir(exist_ok=True);number=len(list(attempts.iterdir()))+1;out.rename(attempts/f'attempt-{number:04d}')
    out.mkdir(parents=True);fixtures=out/'fixtures';fixtures.mkdir()
    spec=importlib.util.spec_from_file_location('sdk_pack',ROOT/'scripts/package-sdk-downloads.py');pack=importlib.util.module_from_spec(spec);spec.loader.exec_module(pack)
    versions=['0.1.0-test.1','0.1.0-test.2'];downloads=out/'downloads'
    ports=json.loads((ROOT/'config/ports.json').read_text());port=ports['tests']['site'];assert ports['reservedRange']['start']<=port<=ports['reservedRange']['end']
    class Handler(http.server.SimpleHTTPRequestHandler):
        def __init__(self,*a,**kw):super().__init__(*a,directory=str(downloads),**kw)
        def log_message(self,*args):pass
    server=http.server.ThreadingHTTPServer(('127.0.0.1',port),Handler);thread=threading.Thread(target=server.serve_forever,daemon=True);thread.start()
    base=f'http://127.0.0.1:{port}'
    logs=[]
    try:
        for version in versions:
            folder=fixtures/version;shutil.copytree(args.bundle,folder)
            (folder/'VERSION').write_text(version+'\n');manifest=json.loads((folder/'manifest.json').read_text());manifest['components']['gandr']['version']=version
            manifest['files']['VERSION']={'bytes':len(version)+1,'sha256':hashlib.sha256((version+'\n').encode()).hexdigest()};(folder/'manifest.json').write_text(json.dumps(manifest,indent=2)+'\n');pack.package(folder,downloads,base)
        (downloads/'latest').write_text(versions[0]+'\n')
        prerequisites=out/'prerequisites';prerequisites.mkdir()
        for name in ('bash','dirname','uname','pkg-config','gcc','as','ld','sed','cp','mv','mkdir','mktemp','rm','tee','curl','tar','sha256sum','chmod','gzip'):
            path=shutil.which(name);assert path,name;(prerequisites/name).symlink_to(path)
        env={**os.environ,'GANDR_HOME':str(out/'managed home'),'PATH':str(prerequisites),'GANDR_DIST_URL':base,'GANDR_TEST_RESULTS_DIR':'build'}
        assert shutil.which('python3',path=env['PATH']) is None and shutil.which('node',path=env['PATH']) is None
        def run(label,command,cwd=out,ok=True):
            p=subprocess.run(command,cwd=cwd,env=env,capture_output=True,text=True);(out/(label+'.stdout')).write_text(p.stdout);(out/(label+'.stderr')).write_text(p.stderr);logs.append({'id':label,'exit':p.returncode})
            assert (p.returncode==0)==ok,(label,p.stdout,p.stderr);return p.stdout
        run('one-line',['bash','-o','pipefail','-c',f'curl -fsSL {base}/install.sh | bash'])
        cli=str(Path(env['GANDR_HOME'])/'bin/gandr');a=out/'project-a';b=out/'project-b'
        assert versions[0] in run('version-a',[cli,'--version'])
        run('new-a',[cli,'new',str(a),'--template=filesystem-site']);assert (a/'.gandr-version').read_text().strip()==versions[0]
        run('check-a',[cli,'check',str(a)]);run('build-a',[cli,'build',str(a)]);run('export-a',[cli,'export',str(a)])
        assert (a/'build/gandr/static/index.html').is_file()
        (downloads/'latest').write_text(versions[1]+'\n');run('update',[cli,'sdk','update'])
        assert versions[1] in run('version-default',[cli,'--version'])
        assert versions[0] in run('version-pinned-a',[cli,'--version'],cwd=a)
        run('new-b',[cli,'new',str(b)]);assert (b/'.gandr-version').read_text().strip()==versions[1]
        assert versions[1] in run('version-pinned-b',[cli,'--version'],cwd=b)
        run('build-b',[cli,'build',str(b)])
        nested=a/'nested';nested.mkdir();assert versions[0] in run('nested-pin-a',[cli,'--version'],cwd=nested)
        run('check-target-a-from-b',[cli,'check',str(a)],cwd=b)
        # The selected old SDK, not the caller's newer pin, owns emitted paths.
        selected=run('resolve-target-a-from-b',[str(Path(env['GANDR_HOME'])/'bin/sdk-manager'),'--resolve','check',str(a)],cwd=b)
        assert '/versions/'+versions[0] in selected
        run('pin-a-new',[cli,'sdk','use',versions[1],str(a)])
        assert versions[1] in run('version-upgraded-a',[cli,'--version'],cwd=a)
        run('build-upgraded-a',[cli,'build',str(a)])
        run('rollback-a',[cli,'sdk','use',versions[0],str(a)])
        assert versions[0] in run('version-rolled-back-a',[cli,'--version'],cwd=a)
        missing=a/'.gandr-version';missing.write_text('0.1.0-missing\n');run('missing-pin-rejected',[cli,'--version'],cwd=a,ok=False);missing.write_text(versions[0]+'\n')
        # Failed download/hash checks cannot replace either installed version.
        bad_version='0.1.0-test.3';bad=downloads/bad_version;bad.mkdir();(bad/'SHA256SUMS').write_text('0'*64+'  gandr-linux-x86_64.tar.gz\n');(bad/'gandr-linux-x86_64.tar.gz').write_bytes(b'bad archive');(downloads/'latest').write_text(bad_version+'\n')
        run('failed-update-retained',[cli,'sdk','update'],ok=False)
        assert (Path(env['GANDR_HOME'])/'default').read_text().strip()==versions[1]
        assert (a/'.gandr-version').read_text().strip()==versions[0]
        (downloads/'latest').write_text(versions[1]+'\n')
        archive=downloads/versions[1]/'gandr-linux-x86_64.tar.gz';original=archive.read_bytes();archive.write_bytes(b'not the advertised archive')
        env['GANDR_HOME']=str(out/'bad-install');run('checksum-rejected',['bash',str(downloads/'install.sh')],ok=False);assert not (Path(env['GANDR_HOME'])/'bin/gandr').exists();archive.write_bytes(original)
        report={'format':1,'checks':logs,'versions':versions,'sourceSdkVersion':(args.bundle/'VERSION').read_text().strip(),'sourceSdkManifestSha256':hashlib.sha256((args.bundle/'manifest.json').read_bytes()).hexdigest(),'releaseFixturesShareCompiler':True,'consumerPythonNode':False,'port':port,'newCheckBuildExport':True,'projectPinsPreservedByUpdate':True,'explicitPinAndRollback':True,'fullSuiteRun':False}
        (out/'report.json').write_text(json.dumps(report,indent=2)+'\n');print('PASS one-line installation, two-project SDK selection/update/rollback and installed app build')
    finally:server.shutdown();server.server_close();thread.join()
if __name__=='__main__':main()

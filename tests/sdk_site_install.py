#!/usr/bin/env python3
"""Exercise the one-line installer served by the actual native website host."""
import argparse
import json
import os
from pathlib import Path
import shlex
import shutil
import subprocess
from urllib.parse import urlparse
ROOT=Path(__file__).resolve().parents[1]
def main():
    p=argparse.ArgumentParser();p.add_argument('--origin',default='http://localhost:5575');p.add_argument('--output',type=Path);args=p.parse_args();url=urlparse(args.origin)
    ports=json.loads((ROOT/'config/ports.json').read_text());assert url.hostname in ('localhost','127.0.0.1') and url.port in (ports['development']['reactor'],ports['development']['alternate'])
    phase='main' if url.port==ports['development']['reactor'] else 'stage';out=args.output.resolve() if args.output else ROOT/'build/installer-dec17'/('native-install-'+phase)
    assert out.is_relative_to(ROOT/'build') and out!=ROOT/'build','proof output must be below build/'
    assert not out.exists(),'preserve previous proof attempt';out.mkdir(parents=True)
    prereqs=out/'prerequisites';prereqs.mkdir()
    for name in ('bash','dirname','uname','pkg-config','gcc','as','ld','sed','cp','mv','mkdir','mktemp','rm','tee','curl','tar','sha256sum','chmod','gzip'):
        target=shutil.which(name);assert target,name;(prereqs/name).symlink_to(target)
    env={**os.environ,'GANDR_HOME':str(out/'sdk home'),'PATH':str(prereqs),'GANDR_TEST_RESULTS_DIR':'build'}
    env.pop('GANDR_DIST_URL',None);env.pop('GANDR_VERSION',None)
    if phase=='stage':env['GANDR_DIST_URL']=args.origin+'/downloads/sdk'
    assert shutil.which('python3',path=env['PATH']) is None and shutil.which('node',path=env['PATH']) is None
    def run(label,command):
        r=subprocess.run(command,cwd=out,env=env,capture_output=True,text=True);(out/(label+'.stdout')).write_text(r.stdout);(out/(label+'.stderr')).write_text(r.stderr);assert r.returncode==0,(label,r.stdout,r.stderr);return r.stdout
    run('one-line',['bash','-o','pipefail','-c','curl -fsSL '+shlex.quote(args.origin+'/downloads/sdk/install.sh')+' | bash'])
    cli=str(Path(env['GANDR_HOME'])/'bin/gandr');version=json.loads((ROOT/'build/sdk-downloads/manifest.json').read_text())['version'];assert version in run('version',[cli,'--version'])
    app=out/'app';run('new',[cli,'new',str(app),'--template=filesystem-site']);assert (app/'.gandr-version').read_text().strip()==version
    for command in ('check','build','export'):run(command,[cli,command,str(app)])
    assert (app/'build/gandr/static/index.html').is_file();assert list((app/'build/gandr/public/pages').glob('*.wasm'))
    report={'version':version,'origin':args.origin,'literalInstallerPipeline':True,'consumerPythonNode':False,'newCheckBuildExport':True,'projectPinned':True,'fullSuiteRun':False};(out/'report.json').write_text(json.dumps(report,indent=2)+'\n');print('PASS native website one-line installer and external application',phase)
if __name__=='__main__':main()

#!/usr/bin/env python3
"""Actual native questionnaire -> canonical files, including a PTY and installed mode."""
from pathlib import Path
import argparse,hashlib,json,os,pty,select,shutil,signal,subprocess,tempfile,time
ROOT=Path(__file__).resolve().parents[1]
parser=argparse.ArgumentParser();parser.add_argument('--bundle',type=Path);options=parser.parse_args()
OUT=ROOT/'build/interactive-scaffold';OUT.mkdir(parents=True,exist_ok=True)
command=(options.bundle/'gandr').resolve() if options.bundle else ROOT/'scripts/gandr'
if not options.bundle:subprocess.run([str(command),'--help'],cwd=ROOT,check=True,stdout=subprocess.DEVNULL)
checks=[]
with tempfile.TemporaryDirectory(prefix='gandr questionnaire ') as raw:
 work=Path(raw);env={**os.environ,'GANDR_TEST_RESULTS_DIR':'build'}
 if options.bundle:
  relocated=work/'relocated tool bundle';shutil.copytree(options.bundle.resolve(),relocated);command=relocated/'gandr'
  native=work/'native tools';native.mkdir()
  for name in ['bash','dirname','uname','pkg-config','gcc','as','ld','sed','cp','mkdir','mktemp','rm']:
   executable=shutil.which(name);assert executable,name;(native/name).symlink_to(executable)
  env['PATH']=str(native)
  assert not shutil.which('node',path=env['PATH']) and not shutil.which('python3',path=env['PATH'])
 def run(label,args,input='',expected=0):
  r=subprocess.run([str(command),*args],cwd=work,env=env,input=input,text=True,capture_output=True,timeout=60)
  (OUT/(label+('.installed' if options.bundle else '')+'.log')).write_text(r.stdout+'\nSTDERR:\n'+r.stderr)
  assert r.returncode==expected,(label,r.returncode,r.stdout,r.stderr)
  checks.append(label);return r
 def exact(project,template,ui=False):
  expected={str(p.relative_to(ROOT/'templates'/template)):p.read_bytes() for p in (ROOT/'templates'/template).rglob('*') if p.is_file()}
  if ui:expected.update({str(p.relative_to(ROOT/'templates/extensions/ui')):p.read_bytes() for p in (ROOT/'templates/extensions/ui').rglob('*') if p.is_file()})
  actual={str(p.relative_to(project)):p.read_bytes() for p in project.rglob('*') if p.is_file()};assert actual==expected,(project,actual.keys(),expected.keys())
 run('defaults',['new','--interactive'],'\n\n\n\n');exact(work/'gandr-app','minimal')
 run('ui',['new','--interactive'],'my app\n1\ny\ny\n');exact(work/'my app','minimal',True)
 run('filesystem',['new','--interactive'],'site\n2\ny\n');exact(work/'site','filesystem-site')
 r=run('prefilled',['new','prefilled','--interactive','--with=ui'],'y\n');assert 'Template [1]' not in r.stdout and 'Include the UI' not in r.stdout;exact(work/'prefilled','minimal',True)
 r=run('decline',['new','declined','--interactive','--template=minimal'],'n\nn\n');assert not (work/'declined').exists()
 run('eof',['new','eof','--interactive'],'',1);assert not (work/'eof').exists()
 run('cancel',['new','cancel','--interactive'],'\x03\n',130);assert not (work/'cancel').exists()
 run('invalid-answer',['new','invalid','--interactive'],'unlisted\n',2);assert not (work/'invalid').exists()
 for label,args in [('duplicate',['new','duplicate','--interactive','--interactive']),('combination',['new','combination','--interactive','--template=filesystem-site','--with=ui']),('wrong-command',['check','missing','--interactive'])]:
  run(label,args,'',2);assert not (work/label).exists()
 run('ordinary',['new','ordinary']);exact(work/'ordinary','minimal')
 # Exercise actual canonical terminal input one question at a time; prompts
 # must flush before the next answer, and no alternate-screen/raw mode is used.
 master,slave=pty.openpty();child=subprocess.Popen([str(command),'new','terminal','--interactive'],cwd=work,env=env,stdin=slave,stdout=slave,stderr=slave,start_new_session=True);os.close(slave)
 transcript=bytearray()
 def until(token):
  deadline=time.monotonic()+10
  while token not in transcript and time.monotonic()<deadline:
   ready,_,_=select.select([master],[],[],.1)
   if ready:
    try:transcript.extend(os.read(master,8192))
    except OSError:break
  assert token in transcript,(token,transcript)
 try:
  until(b'Template [1]');os.write(master,b'1\n');until(b'Include the UI');os.write(master,b'n\n');until(b'Create project?');assert not (work/'terminal').exists();os.write(master,b'y\n');until(b'Created Gandr project');assert child.wait(timeout=10)==0;exact(work/'terminal','minimal');checks.append('native-pty')
 finally:
  if child.poll() is None:os.killpg(child.pid,signal.SIGKILL);child.wait()
  os.close(master)
 if options.bundle:
  run('installed-check',['check',str(work/'my app')]);run('installed-build',['build',str(work/'my app')])
  assert (work/'my app/build/gandr/native').is_file()
report={'checks':checks,'installed':bool(options.bundle),'noConsumerPythonNode':bool(options.bundle),'fullSuiteRun':False}
(OUT/('installed-report.json' if options.bundle else 'source-report.json')).write_text(json.dumps(report,indent=2)+'\n');print(f'{len(checks)} interactive scaffold checks passed; installed={bool(options.bundle)}')

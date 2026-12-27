#!/usr/bin/env python3
"""Watch argument normalization and SDK project selection; no server/downloads."""
import json, os, subprocess, tempfile
from pathlib import Path
ROOT=Path(__file__).resolve().parents[1]
with tempfile.TemporaryDirectory(prefix='watch-cli-',dir=ROOT/'build/native-watch') as temporary:
 root=Path(temporary);project=root/'project with spaces';project.mkdir();home=root/'sdk';home.mkdir();(home/'default').write_text('0.1.0\n')
 for version in ['0.1.0','0.2.0']:
  p=home/'versions'/version;p.mkdir(parents=True);(p/'VERSION').write_text(version+'\n');(p/'gandr').write_text('# fixture for selection only\n')
 (project/'.gandr-version').write_text('0.2.0\n')
 for argv in [['dev','--watch',str(project)],['dev',str(project),'--watch']]:
  parsed=subprocess.run([str(ROOT/'build/gandr'),'--parse-cli',*argv],capture_output=True,check=True)
  assert parsed.stdout.split(b'\0')==[b'dev',str(project).encode(),b'--watch',b'']
  selected=subprocess.run([str(ROOT/'build/sdk-manager'),'--resolve',*argv],env=os.environ|{'GANDR_HOME':str(home)},capture_output=True,text=True,check=True)
  assert selected.stdout.strip()==str(home/'versions/0.2.0')
 for argv in [['check','--diagnostics','json',str(project)],
              ['check',str(project),'--diagnostics=json'],
              ['check','--diagnostics=text',str(project)],
              ['check','--diagnostics','json']]:
  parsed=subprocess.run([str(ROOT/'build/gandr'),'--parse-cli',*argv],capture_output=True,check=True)
  fields=parsed.stdout.split(b'\0')
  assert fields==[b'check',str(project).encode() if str(project) in argv else b'.',b'--diagnostics',b'text' if '--diagnostics=text' in argv else b'json',b''],fields
  selected=subprocess.run([str(ROOT/'build/sdk-manager'),'--resolve',*argv],cwd=project,env=os.environ|{'GANDR_HOME':str(home)},capture_output=True,text=True,check=True)
  assert selected.stdout.strip()==str(home/'versions/0.2.0'),selected.stdout
 # Omitted project paths normalize to the current directory for project
 # commands; `new` remains the one command that requires a destination.
 for command in ['check','plan','build','export','dev']:
  parsed=subprocess.run([str(ROOT/'build/gandr'),'--parse-cli',command],capture_output=True,check=True)
  assert parsed.stdout.split(b'\0')==[command.encode(),b'.',b''],(command,parsed.stdout)
 parsed=subprocess.run([str(ROOT/'build/gandr'),'--parse-cli','dev','--watch'],capture_output=True,check=True)
 assert parsed.stdout.split(b'\0')==[b'dev',b'.',b'--watch',b''],parsed.stdout
 rejected=subprocess.run([str(ROOT/'build/gandr'),'--parse-cli','new'],capture_output=True)
 assert rejected.returncode==2 and b'usage: gandr new' in rejected.stderr
 for command in ['check','plan','build','export','dev']:
  rejected=subprocess.run([str(ROOT/'build/gandr'),'--parse-cli',command,str(project),'extra'],capture_output=True)
  assert rejected.returncode==2 and b'usage:' in rejected.stderr,(command,rejected.stderr)
 for command in ['build','new','check']:
  rejected=subprocess.run([str(ROOT/'build/gandr'),'--parse-cli',command,'--watch',str(project)],capture_output=True)
  assert rejected.returncode==2 and b'--watch is supported with dev only' in rejected.stderr
(ROOT/'build/native-watch/cli-report.json').write_text(json.dumps({'argumentOrders':2,'diagnosticArgumentOrders':4,'projectSdkPin':'passed','currentDirectoryDefaults':True,'newStillRequiresPath':True,'listenersStarted':False},indent=2)+'\n')
print('PASS watch CLI normalization, current-directory defaults, dev-only guard and SDK pin selection')

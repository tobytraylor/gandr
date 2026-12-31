"""Installed-SDK verification policy, independent of Learn ZIP/README assembly."""
from pathlib import Path
import hashlib
import json
import os
import re
import subprocess

SKIP = {'build', '.git', 'node_modules', '__pycache__', '.goose-home', '.pixi'}

class ExportError(ValueError):
    pass

def digest(path):
    return hashlib.sha256(path.read_bytes()).hexdigest()

def save(path, value):
    path.parent.mkdir(parents=True, exist_ok=True)
    data = json.dumps(value, ensure_ascii=False, indent=2) + '\n'
    path.write_text(data)

def files(directory, project=False):
    return sorted(p for p in directory.rglob('*') if p.is_file() and not p.is_symlink()
                  and not (p.relative_to(directory).parts[0] in SKIP if project else any(v in SKIP for v in p.relative_to(directory).parts)))

class SDKChecks:
    """Delivery checks and source diagnostics, keyed independently per project."""
    def __init__(self, root, sdk, cache=None):
        self.root=root;self.sdk=sdk
        self.cache=cache or root/'build/cache/learn-sdk-checks'
        manifest=json.loads((sdk/'manifest.json').read_text())
        inputs={}
        for name,record in sorted(manifest['files'].items()):
            path=sdk/name
            actual=digest(path)
            if actual!=record['sha256']:
                raise ExportError('SDK input differs from its manifest: '+name)
            inputs[name]=[actual,path.stat().st_mode & 0o111]
        identity={'sdk':str(sdk),'manifest':digest(sdk/'manifest.json'),'files':inputs,'recipe':digest(Path(__file__)),
                  'environment':{key:os.environ.get(key,'') for key in ('PATH','CC','CFLAGS','CXXFLAGS','LDFLAGS','GOOSE_CC','GOOSE_STDLIB','CPATH','LIBRARY_PATH','LD_LIBRARY_PATH')}}
        self.identity=hashlib.sha256(json.dumps(identity,sort_keys=True).encode()).hexdigest()

    def verify(self):
        if type(self)(self.root,self.sdk,self.cache).identity!=self.identity:
            raise ExportError('SDK changed during Learn verification')

    def key(self, project, kind, expected=None, *, commands=()):
        inputs={p.relative_to(project).as_posix():[digest(p),p.stat().st_mode & 0o111]
                for p in files(project,project=True)}
        def argument(value):
            value=str(value)
            return '$PROJECT'+value[len(str(project)):] if value==str(project) or value.startswith(str(project)+'/') else value
        commands=[[argument(v) for v in command] for command in commands]
        return hashlib.sha256(json.dumps({'sdk':self.identity,'kind':kind,'expected':expected,'inputs':inputs,'commands':commands},sort_keys=True).encode()).hexdigest()

    def gandr_project(self, project, logs, *, runner):
        commands=[[self.sdk/'gandr','check'],[self.sdk/'gandr','build']]
        key=self.key(project,'gandr-project',commands=commands)
        if self.reuse(key,logs):return True
        if self.reuse(key,logs,source_diagnostic=True):return False
        check=runner(commands[0],project,logs/'check.log')
        passed=False
        if check.returncode==0:
            passed=runner(commands[1],project,logs/'build.log').returncode==0
        elif check.returncode>0 and re.search(
                r'^'+re.escape(str(project/'src')+'/')+r'[^\n:]+\.gsx:(?:[0-9]+:){0,2}\S',
                check.stdout.decode(errors='replace'),re.MULTILINE):
            if self.key(project,'gandr-project',commands=commands)!=key:raise ExportError('Learn project changed during SDK verification: '+str(project))
            self.store(key,logs,source_diagnostic=True,exit_status=check.returncode)
        if passed:
            if self.key(project,'gandr-project',commands=commands)!=key:raise ExportError('Learn project changed during SDK verification: '+str(project))
            self.store(key,logs)
        return passed

    def native_project(self, project, logs, primary, expected, home, *, runner):
        native=project/'build/native';native.parent.mkdir(parents=True,exist_ok=True)
        commands=[[self.sdk/'toolchains/goose/goose','build','--debug','--stdlib',self.sdk/'toolchains/goose/stdlib','-o',native,project/'src/tree'/primary],[native]]
        key=self.key(project,'native-goose',expected,commands=commands)
        if self.reuse(key,logs):return True
        result=runner(commands[0],project,logs/'native-build.log',dict(os.environ,GOOSE_HOME=str(home)))
        if result.returncode!=0:return False
        result=runner(commands[1],project,logs/'native-output.log')
        if result.returncode!=0 or result.stdout.decode()!=expected:raise ExportError('documented native output differs: '+str(project))
        if self.key(project,'native-goose',expected,commands=commands)!=key:raise ExportError('Learn project changed during SDK verification: '+str(project))
        self.store(key,logs)
        return True

    def reuse(self, key, logs, *, source_diagnostic=False):
        base=self.cache/key
        try:
            record=json.loads((base/'receipt.json').read_text())
            if record.get('key')!=key or record.get('passed') is not (not source_diagnostic):return False
            if source_diagnostic:
                if (record.get('reason')!='source-diagnostic' or type(record.get('exitStatus')) is not int
                        or record['exitStatus']<=0 or set(record['logs'])!={'check.log'}):return False
            elif set(record['logs']) not in ({'check.log','build.log'},{'native-build.log','native-output.log'}):return False
            captured={}
            for name,sha in record['logs'].items():
                if name not in ('check.log','build.log','native-build.log','native-output.log'):return False
                data=(base/name).read_bytes()
                if hashlib.sha256(data).hexdigest()!=sha:return False
                captured[name]=data
        except (OSError,ValueError,KeyError,TypeError):return False
        logs.mkdir(parents=True,exist_ok=True)
        for name,data in captured.items():(logs/name).write_bytes(data)
        print('Reused installed-SDK '+('source diagnostic' if source_diagnostic else 'check')+':',key[:16])
        return True

    def store(self, key, logs, *, source_diagnostic=False, exit_status=None):
        base=self.cache/key;base.mkdir(parents=True,exist_ok=True);captured={}
        for name in (('check.log',) if source_diagnostic else ('check.log','build.log','native-build.log','native-output.log')):
            path=logs/name
            if path.is_file():
                data=path.read_bytes();(base/name).write_bytes(data)
                captured[name]=hashlib.sha256(data).hexdigest()
        temporary=base/('receipt.tmp-'+str(os.getpid()))
        record={'key':key,'passed':not source_diagnostic,'logs':captured}
        if source_diagnostic:record.update(reason='source-diagnostic',exitStatus=exit_status)
        save(temporary,record)
        temporary.replace(base/'receipt.json')

def run(command, cwd, log, env=None):
    log.parent.mkdir(parents=True, exist_ok=True)
    result = subprocess.run([str(v) for v in command], cwd=cwd, env=env,
                            stdout=subprocess.PIPE, stderr=subprocess.STDOUT, timeout=180)
    log.parent.mkdir(parents=True, exist_ok=True)
    log.write_bytes(result.stdout)
    return result


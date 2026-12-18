#!/usr/bin/env python3
"""Contributor-only shared native build profiling; no reference framework runs."""
from pathlib import Path
import argparse
import hashlib
import html.parser
import json
import os
import re
import shutil
import signal
import socket
import subprocess
import threading
import time
import urllib.request

ROOT = Path(__file__).resolve().parents[2]
TRACE = re.compile(r'Gandr timing: ([\w-]+) (\d+) us')


def sha(path):
    return hashlib.sha256(path.read_bytes()).hexdigest()


def save(path, value):
    path.parent.mkdir(parents=True, exist_ok=True)
    temporary = path.with_suffix(path.suffix+'.tmp')
    temporary.write_text(json.dumps(value, indent=2)+'\n')
    temporary.replace(path)


def stop(child):
    if child.poll() is None:
        os.killpg(child.pid, signal.SIGTERM)
        try:
            child.wait(timeout=5)
        except subprocess.TimeoutExpired:
            os.killpg(child.pid, signal.SIGKILL)
            child.wait()


def port_free():
    with socket.socket() as connection:
        if connection.connect_ex(('127.0.0.1',5590)) == 0:
            raise RuntimeError('5590 occupied; refusing to replace another listener')


def fetch(url):
    with urllib.request.urlopen('http://127.0.0.1:5590'+url, timeout=3) as response:
        if response.status != 200:
            raise AssertionError(url)
        return response.read()


def wait(predicate, label, child=None, timeout=180):
    deadline = time.monotonic()+timeout
    while time.monotonic() < deadline:
        try:
            if predicate():
                return
        except OSError:
            pass
        if child is not None and child.poll() is not None:
            raise RuntimeError(label+': process exited')
        time.sleep(.02)
    raise RuntimeError(label+': timeout')


def pages(app):
    plan = json.loads((app/'build/gandr/plan.json').read_text())
    return {route['path']:route['module'] for route in plan['routes']}


def artifacts(app):
    result = {}
    for module in pages(app).values():
        for name in [module+'.goose','client.goose','manifest.json']:
            path = app/'build/gandr'/module/name
            if path.is_file():
                result[path.relative_to(app).as_posix()] = {'sha256':sha(path),'mtimeNs':path.stat().st_mtime_ns}
        path = app/'build/gandr/public/pages'/(module+'.wasm')
        if path.is_file():
            assert path.read_bytes()[:4] == b'\0asm', path
            result[path.relative_to(app).as_posix()] = {'sha256':sha(path),'mtimeNs':path.stat().st_mtime_ns}
    path = app/'build/gandr/native'
    assert path.read_bytes()[:4] == b'\x7fELF'
    result['build/gandr/native'] = {'sha256':sha(path),'mtimeNs':path.stat().st_mtime_ns}
    return result


class Text(html.parser.HTMLParser):
    def __init__(self):
        super().__init__(); self.parts=[]; self.hidden=0
    def handle_starttag(self,tag,attrs):
        if tag in {'script','style'}:self.hidden+=1
    def handle_endtag(self,tag):
        if tag in {'script','style'}:self.hidden=max(0,self.hidden-1)
    def handle_data(self,data):
        if not self.hidden:self.parts.append(data)


class Profile:
    def __init__(self, out, sdk):
        self.out=out; self.sdk=sdk; self.rows=[]; self.controls={}
        self.env=dict(os.environ)
        for key in ['GANDR_WATCH','GANDR_WATCH_REVISION','GANDR_WEBSITE_DEV','GANDR_DEV_STATE','GANDR_WEBSITE_BUILD_SESSION']:
            self.env.pop(key,None)
        self.env.update(GANDR_TRACE_BUILD='1',GANDR_TEST_RESULTS_DIR='build',GANDR_DEV_PORT='5590')
        db=ROOT/'build/packages/db/dependencies.json'
        if db.is_file():self.env.update(json.loads(db.read_text())['environment'])
        self.identity={name:sha(sdk/name) for name in ['bin/gandr','bin/gsxc','bin/gsroutes','bin/site-build','manifest.json','toolchains/goose/goose','toolchains/goosew/goosew']}
        shutil.copy2(Path(__file__),out/'driver.py')
        self.summary={'driverSha256':sha(Path(__file__)),'format':1,'diagnosticOnly':True,'quietMachineClaimed':False,'osCachesFlushed':False,'compilerSetupTimed':False,
                      'sourcePreparationTimed':False,'fullSuiteRun':False,'otherFrameworksRun':False,
                      'sdk':str(sdk),'sdkHashes':self.identity,'sdkVersion':json.loads((sdk/'manifest.json').read_text())['components']['gandr']['version'],
                      'cpuCount':os.cpu_count(),'conditions':'Ordinary dev server/watchers left running; no CPU isolation or user-confirmed quiet.',
                      'nativeBuildFlags':['--debug','--cc',shutil.which('gcc')],
                      'wasmBuildFlags':['-O2','--wasm-max-pages','256'],
                      'coldMeaning':'Absent application outputs and empty project-private Goose cache; preinstalled compiler/SDK and warm OS caches allowed.',
                      'builds':self.rows}
        save(out/'report.json',self.summary)

    def build(self,app,label,expected=None):
        directory=self.out/'logs'/app.name;directory.mkdir(parents=True,exist_ok=True)
        before=artifacts(app) if (app/'build/gandr/native').exists() else {}
        inputs={str(path.relative_to(app)):sha(path) for path in self.controls[app.name]}
        command=[str(self.sdk/'gandr'),'build',str(app)]
        start=time.perf_counter();load=os.getloadavg()
        with (directory/(label+'.log')).open('wb') as log:
            child=subprocess.Popen(command,cwd=ROOT,env=self.env,stdout=log,stderr=log,start_new_session=True)
            try:code=child.wait(timeout=900)
            except BaseException:stop(child);raise
        elapsed=time.perf_counter()-start
        raw=(directory/(label+'.log')).read_text(errors='replace')
        row={'fixture':app.name,'case':label,'seconds':elapsed,'exit':code,'command':command,
             'loadAverageStart':load,'loadAverageEnd':os.getloadavg(),'inputs':inputs,
             'phases': [{'name':name,'seconds':int(micros)/1e6} for name,micros in TRACE.findall(raw)],
             'gsxBuilt':len(re.findall(r'^gsx built ',raw,re.M)), 'gsxReused':len(re.findall(r'^gsx reused ',raw,re.M)),
             'wasmBuilt':len(re.findall(r'^built:page_',raw,re.M)), 'wasmReused':len(re.findall(r'^reused:page_',raw,re.M))}
        self.rows.append(row);save(self.out/'report.json',self.summary)
        if code:raise RuntimeError('Build failed; preserve log: '+str(directory/(label+'.log')))
        assert inputs=={str(path.relative_to(app)):sha(path) for path in self.controls[app.name]},'Input changed during measured command'
        after=artifacts(app);modules=pages(app)
        row['routes']=len(modules);row['native']=json.loads((app/'build/gandr/build-report.json').read_text())
        row['artifactBytes']=sum((app/path).stat().st_size for path in after)
        if expected is not None:
            assert row['gsxBuilt']==len(expected),(label,row['gsxBuilt'],expected)
            for url,module in modules.items():
                if url in expected:continue
                for path,value in before.items():
                    if module in path:assert after.get(path)==value,(label,'unrelated artifact changed',path)
        if expected==set():assert before==after,('no-op changed artifacts',label)
        save(directory/(label+'-artifacts.json'),after)
        save(self.out/'report.json',self.summary)
        print(json.dumps({'fixture':app.name,'case':label,'seconds':round(elapsed,4),'gsxBuilt':row['gsxBuilt'],'gsxReused':row['gsxReused'],'native':row['native']['nativeHost']}),flush=True)
        return row

    def verify(self,app,checks):
        port_free();directory=self.out/'logs'/app.name
        cwd=app if (app/'compiler-inputs.json').exists() else app/'build/gandr'
        env=dict(self.env);env.pop('GANDR_WATCH',None);env.pop('GANDR_WATCH_REVISION',None)
        with (directory/'verification-server.log').open('ab') as log:
            child=subprocess.Popen([str(app/'build/gandr/native'),'5590'],cwd=cwd,env=env,stdout=log,stderr=log,start_new_session=True)
        try:
            wait(lambda:bool(fetch('/health')),'verification server',child)
            for url,expected in checks.items():
                text=Text();text.feed(fetch(url).decode())
                joined=' '.join(text.parts)
                for value in expected:
                    if value.isdecimal():assert value in [part.strip() for part in text.parts],(url,value,text.parts)
                    else:assert value in joined,(url,value)
        finally:stop(child)
        self.rows[-1]['httpChecks']={url:expected for url,expected in checks.items()};save(self.out/'report.json',self.summary)

    def watch(self,app,source):
        port_free();directory=self.out/'logs'/app.name;events=[];lock=threading.Lock()
        command=[str(self.sdk/'gandr'),'dev','--watch',str(app)]
        child=subprocess.Popen(command,cwd=ROOT,env=self.env,stdout=subprocess.PIPE,stderr=subprocess.STDOUT,text=True,bufsize=1,start_new_session=True)
        def collect():
            with (directory/'watch.log').open('w') as log:
                for line in child.stdout:
                    with lock:events.append((time.perf_counter(),line))
                    log.write(line);log.flush()
        reader=threading.Thread(target=collect,daemon=True);reader.start();original=source.read_bytes();observations=[]
        try:
            wait(lambda:any('Gandr development watch on ' in line for _,line in events),'watch ready',child)
            for i in range(3):
                marker='Watch profile change '+str(i+1)
                if source.suffix=='.md':data=original+b'\n'+marker.encode()+b'\n'
                else:data=original.replace(b'Page 0',marker.encode())
                assert data!=original
                with lock:offset=len(events)
                start=time.perf_counter();source.write_bytes(data)
                wait(lambda:any('Gandr watch: build published' in line for _,line in events[offset:]),'watch publication',child)
                started=next(t for t,line in events[offset:] if 'Gandr watch: rebuilding changed inputs' in line)
                published=next(t for t,line in events[offset:] if 'Gandr watch: build published' in line)
                url='/reference/signal' if source.suffix=='.md' else '/'
                wait(lambda:marker.encode() in fetch(url),'served changed HTML',child)
                observation={'case':i+1,'detectionAndDebounceSeconds':started-start,'buildToPublicationSeconds':published-started,'editToPublicationSeconds':published-start,'editToServedHtmlSeconds':time.perf_counter()-start,'browserReloadIncluded':False,'sourceSha256':sha(source)}
                observations.append(observation);save(directory/'watch-report.json',{'command':command,'observations':observations})
                print(json.dumps({'fixture':app.name,'watch':observation}),flush=True)
        finally:
            stop(child);reader.join(timeout=3);source.write_bytes(original)
        self.summary.setdefault('watch',{})[app.name]=observations;save(self.out/'report.json',self.summary)


def small_app(app):
    (app/'routes').mkdir(parents=True);(app/'helpers').mkdir()
    (app/'build.goose').write_text('import std; import os; fn main(){ assert(write_file_atomic("build/gandr/build-selection", "profile=filesystem-site\\nroutes=routes\\nshared=components.gsx\\n")); }\n')
    (app/'components.gsx').write_text('fn SharedNote(){return <p>Shared note.</p>;}\n')
    helper=app/'helpers/scales.goose';helper.write_text('namespace scales; import std; fn scale(value:i64)->i64 { value * 2 }\n')
    for i in range(12):
        imported='import scales from "../helpers"; ' if i<4 else ''
        expression='scales::scale(count)' if i<4 else 'count'
        (app/'routes'/('index.gsx' if i==0 else f'page{i}.gsx')).write_text(imported+f'fn Page(){{signal count=1;signal amount={expression};return <main><h1>Page {i}</h1><p>{{amount}}</p><button onClick={{()=>count++}}>Increment</button></main>;}}\n')
    return app/'routes/index.gsx',helper


def website_app(app):
    source=ROOT/'build/website-source';inventory=json.loads((source/'.producer-files.json').read_text())['files']
    app.mkdir(parents=True)
    hashes={}
    for relative,expected in inventory.items():
        original=source/relative;data=original.read_bytes()
        assert hashlib.sha256(data).hexdigest()==expected,relative
        if original.suffix=='.goose':
            # Rebase only absolute import declarations; displayed literal source
            # snapshots and metadata stay byte-for-byte captured inputs.
            data=re.sub(rb'(?m)^(\s*import\s+[^;\n]+?\s+from\s+")'+re.escape(str(source).encode())+rb'(/[^"\n]*"\s*;)',lambda m:m[1]+str(app).encode()+m[2],data)
        target=app/relative;target.parent.mkdir(parents=True,exist_ok=True);target.write_bytes(data)
        hashes[relative]=hashlib.sha256(data).hexdigest()
    spec=json.loads((source/'compiler-inputs.json').read_text())
    spec['generation']=hashlib.sha256(json.dumps(hashes,sort_keys=True).encode()).hexdigest()
    (app/'compiler-inputs.json').write_text(json.dumps(spec,sort_keys=True)+'\n')
    (app/'source-generation').write_text(spec['generation']+'\n')
    shutil.copy2(source/'build.goose',app/'build.goose')
    save(app.parent/'website-input-snapshot.json',{'sourceProject':str(source),'files':hashes,'generation':spec['generation'],'setupExcludedFromTiming':True})
    return app/'docs/reference/signal.md',app/'website/components.gsx'


def main():
    parser=argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--out',type=Path,required=True)
    parser.add_argument('--sdk',type=Path,default=ROOT/'build/tool-dist')
    parser.add_argument('--fixture',choices=['app','website','all'],default='all')
    parser.add_argument('--runs',type=int,default=3)
    parser.add_argument('--skip-watch',action='store_true')
    args=parser.parse_args();out=args.out.resolve();sdk=args.sdk.resolve()
    if not out.is_relative_to(ROOT/'build') or out.exists():parser.error('--out must be a new directory under build; prior attempts are preserved')
    if not 1<=args.runs<=5:parser.error('--runs must be1–5')
    out.mkdir(parents=True);profile=Profile(out,sdk)
    try:
        for kind in (['app','website'] if args.fixture=='all' else [args.fixture]):
            app=out/('routed-app' if kind=='app' else 'website-inputs')
            source,dependency=small_app(app) if kind=='app' else website_app(app)
            original=source.read_bytes();shared_original=dependency.read_bytes();profile.controls[app.name]=(source,dependency)
            save(out/(app.name+'-inputs.json'),{'source':str(source),'sourceSha256':sha(source),'shared':str(dependency),'sharedSha256':sha(dependency)})
            profile.build(app,'cold')
            profile.verify(app,{'/':['Page 0','2'],'/page11':['Page 11','1']} if kind=='app' else {'/':['Gandr'],'/reference/signal':['signal'],'/features':['Features']})
            for i in range(args.runs):profile.build(app,f'warm-{i+1}',set())
            for i in range(args.runs):
                marker='Build profile page edit '+str(i+1)
                source.write_bytes(original.replace(b'Page 0',marker.encode()) if kind=='app' else original+b'\n'+marker.encode()+b'\n')
                profile.build(app,f'one-page-{i+1}',{'/'} if kind=='app' else {'/reference/signal'})
                profile.verify(app,{'/' if kind=='app' else '/reference/signal':[marker]})
            source.write_bytes(original)
            profile.build(app,'restore-page',{'/'} if kind=='app' else {'/reference/signal'})
            for i in range(args.runs):
                if kind=='app':dependency.write_bytes(shared_original.replace(b'value * 2',f'value * {i+3}'.encode()));expected={'/','/page1','/page2','/page3'}
                else:dependency.write_bytes(shared_original+f'\n// Shared source profile revision {i+1}\n'.encode());expected=set(pages(app))
                profile.build(app,f'shared-dependency-{i+1}',expected)
                profile.verify(app,{'/':[str(i+3)],'/page3':[str(i+3)],'/page11':['1']} if kind=='app' else {'/':['Gandr'],'/reference/signal':['signal']})
            dependency.write_bytes(shared_original);profile.build(app,'restore-shared',{'/','/page1','/page2','/page3'} if kind=='app' else set(pages(app)))
            if not args.skip_watch:
                profile.watch(app,source)
                profile.build(app,'restore-after-watch',{'/'} if kind=='app' else {'/reference/signal'})
        for name,expected in profile.identity.items():assert sha(sdk/name)==expected,('SDK changed during profiling',name)
        profile.summary['status']='passed';save(out/'report.json',profile.summary)
    except BaseException as error:
        profile.summary['status']='failed';profile.summary['failure']=str(error);save(out/'report.json',profile.summary);raise

if __name__=='__main__':main()

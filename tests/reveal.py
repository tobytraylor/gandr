#!/usr/bin/env python3
"""Compile real GSX Reveal policies and compare native/Wasm/sanitized ownership."""
from pathlib import Path
from importlib.util import spec_from_file_location,module_from_spec
import json,os,subprocess,sys,shutil
ROOT=Path(__file__).resolve().parents[1]
spec=spec_from_file_location('reveal_builder',ROOT/'scripts/build-reveal.py');builder=module_from_spec(spec);spec.loader.exec_module(builder)
source=(ROOT/'tests/fixtures/reveal/Policies.gsx').read_text()
profiles=[('sequential',1,True),('together',2,True),('natural',3,True),('expanded',1,False)]
for name,order,collapsed in profiles:
    folder=ROOT/'build/reveal-policies'/name
    folder.mkdir(parents=True,exist_ok=True)
    if name=='sequential': manifest=builder.build(ROOT/'tests/fixtures/reveal/Policies.gsx',folder,folder/'client.wasm',False)
    else:
        entry=folder/'Profile.gsx';entry.write_text(source.replace('order="sequential"','order="'+('sequential' if name=='expanded' else name)+'"').replace('collapsed={true}','collapsed={'+str(collapsed).lower()+'}'))
        manifest=builder.build(entry,folder,folder/'client.wasm',False)
    assert manifest['reveal']==[{'id':0,'order':'sequential' if name=='expanded' else name,'collapsed':collapsed,'members':[0,1]}]
    code=(ROOT/'tests/fixtures/reveal/conformance.goose').read_text().replace('__TASKS__',str(ROOT/'packages/runtime/tasks')).replace('__ORDER__',str(order)).replace('__COLLAPSED__',str(collapsed).lower())
    (folder/'conformance.goose').write_text(code)
    subprocess.run([str(ROOT/'scripts/goose'),'build','--debug','-o',str(folder/'conformance'),str(folder/'conformance.goose')],cwd=ROOT,check=True)
    run=subprocess.run([str(folder/'conformance'),*[str(folder/(s+'.bin')) for s in ('pending','closed','open')]],capture_output=True,text=True)
    (folder/'native-output.txt').write_text(run.stdout);print(run.stdout,end='');print(run.stderr,end='',file=sys.stderr);assert run.returncode==0,(name,run.returncode)
    subprocess.run([str(builder.TOOL/'bin/goosew'),str(folder/'conformance.goose'),'--stdlib',str(builder.TOOL/'stdlib-web'),'-O2','--wasm-max-pages','1024','-o',str(folder/'conformance.wasm')],cwd=ROOT,check=True)
    if '--sanitize' in sys.argv:
        wrapper=folder/'cc-sanitize';wrapper.write_text('#!/bin/sh\nexec '+shutil.which('gcc')+' -fsanitize=address,undefined -fno-omit-frame-pointer "$@"\n');wrapper.chmod(0o755)
        subprocess.run([str(ROOT/'scripts/goose'),'build','--debug','--standalone','--cc',str(wrapper),'-o',str(folder/'conformance-asan'),str(folder/'conformance.goose')],cwd=ROOT,check=True)
        result=subprocess.run([str(folder/'conformance-asan')],capture_output=True,text=True,env=dict(os.environ,ASAN_OPTIONS='detect_leaks=0:halt_on_error=1',UBSAN_OPTIONS='halt_on_error=1:print_stacktrace=1'))
        (folder/'sanitizer-output.txt').write_text(result.stdout+result.stderr);assert result.returncode==0 and result.stdout==run.stdout and not result.stderr,(name,result.stdout,result.stderr)
print('Reveal policy native/Wasm builds and focused sanitizer checks passed')

for name in ('minimal','synchronous'):
    folder=ROOT/'build/reveal-policies'/name
    manifest=builder.build(ROOT/'tests/fixtures/reveal'/(name.title()+'.gsx'),folder,folder/'client.wasm',False)
    assert manifest['reveal'][0]['members']==([0,2] if name=='minimal' else [0,1,2])
    code=(ROOT/'tests/fixtures/reveal'/(name+'.goose')).read_text().replace('__TASKS__',str(ROOT/'packages/runtime/tasks'))
    (folder/'conformance.goose').write_text(code)
    subprocess.run([str(ROOT/'scripts/goose'),'build','--debug','-o',str(folder/'conformance'),str(folder/'conformance.goose')],cwd=ROOT,check=True)
    r=subprocess.run([str(folder/'conformance')],capture_output=True,text=True);(folder/'native-output.txt').write_text(r.stdout);print(r.stdout,end='');print(r.stderr,end='',file=sys.stderr);assert r.returncode==0
    subprocess.run([str(builder.TOOL/'bin/goosew'),str(folder/'conformance.goose'),'--stdlib',str(builder.TOOL/'stdlib-web'),'-O2','--wasm-max-pages','1024','-o',str(folder/'conformance.wasm')],cwd=ROOT,check=True)
    if '--sanitize' in sys.argv:
        wrapper=folder/'cc-sanitize';wrapper.write_text('#!/bin/sh\nexec '+shutil.which('gcc')+' -fsanitize=address,undefined -fno-omit-frame-pointer "$@"\n');wrapper.chmod(0o755)
        subprocess.run([str(ROOT/'scripts/goose'),'build','--debug','--standalone','--cc',str(wrapper),'-o',str(folder/'conformance-asan'),str(folder/'conformance.goose')],cwd=ROOT,check=True)
        r2=subprocess.run([str(folder/'conformance-asan')],capture_output=True,text=True,env=dict(os.environ,ASAN_OPTIONS='detect_leaks=0:halt_on_error=1',UBSAN_OPTIONS='halt_on_error=1:print_stacktrace=1'))
        (folder/'sanitizer-output.txt').write_text(r2.stdout+r2.stderr);assert r2.returncode==0 and r2.stdout==r.stdout and not r2.stderr

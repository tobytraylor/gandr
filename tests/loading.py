#!/usr/bin/env python3
"""Compile real Loading GSX and compare owned native/Wasm/sanitized lifecycles."""
from pathlib import Path
from importlib.util import spec_from_file_location, module_from_spec
import os
import shutil
import subprocess
import sys

ROOT=Path(__file__).resolve().parents[1]
spec=spec_from_file_location('builder',ROOT/'scripts/build-loading.py')
builder=module_from_spec(spec);spec.loader.exec_module(builder)
OUT=builder.OUT


def main():
    builder.build()
    fixture=(ROOT/'tests/fixtures/loading/conformance.goose').read_text().replace('__TASKS__',str(ROOT/'packages/runtime/tasks'))
    (OUT/'conformance.goose').write_text(fixture)
    subprocess.run([str(ROOT/'scripts/goose'),'build','--debug','-o',str(OUT/'conformance'),str(OUT/'conformance.goose')],cwd=ROOT,check=True)
    result=subprocess.run([str(OUT/'conformance'),str(OUT/'pending.bin'),str(OUT/'state.bin'),str(OUT/'state-open.bin')],cwd=ROOT,capture_output=True,text=True)
    (OUT/'native-output.txt').write_text(result.stdout);print(result.stdout,end='');print(result.stderr,end='',file=sys.stderr)
    assert result.returncode==0,result.returncode
    subprocess.run([str(builder.TOOL/'bin/goosew'),str(OUT/'conformance.goose'),'--stdlib',str(builder.TOOL/'stdlib-web'),'-O2','--wasm-max-pages','1024','-o',str(OUT/'conformance.wasm')],cwd=ROOT,check=True)
    edge=ROOT/'build/loading_edge';edge.mkdir(exist_ok=True)
    functions=edge/'Functions.gsx';functions.write_text((ROOT/'examples/async/Parallel.gsx').read_text()+'\nasync fn zero(input:i64) -> i64 { let n=fetchNumber(input); return n-n; }\n')
    subprocess.run([str(ROOT/'scripts/gsxc'),'tests/fixtures/loading/Edge.gsx','--async-view','--functions',str(functions),'--support',str(OUT/'capabilities.input.goose'),'--support-namespace','loading_support','--namespace','loading_edge','--out',str(edge)],cwd=ROOT,check=True)
    (edge/'conformance.goose').write_text((ROOT/'tests/fixtures/loading/edge.goose').read_text().replace('__TASKS__',str(ROOT/'packages/runtime/tasks')))
    subprocess.run([str(ROOT/'scripts/goose'),'build','--debug','-o',str(edge/'conformance'),str(edge/'conformance.goose')],cwd=ROOT,check=True)
    edge_run=subprocess.run([str(edge/'conformance')],capture_output=True,text=True);print(edge_run.stdout,end='');print(edge_run.stderr,end='',file=sys.stderr);assert edge_run.returncode==0
    (edge/'native-output.txt').write_text(edge_run.stdout)
    subprocess.run([str(builder.TOOL/'bin/goosew'),str(edge/'conformance.goose'),'--stdlib',str(builder.TOOL/'stdlib-web'),'-O2','--wasm-max-pages','1024','-o',str(edge/'conformance.wasm')],cwd=ROOT,check=True)
    legacy=[]
    for name,event in [('Single',1),('Multi',2),('Static',0)]:
        folder=ROOT/('build/loading_legacy_'+name.lower());folder.mkdir(exist_ok=True)
        source='Static.gsx' if name=='Static' else 'Legacy'+name+'.gsx'
        subprocess.run([str(ROOT/'scripts/gsxc'),'tests/fixtures/loading/'+source,'--async-view','--functions','examples/async/Parallel.gsx','--support',str(OUT/'capabilities.input.goose'),'--support-namespace','loading_support','--namespace','legacy_model','--out',str(folder)],cwd=ROOT,check=True)
        fixture_name='static.goose' if name=='Static' else 'legacy.goose'
        (folder/'conformance.goose').write_text((ROOT/'tests/fixtures/loading'/fixture_name).read_text().replace('__TASKS__',str(ROOT/'packages/runtime/tasks')).replace('__EVENT__',str(event)).replace('__LABEL__',name))
        subprocess.run([str(ROOT/'scripts/goose'),'build','--debug','-o',str(folder/'conformance'),str(folder/'conformance.goose')],cwd=ROOT,check=True)
        actual=subprocess.run([str(folder/'conformance'),str(folder/'state.bin')],capture_output=True,text=True);print(actual.stdout,end='');print(actual.stderr,end='',file=sys.stderr);assert actual.returncode==0
        (folder/'native-output.txt').write_text(actual.stdout);legacy.append((folder,actual.stdout))
        subprocess.run([str(builder.TOOL/'bin/goosew'),str(folder/'conformance.goose'),'--stdlib',str(builder.TOOL/'stdlib-web'),'-O2','--wasm-max-pages','1024','-o',str(folder/'conformance.wasm')],cwd=ROOT,check=True)
        if name=='Static':subprocess.run([str(builder.TOOL/'bin/goosew'),str(folder/'client.goose'),'--stdlib',str(builder.TOOL/'stdlib-web'),'-O2','--wasm-max-pages','256','-o',str(folder/'client.wasm')],cwd=ROOT,check=True)
    if '--sanitize' in sys.argv:
        cc=shutil.which('gcc');assert cc
        wrapper=OUT/'cc-sanitize';wrapper.write_text('#!/bin/sh\nexec '+cc+' -fsanitize=address,undefined -fno-omit-frame-pointer "$@"\n');wrapper.chmod(0o755)
        subprocess.run([str(ROOT/'scripts/goose'),'build','--debug','--standalone','--cc',str(wrapper),'-o',str(OUT/'conformance-asan'),str(OUT/'conformance.goose')],cwd=ROOT,check=True)
        actual=subprocess.run([str(OUT/'conformance-asan')],env=dict(os.environ,ASAN_OPTIONS='detect_leaks=0:halt_on_error=1',UBSAN_OPTIONS='halt_on_error=1:print_stacktrace=1'),capture_output=True,text=True,check=True)
        assert actual.stdout==result.stdout and not actual.stderr,actual.stderr
        (OUT/'sanitizer-output.txt').write_text(actual.stdout)
        subprocess.run([str(ROOT/'scripts/goose'),'build','--debug','--standalone','--cc',str(wrapper),'-o',str(edge/'conformance-asan'),str(edge/'conformance.goose')],cwd=ROOT,check=True)
        actual=subprocess.run([str(edge/'conformance-asan')],env=dict(os.environ,ASAN_OPTIONS='detect_leaks=0:halt_on_error=1',UBSAN_OPTIONS='halt_on_error=1:print_stacktrace=1'),capture_output=True,text=True,check=True)
        assert actual.stdout==edge_run.stdout and not actual.stderr,actual.stderr
        (edge/'sanitizer-output.txt').write_text(actual.stdout)
        for folder,expected in legacy:
            subprocess.run([str(ROOT/'scripts/goose'),'build','--debug','--standalone','--cc',str(wrapper),'-o',str(folder/'conformance-asan'),str(folder/'conformance.goose')],cwd=ROOT,check=True)
            actual=subprocess.run([str(folder/'conformance-asan')],env=dict(os.environ,ASAN_OPTIONS='detect_leaks=0:halt_on_error=1',UBSAN_OPTIONS='halt_on_error=1:print_stacktrace=1'),capture_output=True,text=True,check=True)
            assert actual.stdout==expected and not actual.stderr,actual.stderr
            (folder/'sanitizer-output.txt').write_text(actual.stdout)


if __name__=='__main__':main()

#!/usr/bin/env python3
"""Build the generated Loading stream and its native HTTP adapter."""
from pathlib import Path
import subprocess
ROOT=Path(__file__).resolve().parents[1]
OUT=ROOT/'build/async-core-batch/loading'
TOOL=ROOT/'.tools/goose-to-wasm-v2026.6-10-linux-x64'
def build():
    OUT.mkdir(parents=True,exist_ok=True)
    subprocess.run(['python3',str(ROOT/'scripts/build-stream-loading.py')],cwd=ROOT,check=True)
    source=(ROOT/'examples/streaming/native-server.goose').read_text()
    source=source.replace('compiled_stream_server','loading_stream_server').replace('stream_model','loading_stream')
    source=source.replace('/demos/compiler-streaming','/demos/loading-streaming').replace('/compiler-streaming.wasm','/loading-streaming.wasm')
    source=source.replace('build/stream_output/client.wasm','build/async-core-batch/loading/client.wasm')
    for package in ('tasks','output'):
        source=source.replace('"../../packages/runtime/'+package+'"','"'+str(ROOT/'packages/runtime'/package)+'"')
    (OUT/'loading_stream_server.goose').write_text(source)
    (OUT/'compiled_stream_server.goose').unlink(missing_ok=True)
    main=(ROOT/'examples/streaming/native-main.goose').read_text().replace('compiled_stream_server','loading_stream_server')
    main=main.replace('from "../../packages/server/native"','from "'+str(ROOT/'packages/server/native')+'"')
    for package in ('tasks','output'):
        main=main.replace('"../../packages/runtime/'+package+'"','"'+str(ROOT/'packages/runtime'/package)+'"')
    (OUT/'native-main.goose').write_text(main)
    build_source=(ROOT/'examples/streaming/native-main.build').read_text().replace('../../packages/server/transport.c',str(ROOT/'packages/server/transport.c'))
    (OUT/'native-main.build').write_text(build_source)
    subprocess.run([str(TOOL/'bin/goosew'),str(ROOT/'build/async-core-batch/loading/client.goose'),'--stdlib',str(TOOL/'stdlib-web'),'-O2','--wasm-max-pages','256','-o',str(ROOT/'build/async-core-batch/loading/client.wasm')],cwd=ROOT,check=True)
    subprocess.run([str(ROOT/'scripts/goose'),'build','--debug','-o',str(OUT/'http-server'),str(OUT/'native-main.goose')],cwd=ROOT,check=True)
    print('Built Loading-boundary streaming HTTP server')
if __name__=='__main__':build()

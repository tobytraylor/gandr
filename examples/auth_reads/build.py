#!/usr/bin/env python3
"""Build the bounded native-context async-read example."""
from pathlib import Path
import subprocess,json,sys
ROOT=Path(__file__).resolve().parents[2]
sys.path.insert(0,str(ROOT/'scripts'))
from example_profile import capture,finish
raw,plan=capture(ROOT,'auth-reads')
OUT=ROOT/'build/auth-reads';OUT.mkdir(parents=True,exist_ok=True)
subprocess.run([str(ROOT/'scripts/gsxc'),'examples/auth_reads/AuthReads.gsx','--root','AuthReads','--async-view','--functions','examples/auth_reads/Functions.gsx','--server-functions','examples/auth_reads/Server.gsx','--support','examples/auth_reads/Backend.goose','--namespace','auth_reads','--out',str(OUT)],cwd=ROOT,check=True)
(OUT/'auth_reads_page.goose').write_bytes((ROOT/'examples/auth_reads/page.goose.in').read_bytes())
subprocess.run([str(ROOT/'.tools/goose-to-wasm-v2026.6-10-linux-x64/bin/goosew'),str(OUT/'client.goose'),'--stdlib',str(ROOT/'.tools/goose-to-wasm-v2026.6-10-linux-x64/stdlib-web'),'-O2','--wasm-max-pages','256','-o',str(ROOT/'build/public/auth-reads.wasm')],cwd=ROOT,check=True)
finish(ROOT,'auth-reads',raw,plan)

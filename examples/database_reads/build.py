#!/usr/bin/env python3
"""Build the source-backed native SQLite server-read/SSR example."""
from pathlib import Path
import subprocess,sys

ROOT=Path(__file__).resolve().parents[2]
sys.path.insert(0,str(ROOT/'scripts'))
from example_profile import capture,finish
raw,plan=capture(ROOT,'database-reads')
OUT=ROOT/'build/database_reads';OUT.mkdir(parents=True,exist_ok=True)
subprocess.run(['python3',str(ROOT/'extensions/db/build.py'),'--generate-only'],cwd=ROOT,check=True)
subprocess.run([str(ROOT/'scripts/gsxc'),'examples/database_reads/DatabaseReads.gsx','--root','DatabaseReads','--async-view','--native-host','--functions','examples/database_reads/Functions.gsx','--server-functions','examples/database_reads/Server.gsx','--support','examples/database_reads/Backend.goose','--namespace','database_model','--out',str(OUT)],cwd=ROOT,check=True)
(OUT/'database_model_page.goose').write_bytes((ROOT/'examples/database_reads/page.goose.in').read_bytes())
subprocess.run([str(ROOT/'.tools/goose-to-wasm-v2026.6-10-linux-x64/bin/goosew'),str(OUT/'client.goose'),'--stdlib',str(ROOT/'.tools/goose-to-wasm-v2026.6-10-linux-x64/stdlib-web'),'-O2','--wasm-max-pages','256','-o',str(ROOT/'build/public/database-reads.wasm')],cwd=ROOT,check=True)

finish(ROOT,'database-reads',raw,plan)

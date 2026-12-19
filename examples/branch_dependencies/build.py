#!/usr/bin/env python3
"""Build the bounded selected-branch async example; no Node required."""
from pathlib import Path
import subprocess,sys
ROOT=Path(__file__).resolve().parents[2]
sys.path.insert(0,str(ROOT/'scripts'))
from example_profile import capture,finish
before,plan=capture(ROOT,'branch-dependencies')
OUT=ROOT/'build/branch-dependencies';OUT.mkdir(parents=True,exist_ok=True)
subprocess.run([str(ROOT/'scripts/gsxc'),'examples/branch_dependencies/App.gsx','--root','BranchDependencies','--async-view','--async-timeout-ms','5000','--functions','examples/branch_dependencies/Functions.gsx','--support','examples/branch_dependencies/Capabilities.goose','--support-namespace','branch_support','--namespace','branch_model','--out',str(OUT)],cwd=ROOT,check=True)
(OUT/'branch_server.goose').write_bytes((ROOT/'examples/branch_dependencies/page.goose.in').read_bytes())
tool=ROOT/'.tools/goose-to-wasm-v2026.6-10-linux-x64'
subprocess.run([str(tool/'bin/goosew'),str(OUT/'client.goose'),'--stdlib',str(tool/'stdlib-web'),'-O2','--wasm-max-pages','256','-o',str(ROOT/'build/public/branch-dependencies.wasm')],cwd=ROOT,check=True)
finish(ROOT,'branch-dependencies',before,plan)

#!/usr/bin/env python3
"""Compile the actual static forms example for native SSR and browser Wasm."""
from pathlib import Path
import subprocess,json
from example_profile import capture,finish,output_path
ROOT=Path(__file__).resolve().parents[1];TOOL=ROOT/'.tools/goose-to-wasm-v2026.6-10-linux-x64'
def build():
 before,plan=capture(ROOT,'forms');out=output_path(ROOT,plan,'out');out.mkdir(parents=True,exist_ok=True)
 subprocess.run(['scripts/gsxc',plan['entry'],'--root',plan['root'],'--namespace',plan['namespace'],'--out',str(out)],cwd=ROOT,check=True)
 subprocess.run([str(TOOL/'bin/goosew'),str(out/'client.goose'),'--stdlib',str(TOOL/'stdlib-web'),'-O2','--wasm-max-pages','256','-o',str(output_path(ROOT,plan,'publicWasm'))],cwd=ROOT,check=True)
 text=(ROOT/plan['serverTemplate']).read_text().replace('__MODEL__',plan['namespace']).replace('__SLUG__','forms').replace('Gandr text example','Gandr forms example');(out/'forms_model_page.goose').write_text(text)
 finish(ROOT,'forms',before,plan);return json.loads((out/'manifest.json').read_text())
if __name__=='__main__':build()

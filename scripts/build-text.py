#!/usr/bin/env python3
"""Compile canonical text examples; source, state and rendering remain Goose."""
from pathlib import Path
import argparse,subprocess,json
from example_profile import capture,finish,output_path
ROOT=Path(__file__).resolve().parents[1];TOOL=ROOT/'.tools/goose-to-wasm-v2026.6-10-linux-x64'
PROFILES={'owned-text':('OwnedText','OwnedTextDemo','owned_text_model'),'text-inputs':('TextInputs','TextInputsDemo','text_inputs_model')}
def build(slug):
 before,plan=capture(ROOT,slug);namespace=plan['namespace'];entry=plan['root'];source=ROOT/plan['entry'];out=output_path(ROOT,plan,'out');out.mkdir(parents=True,exist_ok=True)
 subprocess.run([str(ROOT/'scripts/gsxc'),str(source),'--root',entry,'--namespace',namespace,'--out',str(out)],cwd=ROOT,check=True)
 subprocess.run([str(TOOL/'bin/goosew'),str(out/'client.goose'),'--stdlib',str(TOOL/'stdlib-web'),'-O2','--wasm-max-pages','256','-o',str(output_path(ROOT,plan,'publicWasm'))],cwd=ROOT,check=True)
 template=(ROOT/plan['serverTemplate']).read_text().replace('__MODEL__',namespace).replace('__SLUG__',slug);(out/(namespace+'_page.goose')).write_text(template)
 finish(ROOT,slug,before,plan)
 return json.loads((out/'manifest.json').read_text())
if __name__=='__main__':
 p=argparse.ArgumentParser();p.add_argument('--profile',choices=PROFILES,default='owned-text');a=p.parse_args();build(a.profile)

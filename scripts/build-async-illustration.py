#!/usr/bin/env python3
"""Compile the actual GSX illustration for the focused browser fixture."""
from pathlib import Path
import subprocess,shutil,base64
root=Path(__file__).resolve().parents[1];out=root/'build/async-illustration';generated=out/'generated'
subprocess.run(['scripts/gsxc','website/visualizations/async-execution.gsx','--root','AsyncIllustration','--namespace','execution_animation_model','--out',str(generated)],cwd=root,check=True)
(out/'model').mkdir(parents=True,exist_ok=True)
shutil.copyfile(generated/'execution_animation_model.goose',out/'model/execution_animation_model.goose')
fixture=out/'render.goose';fixture.write_text('''import std;
import os;
import execution_animation_model from "./model";
fn main() {
 var image:execution_animation_model::State[1]=[execution_animation_model::initial()];
 var html:u8[>..]=[];execution_animation_model::html(html,image[0]);
 assert(write_file("build/async-illustration/body.html",html));
 assert(write_file("build/async-illustration/state.bin",to_bytes(image)));
}
''')
subprocess.run(['scripts/goose','build','--debug','-o',str(out/'render'),str(fixture)],cwd=root,check=True)
subprocess.run([str(out/'render')],cwd=root,check=True)
tool=root/'.tools/goose-to-wasm-v2026.6-10-linux-x64'
subprocess.run([str(tool/'bin/goosew'),str(generated/'client.goose'),'--stdlib',str(tool/'stdlib-web'),'-O2','--wasm-max-pages','256','-o',str(out/'animation.wasm')],cwd=root,check=True)
image=base64.b64encode((out/'state.bin').read_bytes()).decode()
(out/'index.html').write_text('''<!doctype html><html lang="en"><head><meta charset="utf-8"><meta name="viewport" content="width=device-width,initial-scale=1"><link rel="stylesheet" href="/site.css"><link rel="stylesheet" href="/async-execution.css"><script src="/document-clock.js" defer></script></head><body><div id="solid-view">'''+(out/'body.html').read_text()+'''</div><script type="module">
import {createSolid} from '/solid-bridge.js';
globalThis.gooseSolid=await createSolid('/animation.wasm',Uint8Array.from(atob("'''+image+'''"),c=>c.charCodeAt(0)));gooseSolid.bind();
</script></body></html>''')

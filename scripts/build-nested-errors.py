#!/usr/bin/env python3
"""Compile the actual nested Errored source and matched native/browser outputs."""
from pathlib import Path
import subprocess,json,re
from example_profile import capture,finish
ROOT=Path(__file__).resolve().parents[1];TOOL=ROOT/'.tools/goose-to-wasm-v2026.6-10-linux-x64';OUT=ROOT/'build/nested-errors'
def build():
 before,plan=capture(ROOT,"nested-errored")
 OUT.mkdir(exist_ok=True)
 support=OUT/'capabilities.input.goose';support.write_text((ROOT/'examples/async/signal-capabilities.goose').read_text().replace('namespace async_signal_model_support;','namespace nested_error_support;'))
 subprocess.run(['scripts/gsxc','examples/async/NestedErrored.gsx','--async-view','--functions','examples/async/Parallel.gsx','--support',str(support),'--support-namespace','nested_error_support','--namespace','nested_error_model','--out',str(OUT)],cwd=ROOT,check=True)
 subprocess.run([str(TOOL/'bin/goosew'),str(OUT/'client.goose'),'--stdlib',str(TOOL/'stdlib-web'),'-O2','--wasm-max-pages','256','-o',str(ROOT/'build/public/nested-errored.wasm')],cwd=ROOT,check=True)
 text=(ROOT/'examples/async/errored-server.goose').read_text().replace('errored_server','nested_error_server').replace('errored_model','nested_error_model').replace('errored-boundaries','nested-errored').replace('/examples/errored','/examples/nested-errored')
 text,matches=re.subn(r'f\.state\.error_latched\s*&&\s*\(f\.state\.failed\s*&\s*~view::ERROR_FIELDS\)\s*==\s*0', 'f.state.error_latched != 0 && (f.state.failed & ~view::error_mask(f.state)) == 0', text)
 assert matches==1, 'nested Errored adapter must replace exactly one boundary mask condition'
 manifest=json.loads((OUT/'manifest.json').read_text());fail=next(e['id']for e in manifest['events']if any(i.get('field')=='v0'and '(-'in i.get('code','')for i in e['instructions']));text=text.replace('__FAIL_EVENT__',str(fail))
 (OUT/'nested_error_server.goose').write_text(text)
 finish(ROOT,"nested-errored",before,plan)
 return manifest
if __name__=='__main__':build()

#!/usr/bin/env python3
"""Build actual nested Reveal source; policy and HTTP adapter are Goose."""
from pathlib import Path
import subprocess,json
ROOT=Path(__file__).resolve().parents[1]
OUT=ROOT/'build/nested-reveal';OUT.mkdir(parents=True,exist_ok=True)
TOOL=ROOT/'.tools/goose-to-wasm-v2026.6-10-linux-x64'
support=OUT/'capabilities.input.goose';support.write_text((ROOT/'examples/async/reveal-capabilities.goose').read_text().replace('namespace reveal_support;','namespace nested_reveal_support;',1))
subprocess.run([str(ROOT/'scripts/gsxc'),'examples/async/NestedReveal.gsx','--async-view','--async-timeout-ms','15000','--functions','examples/async/RevealFunctions.gsx','--support',str(support),'--support-namespace','nested_reveal_support','--namespace','nested_reveal_model','--out',str(OUT)],cwd=ROOT,check=True)
m=json.loads((OUT/'manifest.json').read_text());assert (m['format'],m['profile'],m['componentOwnership'])==(12,'async-view-reveal-v3',8)
subprocess.run([str(TOOL/'bin/goosew'),str(OUT/'client.goose'),'--stdlib',str(TOOL/'stdlib-web'),'-O2','--wasm-max-pages','1024','-o',str(ROOT/'build/public/nested-reveal.wasm')],cwd=ROOT,check=True)
(OUT/'nested_reveal_server.goose').write_text((ROOT/'examples/async/nested-reveal-server.goose').read_text())

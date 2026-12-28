#!/usr/bin/env python3
"""Build the compiler-generated scalar server-function component and native registry."""
from pathlib import Path
from example_profile import build_test_fixtures
import subprocess
import json
root=Path(__file__).resolve().parents[1]; out=root/'build/server_functions'
tool=root/'.tools/goose-to-wasm-v2026.6-10-linux-x64'
subprocess.run([str(root/'scripts/gsxc'),'examples/server_functions/Component.gsx','--async-view',
    '--functions','examples/server_functions/Functions.gsx','--server-functions','examples/server_functions/Server.gsx',
    '--support','examples/server_functions/capabilities.goose','--namespace','server_function_model','--out',str(out)],cwd=root,check=True)
(out/'server_function_page.goose').write_bytes((root/'examples/server_functions/page.goose').read_bytes())
if not build_test_fixtures():
    subprocess.run([str(tool/'bin/goosew'),str(out/'client.goose'),'--stdlib',str(tool/'stdlib-web'),'-O2',
                    '--wasm-max-pages','256','-o',str(root/'build/public/server-functions.wasm')],cwd=root,check=True)
    raise SystemExit(0)

manifest=json.loads((out/'server-functions.json').read_text())
name=next(f['function'] for f in manifest['functions'] if f['name']=='applicationName')
(out/'zero_argument_ids.goose').write_text('namespace zero_argument_ids;\nconst NAME:i32='+str(name)+';\n')
(out/'conformance.goose').write_bytes((root/'examples/server_functions/conformance.goose').read_bytes())
subprocess.run([str(root/'scripts/goose'),'build','--debug','-o',str(out/'conformance'),str(out/'conformance.goose')],cwd=root,check=True)
(out/'zero-conformance.goose').write_bytes((root/'examples/server_functions/zero-arguments-conformance.goose').read_bytes())
subprocess.run([str(root/'scripts/goose'),'build','--debug','-o',str(out/'zero-conformance'),str(out/'zero-conformance.goose')],cwd=root,check=True)
subprocess.run([str(tool/'bin/goosew'),str(out/'zero-conformance.goose'),'--stdlib',str(tool/'stdlib-web'),'-O2',
    '--wasm-max-pages','256','-o',str(out/'zero-conformance.wasm')],cwd=root,check=True)
subprocess.run([str(tool/'bin/goosew'),str(out/'client.goose'),'--stdlib',str(tool/'stdlib-web'),'-O2',
    '--wasm-max-pages','256','-o',str(root/'build/public/server-functions.wasm')],cwd=root,check=True)

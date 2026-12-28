#!/usr/bin/env python3
"""Build the first compiler-generated scalar async program and its parity fixture."""
from pathlib import Path
from example_profile import build_test_fixtures
import subprocess
root=Path(__file__).resolve().parents[1]
out=root/'build/compiled_async'
tool=root/'.tools/goose-to-wasm-v2026.6-10-linux-x64'
subprocess.run([str(root/'scripts/gsxc'),'examples/async/Parallel.gsx','--async','--support','examples/async/capabilities.goose',
                '--namespace','compiled_async','--out',str(out)],cwd=root,check=True)
# Remove outputs from the development-only copied-runtime layout; use one shared package.
for name in ['async_tasks.goose','async_frames.goose']:
    (out/name).unlink(missing_ok=True)
(out/'compiled_async_server.goose').write_bytes((root/'examples/async/server.goose').read_bytes())
if not build_test_fixtures():
    subprocess.run([str(tool/'bin/goosew'),str(out/'client.goose'),'--stdlib',str(tool/'stdlib-web'),'-O2',
                    '--wasm-max-pages','256','-o',str(root/'build/public/compiled-async.wasm')],cwd=root,check=True)
    raise SystemExit(0)
(out/'conformance.goose').write_bytes((root/'examples/async/conformance.goose').read_bytes())

subprocess.run([str(root/'scripts/goose'),'build','--debug','-o',str(out/'conformance'),str(out/'conformance.goose')],cwd=root,check=True)
for source,target in [('conformance.goose',out/'conformance.wasm'),('client.goose',root/'build/public/compiled-async.wasm')]:
    subprocess.run([str(tool/'bin/goosew'),str(out/source),'--stdlib',str(tool/'stdlib-web'),'-O2','--wasm-max-pages','256','-o',str(target)],cwd=root,check=True)
semantic=root/'build/async_semantics'
subprocess.run([str(root/'scripts/gsxc'),'examples/async/Semantics.gsx','--async','--support','examples/async/capabilities.goose',
                '--namespace','compiled_async','--out',str(semantic)],cwd=root,check=True)
for name in ['async_tasks.goose','async_frames.goose']:
    (semantic/name).unlink(missing_ok=True)
(semantic/'conformance.goose').write_bytes((root/'examples/async/semantics-conformance.goose').read_bytes())
subprocess.run([str(root/'scripts/goose'),'build','--debug','-o',str(semantic/'conformance'),str(semantic/'conformance.goose')],cwd=root,check=True)
subprocess.run([str(tool/'bin/goosew'),str(semantic/'conformance.goose'),'--stdlib',str(tool/'stdlib-web'),'-O2','--wasm-max-pages','256','-o',str(semantic/'conformance.wasm')],cwd=root,check=True)
multi=root/'build/async_multi_arguments'
subprocess.run([str(root/'scripts/gsxc'),'examples/async/MultiArguments.gsx','--async','--support','examples/async/capabilities.goose',
                '--namespace','compiled_multi_async','--out',str(multi)],cwd=root,check=True)
(multi/'conformance.goose').write_bytes((root/'examples/async/multi-arguments-conformance.goose').read_bytes())
subprocess.run([str(root/'scripts/goose'),'build','--debug','-o',str(multi/'conformance'),str(multi/'conformance.goose')],cwd=root,check=True)
subprocess.run([str(tool/'bin/goosew'),str(multi/'conformance.goose'),'--stdlib',str(tool/'stdlib-web'),'-O2','--wasm-max-pages','256','-o',str(multi/'conformance.wasm')],cwd=root,check=True)
boolean=root/'build/async_booleans'
subprocess.run([str(root/'scripts/gsxc'),'examples/async/Booleans.gsx','--async','--support','examples/async/capabilities.goose',
                '--namespace','compiled_boolean_async','--out',str(boolean)],cwd=root,check=True)
(boolean/'conformance.goose').write_bytes((root/'examples/async/booleans-conformance.goose').read_bytes())
subprocess.run([str(root/'scripts/goose'),'build','--debug','-o',str(boolean/'conformance'),str(boolean/'conformance.goose')],cwd=root,check=True)
subprocess.run([str(tool/'bin/goosew'),str(boolean/'conformance.goose'),'--stdlib',str(tool/'stdlib-web'),'-O2','--wasm-max-pages','256','-o',str(boolean/'conformance.wasm')],cwd=root,check=True)

zero=root/'build/async_zero_arguments'
subprocess.run([str(root/'scripts/gsxc'),'examples/async/ZeroArguments.gsx','--async','--support','examples/async/capabilities.goose',
                '--namespace','compiled_zero_async','--out',str(zero)],cwd=root,check=True)
(zero/'conformance.goose').write_bytes((root/'examples/async/zero-arguments-conformance.goose').read_bytes())
subprocess.run([str(root/'scripts/goose'),'build','--debug','-o',str(zero/'conformance'),str(zero/'conformance.goose')],cwd=root,check=True)
subprocess.run([str(tool/'bin/goosew'),str(zero/'conformance.goose'),'--stdlib',str(tool/'stdlib-web'),'-O2','--wasm-max-pages','256','-o',str(zero/'conformance.wasm')],cwd=root,check=True)

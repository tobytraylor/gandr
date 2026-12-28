#!/usr/bin/env python3
"""Build the bounded GSX async signal bridge and its native/Wasm parity fixture."""
from pathlib import Path
from example_profile import build_test_fixtures
import subprocess
root=Path(__file__).resolve().parents[1]; out=root/'build/async_signals'
tool=root/'.tools/goose-to-wasm-v2026.6-10-linux-x64'
subprocess.run([str(root/'scripts/gsxc'),'examples/async/Signals.gsx','--async-view','--functions','examples/async/Parallel.gsx',
                '--support','examples/async/signal-capabilities.goose','--namespace','async_signal_model','--out',str(out)],cwd=root,check=True)
(out/'async_signal_server.goose').write_bytes((root/'examples/async/signal-server.goose').read_bytes())
if not build_test_fixtures():
    subprocess.run([str(tool/'bin/goosew'),str(out/'client.goose'),'--stdlib',str(tool/'stdlib-web'),'-O2',
                    '--wasm-max-pages','256','-o',str(root/'build/public/async-signals.wasm')],cwd=root,check=True)
    raise SystemExit(0)
(out/'conformance.goose').write_bytes((root/'examples/async/signals-conformance.goose').read_bytes())

subprocess.run([str(root/'scripts/goose'),'build','--debug','-o',str(out/'conformance'),str(out/'conformance.goose')],cwd=root,check=True)
for source,target in [('conformance.goose',out/'conformance.wasm'),('client.goose',root/'build/public/async-signals.wasm')]:
    # The conformance executable keeps several large returned owners/temporaries
    # in one activation; it needs more arena space than the deployed client.
    pages='1024' if source=='conformance.goose' else '256'
    subprocess.run([str(tool/'bin/goosew'),str(out/source),'--stdlib',str(tool/'stdlib-web'),'-O2','--wasm-max-pages',pages,'-o',str(target)],cwd=root,check=True)
dependency=root/'build/async_signal_dependencies'
subprocess.run([str(root/'scripts/gsxc'),'examples/async/SignalDependencies.gsx','--async-view','--functions','examples/async/Parallel.gsx',
                '--support','examples/async/signal-capabilities.goose','--support-namespace','async_signal_model_support','--namespace','async_dependency_model','--out',str(dependency)],cwd=root,check=True)
(dependency/'conformance.goose').write_bytes((root/'examples/async/signal-dependencies-conformance.goose').read_bytes())
subprocess.run([str(root/'scripts/goose'),'build','--debug','-o',str(dependency/'conformance'),str(dependency/'conformance.goose')],cwd=root,check=True)
subprocess.run([str(tool/'bin/goosew'),str(dependency/'conformance.goose'),'--stdlib',str(tool/'stdlib-web'),'-O2','--wasm-max-pages','256','-o',str(dependency/'conformance.wasm')],cwd=root,check=True)

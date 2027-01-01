"""Prepare the Goose/Wasm scene used by the landing page."""
from pathlib import Path
import subprocess
import sys
from tempfile import TemporaryDirectory


def prepare_landing_graphics(root, graph=None):
    sys.path.insert(0, str(root/'scripts'))
    from gandr_build_cache import run_cached_stage

    sdk = root/'.tools/goose-to-wasm-v2026.6-10-linux-x64'
    compiler = sdk/'bin/goosew'
    stdlib = sdk/'stdlib-web'
    toolchain = [Path(__file__), compiler, *sorted(p for p in stdlib.rglob('*') if p.is_file())]
    flags = ['-O2', '--wasm-max-pages', '64']

    shared = root/'website/graphics/scene_panels/scene_panels.goose'
    sources = [shared]
    targets = []
    changed = False
    for name in ('async-rendering', 'coherent-updates'):
        source = root/'website/graphics'/f'{name.replace("-", "_")}.goose'
        target = root/'build/public/graphics/effects'/f'{name}.wasm'
        sources.append(source)
        targets.append(target)

        def compile_scene():
            target.parent.mkdir(parents=True, exist_ok=True)
            with TemporaryDirectory(prefix=f'.{name}-', dir=target.parent) as temporary:
                candidate = Path(temporary)/target.name
                subprocess.run([compiler, source, '--stdlib', stdlib, *flags, '-o', candidate], cwd=root, check=True)
                candidate.replace(target)

        result = run_cached_stage('landing-'+name, inputs=[source, shared, *toolchain], outputs=[target],
                                  context={'flags': flags}, run=compile_scene, root=root)
        changed |= result.status != 'reused'

    if graph:
        graph.record('landing-graphics', [*sources, *toolchain], targets, fresh=changed)
    return changed

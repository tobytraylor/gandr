from __future__ import annotations

import json
import tempfile
from pathlib import Path
import sys

MAIN = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(MAIN / 'website'))
from buildtools.example_tasks import example_files
from buildtools.generation_tasks import capabilities, examples, navigation
from buildtools.generation_tasks import capability_files


def put(root: Path, relative: str, text: str = 'x') -> Path:
    path = root / relative
    path.parent.mkdir(parents=True, exist_ok=True)
    path.write_text(text)
    return path


def fixture(root: Path) -> None:
    for path in ('website/generate.py', 'website/requirements.txt', 'website/buildtools/example_tasks.py',
                 'scripts/gsexamples', 'scripts/compiler_bootstrap.py', 'scripts/goose', 'scripts/gsxc',
                 'tools/examples.goose', 'tools/render-site-nav.goose', 'tools/capabilities.goose', 'scripts/gscapabilities',
                 'website/examples/catalog.goose',
                 'website/buildtools/site_nav.py',
                 'docs/design/burndown.md'):
        put(root, path)
    for directory in ('website/documentation', 'packages/compiler', 'packages/formatting', 'packages/highlight',
                      'packages/runtime/tasks/third_party/goose_text', 'tools/verification/profile_plan',
                      'tools/verification/example_evidence'):
        put(root, directory + '/seed.goose')
    put(root, 'website/components.gsx')
    put(root, 'website/features/catalog.goose')
    put(root, 'website/roadmap/roadmap_catalog.goose')
    put(root, 'website/snippets/Counter.gsx')
    put(root, 'examples/demo/App.gsx', 'app')
    put(root, 'examples/demo/helper.goose', 'helper')
    put(root, 'website/routes/learn/examples/demo.gsx', 'ExampleDemo')
    manifest = {'version': 1, 'examples': [{'path': '/learn/examples/demo', 'section': 'examples',
        'source': 'examples/demo/App.gsx', 'project': 'examples/demo', 'projectFiles': [
            {'path': 'App.gsx', 'sha256': '0' * 64}, {'path': 'helper.goose', 'sha256': '0' * 64}],
        'chapter': ''}]}
    put(root, 'build/site-examples/manifest.json', json.dumps(manifest))
    modules = {'version': 1, 'aggregate': 'build/site-examples/examples.gsx',
               'modules': [{'file': 'build/site-examples/modules/ExampleDemo.gsx', 'sha256': '0' * 64}]}
    put(root, 'build/site-examples/modules.json', json.dumps(modules))
    for path in ('build/site-examples/examples.gsx', 'build/site-examples/modules/ExampleDemo.gsx',
                 'build/site-examples/source-map/example_sources.goose'):
        put(root, path)
    put(root, 'docs/examples.json', json.dumps({'snippets': [{'id': 'doc', 'file': 'website/snippets/Counter.gsx', 'stdout': '1'}]}))
    put(root, 'build/doc-examples/snippets.gsx')
    out = root / 'build/doc-run'
    put(root, 'build/doc-examples/snippets.json', json.dumps({'report': str(out / 'report.json'), 'plan': str(out / 'plan.json')}))
    put(root, 'build/doc-run/report.json', json.dumps({'cases': [{'id': 'doc', 'status': 'passed', 'wasmSha256': 'x'}]}))
    put(root, 'build/doc-run/plan.json', json.dumps({'cases': [{'id': 'doc', 'directory': str(out / 'doc')}]}))
    put(root, 'build/doc-run/doc/native'); put(root, 'build/doc-run/doc/client.wasm')
    put(root, 'build/site-capabilities/manifest.json', json.dumps({'coreComparisons': [], 'assets': {}}))


def main() -> None:
    with tempfile.TemporaryDirectory(prefix='gandr-doit-prep-') as temp:
        root = Path(temp)
        fixture(root)
        counts = {'examples': 0, 'capabilities': 0, 'navigation': 0}

        def action(name):
            counts[name] += 1
            if name == 'examples':
                _, targets, _ = example_files(root)
            elif name == 'capabilities':
                targets = capability_files(root)[1]
            else:
                targets = {root / 'build/site-nav/navbar.html'}
            source = {'examples': root / 'examples/demo/App.gsx',
                      'capabilities': root / 'website/features/catalog.goose',
                      'navigation': root / 'website/components.gsx'}[name].read_text()
            for target in targets:
                if target.name in {'manifest.json', 'modules.json'} and target.exists():
                    continue
                target.parent.mkdir(parents=True, exist_ok=True)
                target.write_text(source)

        def run(name):
            return {'examples': examples, 'capabilities': capabilities,
                    'navigation': navigation}[name](root, lambda: action(name))

        assert run('examples') is True and counts['examples'] == 1
        assert run('examples') is False and counts['examples'] == 1
        put(root, 'unrelated.txt', 'changed'); assert run('examples') is False
        put(root, 'examples/demo/helper.goose', 'changed'); assert run('examples') is True
        assert (root / 'build/site-examples/examples.gsx').read_text() == 'app'
        put(root, 'examples/demo/App.gsx', 'app-revised'); assert run('examples') is True
        assert (root / 'build/site-examples/examples.gsx').read_text() == 'app-revised'
        (root / 'build/site-examples/modules/ExampleDemo.gsx').unlink(); assert run('examples') is True
        (root / 'build/site-examples/examples.gsx').write_text('corrupt'); assert run('examples') is True
        assert (root / 'build/site-examples/examples.gsx').read_text() == 'app-revised'
        assert run('capabilities') is True and run('capabilities') is False
        put(root, 'website/features/catalog.goose', 'changed'); assert run('capabilities') is True
        assert (root / 'build/site-capabilities/features.gsx').read_text() == 'changed'
        (root / 'build/site-capabilities/features.gsx').unlink(); assert run('capabilities') is True
        assert run('navigation') is True and run('navigation') is False
        put(root, 'website/components.gsx', 'changed'); assert run('navigation') is True
        assert (root / 'build/site-nav/navbar.html').read_text() == 'changed'
        (root / 'build/site-nav/navbar.html').unlink(); assert run('navigation') is True
        print('PASS doit preparation declarations: cold, warm, unrelated, relevant and repair paths')


if __name__ == '__main__':
    main()

from __future__ import annotations

import json
import os
import tempfile
from pathlib import Path
import sys
from unittest.mock import patch

MAIN = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(MAIN / 'website'))
from buildtools.example_tasks import example_files
from buildtools.generation_tasks import capabilities, examples, navigation, include_selection
from buildtools.page_dependencies import include_projection
from buildtools.generation_tasks import capability_files, WatchTasks, run_task


def put(root: Path, relative: str, text: str = 'x') -> Path:
    path = root / relative
    path.parent.mkdir(parents=True, exist_ok=True)
    path.write_text(text)
    return path


def fixture(root: Path) -> None:
    for path in ('website/generate.py', 'website/requirements.txt', 'website/buildtools/example_tasks.py', 'website/buildtools/fingerprints.py', 'website/buildtools/page_dependencies.py',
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
    manifest = {'version': 1, 'examples': [{'path': '/learn/examples/demo', 'component': 'ExampleDemo', 'preview': '', 'section': 'examples',
        'source': 'examples/demo/App.gsx', 'project': 'examples/demo', 'projectFiles': [
            {'path': 'App.gsx', 'sha256': '0' * 64}, {'path': 'helper.goose', 'sha256': '0' * 64}],
        'chapter': ''}]}
    put(root, 'build/site-examples/manifest.json', json.dumps(manifest))
    modules = {'version': 1, 'aggregate': 'build/site-examples/examples.gsx',
               'modules': [{'file': 'build/site-examples/modules/ExampleDemo.gsx', 'sha256': '0' * 64,
                            'symbols': ['ExampleDemo'], 'requires': {'ExampleDemo': []}}]}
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
    # Native bootstrap supplies the tool/import closure; Python does not keep
    # another hardcoded compiler-package inventory for example generation.
    put(root,'build/gsexamples.bootstrap.json',json.dumps({'format':3,'buildContext':None,
        'inputs':{str(p):'hash' for p in (root/'packages').rglob('*.goose')}}))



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
        # A fresh compiler manifest can discover another source. Install that
        # edge immediately so its next edit reaches the navbar task.
        (root/'build/site-nav/navbar.html').unlink()
        graph=WatchTasks();graph.begin([]);helper=put(root,'website/nav-helper.gsx','first')
        def render_nav():
            put(root,'build/site-nav/navbar.html',helper.read_text())
            put(root,'build/site-nav/manifest.json',json.dumps({'root':'SiteNav','dependencies':[
                {'path':'website/components.gsx'},{'path':'website/nav-helper.gsx'}]}))
        graph.call('navigation',lambda:navigation(root,render_nav))
        assert helper in graph.nodes['navigation']['inputs']
        helper.write_text('second');graph.begin([helper])
        assert graph.call('navigation',lambda:navigation(root,render_nav))
        assert (root/'build/site-nav/navbar.html').read_text()=='second'
        # Existing doit declarations also supply watch edges. A same-content
        # intermediate output stops traversal; a new value reaches its consumer.
        source=put(root,'input.txt','one'); intermediate=root/'build/intermediate.txt'
        final=root/'build/final.txt'; graph=WatchTasks(); calls=[]
        def batch(changed):
            graph.begin(changed)
            def first():
                calls.append('first'); intermediate.write_text(source.read_text().split(':')[0])
            def second():
                calls.append('second'); final.write_text(intermediate.read_text().upper())
            for name,action,deps,target in [('first',first,{source},intermediate),('second',second,{intermediate},final)]:
                graph.call(name,lambda name=name,action=action,deps=deps,target=target:
                    run_task(root,name,action,deps,[target]))
        batch([]);assert calls==['first','second'] and final.read_text()=='ONE'
        calls.clear();batch([root/'unrelated.txt']);assert calls==[]
        source.write_text('one:comment');batch([source]);assert calls==['first']
        calls.clear();source.write_text('two');batch([source])
        assert calls==['first','second'] and final.read_text()=='TWO', (calls,final.read_text(),graph.dirty)
        calls.clear();intermediate.unlink();batch([intermediate])
        assert calls==['first'] and final.read_text()=='TWO'
        # Include selection is keyed by graph metadata, not generated module
        # content. A SHA-only catalog edit must reuse the selection; a requires
        # edit must regenerate it, and a missing output must repair itself.
        request = root/'build/site-plan/request.json'; request.parent.mkdir(parents=True,exist_ok=True)
        request.write_text(json.dumps({'version':1,'routes':[]})+'\n')
        projection = root/'build/site-plan/include-projection.json'
        projection.write_text(json.dumps(include_projection(root))+'\n')
        catalog_path=root/'build/site-examples/modules.json'
        expected_projection=include_projection(root)
        stamp=catalog_path.stat();os.utime(catalog_path,ns=(1,stamp.st_mtime_ns))
        assert include_projection(root)==expected_projection, 'cold-read atime is not a content mutation'
        original_read=Path.read_text
        def mutate_after_read(path,*args,**kwargs):
            value=original_read(path,*args,**kwargs)
            if path==catalog_path:path.write_text(value+' ')
            return value
        with patch.object(Path,'read_text',mutate_after_read):
            try:include_projection(root)
            except ValueError as error:assert 'metadata changed' in str(error)
            else:raise AssertionError('concurrent metadata writes must still fail')
        selection = root/'build/site-plan/includes.json'; selection.write_text('old\n')
        graph=WatchTasks();graph.begin([]);include_calls=[]
        def select_action():
            include_calls.append('selection');selection.write_text('new\n')
        assert graph.call('include_selection',lambda:include_selection(root,request,selection,select_action,projection))
        include_calls.clear()
        catalog_path=root/'build/site-examples/modules.json'; catalog=json.loads(catalog_path.read_text())
        catalog['modules'][0]['sha256']='f'*64;catalog_path.write_text(json.dumps(catalog))
        graph.begin([catalog_path]);assert not graph.call('include_selection',lambda:include_selection(root,request,selection,select_action,projection));assert not include_calls
        catalog['modules'][0]['requires']['ExampleDemo']=['ExampleDependency'];catalog_path.write_text(json.dumps(catalog))
        projection.write_text(json.dumps(include_projection(root))+'\n');graph.begin([projection]);assert graph.call('include_selection',lambda:include_selection(root,request,selection,select_action,projection));assert include_calls==['selection']
        selection.unlink();include_calls.clear();graph.begin([selection]);assert graph.call('include_selection',lambda:include_selection(root,request,selection,select_action,projection));assert include_calls==['selection']
        print('PASS doit preparation declarations: cold, warm, unrelated, relevant and repair paths')


if __name__ == '__main__':
    main()

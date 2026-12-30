"""Dependency-based website preparation; compilation remains in Gandr."""
from pathlib import Path
import json
import os
import sys
from .source_project import _identity


def run_task(root, name, action, dependencies, targets, *, state=None, valid=True, configuration=None):
    try:
        from doit.cmd_base import ModuleTaskLoader
        from doit.doit_cmd import DoitMain
        from doit.tools import config_changed
    except ImportError as error:
        raise ValueError('Website watch requires doit; run make setup-website and use make dev') from error
    state = state or root/'build/website-source-plan/tasks'/(name+'.json')
    state.parent.mkdir(parents=True, exist_ok=True)
    dependencies = sorted(set(dependencies) | {Path(__file__), Path(__file__).with_name('source_project.py'),
                                               root/'website/generate.py', root/'website/requirements.txt'})
    target_paths = targets if callable(targets) else lambda: targets
    target_files = sorted(set(target_paths()))
    identities = {str(path): _identity(path) for path in dependencies}
    executed = False

    def prepare():
        nonlocal executed
        action()
        if identities != {str(path): _identity(path) for path in dependencies}:
            raise ValueError(name+' inputs changed during preparation; retry before export')
        executed = True

    def outputs_unchanged(task, values):
        task.value_savers.append(lambda: {'outputs': {str(path): _identity(path) for path in target_paths()}})
        return values.get('outputs') == {str(path): _identity(path) for path in target_files}

    def create_task():
        return {'actions': [prepare], 'file_dep': list(map(str, dependencies)),
                'targets': list(map(str, target_files)),
                'uptodate': [config_changed({'inputs': identities, 'configuration': configuration}), valid, outputs_unchanged]}

    config = {'dep_file': str(state), 'backend': 'json',
              'verbosity': 2, 'reporter': 'error-only', 'outfile': sys.stderr}
    loader = ModuleTaskLoader({'task_'+name: create_task, 'DOIT_CONFIG': config})
    if DoitMain(loader, config_filenames=()).run([name]):
        raise ValueError(name+' preparation failed; retaining the last generated source project')
    return executed


def documentation(root, action, *, registry=None, out=None, target=None):
    registry = registry or root/'docs/examples.json'
    out = out or root/'build/website-source-plan/documentation'
    target = target or root/'build/doc-examples'
    out.mkdir(parents=True, exist_ok=True)
    contents = json.loads(registry.read_text())
    dependencies = {registry, Path(__file__), root/'website/generate.py',
                    root/'tools/doctest.goose', root/'scripts/gsdoc',
                    root/'scripts/compiler_bootstrap.py', root/'scripts/goose',
                    root/'website/requirements.txt'}
    try:
        dependencies.update(root/name for name in contents['files'])
        dependencies.update(root/entry['file'] for kind in ('snippets', 'inline') for entry in contents.get(kind, []))
    except (KeyError, TypeError) as error:
        raise ValueError('Invalid documentation registry dependencies: '+str(error)) from error
    plan = out/'plan.json'
    def targets():
        values = [plan, target/'snippets.gsx']
        try:
            values += [target/'previews'/(case['id']+'.gsx')
                       for case in json.loads(plan.read_text())['cases'] if case.get('preview')]
        except (OSError, ValueError, KeyError, TypeError, AttributeError):
            pass
        return values
    return run_task(root, 'documentation', action, dependencies, targets,
                    state=out/'doit.json')


def _manifest(path):
    try:
        value = json.loads(path.read_text())
        return value if isinstance(value, dict) else None
    except (OSError, ValueError):
        return None


def capability_files(root):
    out = root/'build/site-capabilities'
    dependencies = {root/'docs/design/burndown.md', root/'tools/capabilities.goose',
                    root/'scripts/gscapabilities', root/'scripts/compiler_bootstrap.py', root/'scripts/goose'}
    for directory in ('website/features', 'website/roadmap'):
        dependencies.update((root/directory).glob('*.goose'))
    targets = {out/name for name in ('manifest.json', 'features.gsx', 'burndown.gsx',
                                    'roadmap.gsx', 'listing.gsx', 'feature_assets.goose')}
    manifest = _manifest(out/'manifest.json')
    valid = manifest is not None
    try:
        for row in manifest['coreComparisons']:
            dependencies.update(root/row[key] for key in ('source', 'pendingSource') if row.get(key))
        targets.update(out/row['path'] for row in manifest['assets'].values())
    except (KeyError, TypeError, AttributeError):
        valid = False
    return dependencies, targets, valid


def capabilities(root, action):
    dependencies, _, valid = capability_files(root)
    return run_task(root, 'capabilities', action, dependencies,
                    lambda: capability_files(root)[1], valid=valid)


def navigation(root, action):
    dependencies = {root/name for name in ('website/components.gsx', 'website/buildtools/site_nav.py',
                    'tools/render-site-nav.goose', 'scripts/gsxc', 'scripts/goose', 'scripts/compiler_bootstrap.py')}
    return run_task(root, 'navigation', action, dependencies, [root/'build/site-nav/navbar.html'])


def examples(root, action):
    from .example_tasks import example_files, example_targets
    dependencies, _, valid = example_files(root)
    dependencies.add(root/'website/buildtools/example_tasks.py')
    return run_task(root, 'examples', action, dependencies,
                    lambda: example_targets(root), valid=valid)


def _bootstrap_files(root, name):
    binary = root/'build'/name
    receipt = binary.with_name(name+'.bootstrap.json')
    data = _manifest(receipt)
    dependencies = {root/'scripts/compiler_bootstrap.py', root/'scripts/goose'}
    targets = {binary, receipt}
    directories = {}
    valid = data is not None and data.get('format') == 3
    try:
        for path, value in data['inputs'].items():
            path = Path(path)
            if value == 'directory':
                with os.scandir(path) as entries:
                    directories[str(path)] = sorted((e.name, e.is_dir(follow_symlinks=False), e.is_symlink()) for e in entries)
            else:
                dependencies.add(path)
        if data.get('buildContext'):
            targets.add(binary.with_name(name+'.checked-cc'))
    except (OSError, KeyError, TypeError, AttributeError):
        valid = False
    context = {'directories': directories, 'gooseConfig': _identity(root/'.goose-home/config'),
               'environment': {key: os.environ.get(key) for key in
                   ('PATH', 'CC', 'CFLAGS', 'LDFLAGS', 'GOOSE_CC', 'GOOSE_CFLAGS', 'GOOSE_LDFLAGS')}}
    return dependencies, targets, valid, context


def sitemap(root, routes, output, action):
    from .source_project import write_changed
    plan = root/'build/website-source-plan/sitemap-input.json'
    # The sitemap consumes URL paths, so page prose/title edits do not dirty it.
    write_changed(plan, (json.dumps({'routes': [{'path': row['path']} for row in routes]}, sort_keys=True)+'\n').encode())
    dependencies, _, valid, context = _bootstrap_files(root, 'website-sitemap')
    dependencies.update({plan, root/'website/buildtools/sitemap.py', root/'website/buildtools/sitemap.goose'})
    return run_task(root, 'sitemap', lambda: action(plan), dependencies,
                    lambda: _bootstrap_files(root, 'website-sitemap')[1] | {output/'sitemap.xml', output/'robots.txt'},
                    valid=valid, configuration=context)


def include_selection(root, request, output, action):
    catalog = root/'build/site-examples/modules.json'
    dependencies = {request, catalog, root/'build/site-examples/manifest.json',
                    root/'website/buildtools/page_dependencies.py', root/'website/buildtools/fingerprints.py'}
    valid = True
    try:
        job, modules = _manifest(request), _manifest(catalog)
        paths = list(job['shared']) + job.get('optional', [])
        for row in job['routes']:
            paths += [row['file'], *row.get('layouts', []), *row.get('includes', []), *row.get('dependencies', [])]
        paths += [modules['aggregate'], *(row['file'] for row in modules['modules'])]
        dependencies.update(root/path for path in paths)
    except (KeyError, TypeError, AttributeError):
        valid = False
    return run_task(root, 'include_selection', action, dependencies, [output], valid=valid)

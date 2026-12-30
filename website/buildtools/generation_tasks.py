"""Dependency-based website preparation; compilation remains in Gandr."""
from pathlib import Path
from contextvars import ContextVar
import hashlib
import json
import os
import sys
from .source_project import _identity

_watch = ContextVar('website_watch_tasks', default=None)


class WatchTasks:
    """Select existing doit tasks from changed files; doit still owns execution."""
    def __init__(self):
        self.nodes = {}
        self.dirty = set()
        self.changed_outputs = set()
        self.generated = {}
        self.structural = False

    def begin(self, changed, *, structural=False):
        self.dirty = {Path(path).absolute() for path in changed}
        self.changed_outputs = set()
        self.generated = {}
        self.structural = structural
        self.example_displays = {'regenerated': [], 'navigation': False, 'invocations': 0}

    def call(self, name, action):
        previous = self.nodes.get(name)
        if previous and not self.structural and not self.dirty.intersection(previous['inputs'] | previous['outputs'].keys()):
            return False
        token = _watch.set(self)
        try:
            return action()
        finally:
            _watch.reset(token)

    def record(self, name, dependencies, targets, *, fresh=False):
        previous = self.nodes.get(name, {}).get('outputs', {})
        outputs = {}
        for path in targets:
            path = Path(path).absolute()
            stamp = _identity(path)
            old = previous.get(path)
            if not fresh and old and old[0] == stamp:
                outputs[path] = old
            else:
                sha = hashlib.sha256(path.read_bytes()).hexdigest() if stamp else None
                if _identity(path) != stamp:
                    raise ValueError('Task output changed during preparation: '+str(path))
                outputs[path] = (stamp, sha)
            self.generated[path] = outputs[path][1] or 'missing'
            if not old or old[1] != outputs[path][1]:
                self.dirty.add(path); self.changed_outputs.add(path)
            else:
                self.dirty.discard(path)
        for path in previous.keys() - outputs.keys():
            self.dirty.add(path); self.changed_outputs.add(path)
        self.nodes[name] = {'inputs': {Path(path).absolute() for path in dependencies}, 'outputs': outputs}

    def produced(self, path, data):
        self.dirty.add(path)
        self.generated[path] = hashlib.sha256(data).hexdigest()

    def files(self):
        return {path for node in self.nodes.values() for path in node['inputs'] | node['outputs'].keys()}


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
    watch = _watch.get()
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
                'uptodate': [config_changed({'inputs': identities, 'configuration': configuration}), valid, outputs_unchanged,
                             not (watch and watch.dirty.intersection(set(dependencies) | set(target_files)))]}

    config = {'dep_file': str(state), 'backend': 'json',
              'verbosity': 2, 'reporter': 'error-only', 'outfile': sys.stderr}
    loader = ModuleTaskLoader({'task_'+name: create_task, 'DOIT_CONFIG': config})
    if DoitMain(loader, config_filenames=()).run([name]):
        raise ValueError(name+' preparation failed; retaining the last generated source project')
    if watch:
        watch.record(name, dependencies, target_paths(), fresh=executed)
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


def _manifest_files(root, manifest, key='dependencies'):
    """Return existing source files recorded by a prior native manifest.

    Manifests are only a warm-start index: cold bootstrap still uses the
    explicit fallback in each task.  Paths are accepted only inside the
    project so a stale or foreign manifest cannot add arbitrary dependencies.
    """
    files = set()
    for row in (manifest or {}).get(key, []):
        raw = row.get('path') if isinstance(row, dict) else None
        if not isinstance(raw, str):
            continue
        path = Path(raw)
        if path.is_absolute():
            try:
                path = path.relative_to(root)
            except ValueError:
                continue
        candidate = (root / path).resolve()
        if candidate.is_relative_to(root) and candidate.is_file():
            files.add(candidate)
    return files


def capability_files(root):
    out = root/'build/site-capabilities'
    dependencies = {root/'tools/capabilities.goose',
                    root/'scripts/gscapabilities', root/'scripts/compiler_bootstrap.py', root/'scripts/goose'}
    for directory in ('website/features', 'website/roadmap'):
        dependencies.update((root/directory).glob('*.goose'))
    targets = {out/name for name in ('manifest.json', 'features.gsx', 'burndown.gsx',
                                    'roadmap.gsx', 'listing.gsx', 'feature_assets.goose')}
    manifest = _manifest(out/'manifest.json')
    valid = manifest is not None
    recorded_source = (manifest or {}).get('source')
    if isinstance(recorded_source, str):
        candidate = (root / recorded_source).resolve()
        if candidate.is_relative_to(root) and candidate.is_file():
            dependencies.add(candidate)
    if root/'docs/design/burndown.md' not in dependencies:
        # Preserve the cold-bootstrap dependency when no usable source is in
        # the previous native manifest.
        dependencies.add(root/'docs/design/burndown.md')
    try:
        for row in manifest['coreComparisons']:
            dependencies.update(root/row[key] for key in ('source', 'pendingSource') if row.get(key))
        targets.update(out/row['path'] for row in manifest['assets'].values())
    except (KeyError, TypeError, AttributeError):
        valid = False
    return dependencies, targets, valid


def capabilities(root, action):
    dependencies, _, valid = capability_files(root)
    executed = run_task(root, 'capabilities', action, dependencies,
                        lambda: capability_files(root)[1], valid=valid)
    if executed and (watch := _watch.get()):
        current, targets, _ = capability_files(root)
        shared = watch.nodes['capabilities']['inputs'] - dependencies
        watch.record('capabilities', shared | current, targets, fresh=True)
    return executed


def navigation(root, action):
    dependencies = {root/name for name in ('website/buildtools/site_nav.py',
                    'tools/render-site-nav.goose', 'scripts/gsxc', 'scripts/goose', 'scripts/compiler_bootstrap.py')}
    manifest = _manifest(root/'build/site-nav/manifest.json')
    recorded = _manifest_files(root, manifest) if manifest and manifest.get('root')=='SiteNav' else set()
    sources = recorded or {root/'website/components.gsx'}
    dependencies.update(sources)
    targets = [root/'build/site-nav/navbar.html']
    executed = run_task(root, 'navigation', action, dependencies, targets)
    if executed and (watch := _watch.get()):
        manifest = _manifest(root/'build/site-nav/manifest.json')
        current = _manifest_files(root, manifest) if manifest and manifest.get('root')=='SiteNav' else set()
        watch.record('navigation', (watch.nodes['navigation']['inputs'] - sources) |
                     (current or {root/'website/components.gsx'}), targets, fresh=True)
    return executed


def examples(root, action, *, batch=None):
    from .example_tasks import example_files, example_targets, declared_nodes
    # One validated declaration snapshot per side of the generator invocation.
    # Target callbacks in doit may run several times; they need no reparsing.
    nodes=declared_nodes(root)
    targets=example_targets(root,declarations=nodes)
    common,_,boot_valid,context=_bootstrap_files(root,'gsexamples')
    dependencies, _, valid = example_files(root,declarations=nodes,targets=targets,
                                          bootstrap=(common,boot_valid))
    # Internal edges remain in the per-example graph; a batched invocation
    # produces these files itself and must be able to repair missing outputs.
    dependencies.difference_update(targets)
    dependencies.add(root/'website/buildtools/example_tasks.py')
    watch=_watch.get()
    common.add(root/'website/buildtools/example_tasks.py')
    full=(not watch or not nodes or watch.structural or bool(watch.dirty.intersection(common))
          or any('example:'+name not in watch.nodes for name in nodes))
    selected=[]
    if nodes and watch and not full:
        full=bool(watch.dirty.intersection(nodes['navigation']['inputs']|nodes['navigation']['targets']))
        selected=[name for name,node in nodes.items() if name not in {'navigation','assembly'}
                  and watch.dirty.intersection(node['inputs']|node['targets'])]
    def prepare():
        nonlocal nodes,targets
        (action if full or batch is None else lambda:batch(selected))()
        # Generation may change the dependency/target membership. Install the
        # new declarations before doit records outputs and the watch graph.
        nodes=declared_nodes(root)
        targets=example_targets(root,declarations=nodes)
    executed=run_task(root,'examples',prepare,dependencies,lambda:targets,
                      valid=valid,configuration=context)
    if watch and nodes:
        for name,node in nodes.items():
            watch.record('example:'+name,common|node['inputs'],node['targets'],
                         fresh=executed and (full or name=='assembly' or name in selected))
        watch.example_displays={'regenerated':[name for name in nodes if name not in {'navigation','assembly'}] if full and executed else selected if executed else [],
                                'navigation':full and executed,'invocations':int(executed)}
    return executed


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


def include_selection(root, request, output, action, projection=None):
    projection = projection or root/'build/website-source-plan/include-projection.json'
    dependencies = {request, projection,
                    root/'website/buildtools/page_dependencies.py', root/'website/buildtools/fingerprints.py'}
    valid = True
    try:
        job, modules = _manifest(request), _manifest(projection)
        # The request and module catalog contain the dependency graph: route
        # references, providers, symbols and requires. Module bodies and their
        # aggregate are content inputs to the compiler, not graph declarations.
        # Content remains checked by generation and exact source export. Only
        # graph metadata changes rerun selection; missing outputs are repaired
        # by doit's existing output check.
        if modules.get('version') != 1 or not isinstance(modules.get('modules'), list) or not isinstance(modules.get('examples'), list) or not isinstance(job.get('routes'), list):
            valid = False
    except (KeyError, TypeError, AttributeError):
        valid = False
    return run_task(root, 'include_selection', action, dependencies, [output], valid=valid)

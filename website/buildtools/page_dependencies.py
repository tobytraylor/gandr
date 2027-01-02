"""Declared website includes. GSX parsing and validation belong to the compiler."""
from pathlib import Path
import hashlib
import json
try:
    from .fingerprints import FileDigests
except ImportError:  # The legacy site entry point is also a direct script.
    from fingerprints import FileDigests


def route_providers(manifest):
    providers={}
    for entry in manifest['examples']:
        preview=entry.get('preview')
        if preview:
            sources=providers.setdefault(preview,[])
            if entry['source'] not in sources:sources.append(entry['source'])
    return providers


def catalog_source_inputs(root):
    manifest = json.loads((root/'build/site-capabilities/manifest.json').read_text())
    return manifest['sourceCaptures']


def _file_stamp(path):
    stat = path.stat()
    # A cold read can update atime without changing the file. Preserve the
    # content/replacement fences, including nanosecond mtime and ctime.
    return stat.st_dev, stat.st_ino, stat.st_size, stat.st_mtime_ns, stat.st_ctime_ns


def include_projection(root):
    """Return only metadata that can change the include graph.

    Module bodies and SHA-256 content fields are deliberately omitted. They are
    validated by the producer/export/compiler, while this projection controls
    whether the route-to-module selection task needs to run at all.
    """
    root = Path(root).resolve()
    modules_path = root/'build/site-examples/modules.json'
    manifest_path = root/'build/site-examples/manifest.json'
    before = {path:_file_stamp(path) for path in (modules_path,manifest_path)}
    def read_json(path):
        before=_file_stamp(path)
        value=json.loads(path.read_text())
        after=_file_stamp(path)
        if before != after:
            raise ValueError('Website graph metadata changed while reading: '+str(path))
        return value
    modules = read_json(modules_path)
    manifest = read_json(manifest_path)
    if any(_file_stamp(path)!=stamp for path,stamp in before.items()):
        raise ValueError('Website graph metadata changed during projection')
    if modules.get('version') != 1 or not isinstance(modules.get('modules'),list):
        raise ValueError('Invalid example module catalog')
    if manifest.get('version') != 1 or not isinstance(manifest.get('examples'),list):
        raise ValueError('Invalid example manifest')
    rows=[]
    for row in modules.get('modules',[]):
        if not isinstance(row,dict) or not isinstance(row.get('file'),str):
            raise ValueError('Invalid module graph metadata')
        symbols=row.get('symbols');requires=row.get('requires')
        if not isinstance(symbols,list) or not all(isinstance(name,str) for name in symbols) or not isinstance(requires,dict):
            raise ValueError('Invalid module graph metadata')
        if any(not isinstance(name,str) or not isinstance(values,list) or not all(isinstance(value,str) for value in values)
               for name,values in requires.items()):
            raise ValueError('Invalid module graph metadata')
        rows.append({'file':row['file'],'symbols':symbols,
                     'requires':{name:requires[name] for name in sorted(requires)}})
    examples=[]
    for row in manifest['examples']:
        if not isinstance(row,dict) or not all(isinstance(row.get(key),str) for key in ('path','component','source','preview')):
            raise ValueError('Invalid example provider metadata')
        examples.append({key:row[key] for key in ('path','component','source','preview')})
    return {'version':1,'modules':rows,'examples':examples}


def extra(route, providers):
    url = route['path']; files = []
    if url in {'/benchmarks', '/benchmarks/history'}:
        files.append('build/benchmark-site/'+('performance.gsx' if url == '/benchmarks' else 'results.gsx'))
    if url in {'/benchmarks', '/optimizations', '/roadmap/optimizations', '/roadmap'}:
        files.append('build/site-capabilities/roadmap.gsx')
    if url == '/features': files.append('build/site-capabilities/listing.gsx')
    covered={route.get('file'),*route.get('layouts',[])}
    files += [path for path in providers.get(url,[]) if path not in covered]
    if url == '/learn/concepts/async-dispatch':
        files += ['website/visualizations/async-player.gsx', 'website/visualizations/async-execution.gsx']
    if url == '/learn/concepts/reactivity':
        files += ['website/visualizations/reactivity-walkthrough.gsx']
    if url == '/demos/reactivity-signal':
        files += ['website/snippets/CounterSignalStep.gsx']
    if url == '/demos/reactivity-effect':
        files += ['website/snippets/CounterEffectStep.gsx']
    return files


# Handwritten pages/layouts declare their generated providers here. Catalog
# pages get their primary symbol from manifest.json; Markdown declares refs.
PAGE_SYMBOLS = {'/samples': ['ExampleTodo'], '/learn/examples/todo': ['ExampleTodo']}
SYMBOL_REQUIRES = {
    'AsyncIllustrationPlayer': ['ExampleAsyncAnimationSource'],
    'AsyncComparisonPlayer': ['ExampleAsyncComparisonSource'],
}
PAGE_FILES = {
    '/': ['build/doc-examples/snippets.gsx'],
    '/learn/concepts/reactivity': ['build/doc-examples/snippets.gsx'],
    '/learn/examples': ['build/site-examples/modules/navigation.gsx'],
    '/roadmap/async-direction': ['build/doc-examples/snippets.gsx'],
}
LAYOUT_FILES = {'website/layouts/documentation.gsx': ['build/site-examples/modules/navigation.gsx']}


def markdown_symbols(text):
    """Read only explicit example directives, never fenced example code."""
    fence = None
    for raw in text.split('\n'):
        line = raw.strip(' \t\r')
        width = 0
        if line.startswith(('`', '~')):
            while width < len(line) and line[width] == line[0]: width += 1
        if fence:
            if width >= fence[1] and line[0] == fence[0] and not line[width:].strip(' \t\r'): fence = None
            continue
        if width >= 3:
            fence = (line[0], width); continue
        if line.startswith('<!-- gandr:example ') and line.endswith(' -->'):
            meta = json.loads(line[19:-4])
            ref = meta.get('ref')
            yield ref if isinstance(ref, str) else 'DocBlock_'+meta['id'].replace('-', '_')
        elif line.startswith(':::example '):
            yield line[11:].strip(' \t\r')


def request_for(root, routes, *, cache=None, changed=None, providers=None):
    """Project only declarations into the selection task's dependency input."""
    if providers is None:providers=route_providers(json.loads((root/'build/site-examples/manifest.json').read_text()))
    previous = cache or {}
    dirty = None if changed is None else {str(Path(root/name).absolute()) for name in changed}
    references = {}; rows = []
    for route in routes:
        file = str(Path(root/route['file']).absolute())
        refs = []
        if file.endswith('.md'):
            if dirty is not None and file not in dirty and file in previous:
                refs = previous[file]
            else:
                path = Path(file); before = _file_stamp(path)
                refs = list(markdown_symbols(path.read_text()))
                if _file_stamp(path) != before: raise ValueError('Markdown changed while reading declarations: '+file)
            references[file] = refs
        rows.append({'path': route['path'], 'file': file, 'referencesDeclared': True,
                     'symbols': refs, 'layouts': [str(root/p) for p in route.get('layouts', [])],
                     'includes': [str(root/p) for p in extra(route,providers)]})
    if cache is not None:
        cache.clear(); cache.update(references)
    return {'shared': [str(root/'website/components.gsx')],
            'optional': [str(root/'build/doc-examples/snippets.gsx')], 'routes': rows}


def select(root, request):
    root = Path(root).resolve()
    digests = FileDigests(); paths = {}; inputs = {}

    def source(name):
        name = str(name)
        if name not in paths:
            path = (root/name).resolve()
            if not path.is_relative_to(root) or not path.is_file():
                raise ValueError('Invalid declared website dependency: '+name)
            paths[name] = path
            inputs[name] = digests.digest(path)
        return paths[name]

    def read(name):
        path = source(name)
        data = digests.read_bytes(path)
        if digests.digest(path) != inputs[str(name)]:
            raise ValueError('Website dependency changed during selection: '+str(name))
        return data

    catalog_name = 'build/site-examples/modules.json'
    catalog = json.loads(read(catalog_name))
    if catalog.get('version') != 1: raise ValueError('Unsupported example module catalog')
    modules = {}; symbols = {}; combined = hashlib.sha256()
    for module in catalog['modules']:
        name = module['file']
        path = root/name
        if (Path(name).is_absolute() or '..' in Path(name).parts or path.is_symlink()
                or not source(name).is_relative_to(root/'build/site-examples/modules')):
            raise ValueError('Invalid generated example module: '+name)
        if name in modules: raise ValueError('Duplicate example module: '+name)
        combined.update(read(name))
        if inputs[name] != module['sha256']: raise ValueError('Stale example module: '+name)
        modules[name] = module
        for symbol in module['symbols']:
            if symbol in symbols: raise ValueError('Duplicate example symbol: '+symbol)
            symbols[symbol] = name
            if not isinstance(module['requires'][symbol], list): raise ValueError('Invalid declared example requirements')
    if combined.hexdigest() != catalog['aggregateSha256'] or hashlib.sha256(read(catalog['aggregate'])).hexdigest() != catalog['aggregateSha256']:
        raise ValueError('Example module aggregate provenance mismatch')
    for module in modules.values():
        for requirements in module['requires'].values():
            for name in requirements:
                if name not in modules: raise ValueError('Unknown declared example module: '+name)
    examples = json.loads(read('build/site-examples/manifest.json'))
    primary = {entry['path']: entry['component'] for entry in examples['examples']}
    for name in request.get('shared', []): source(name)
    optional = request.get('optional', [])
    result = []
    for route in request['routes']:
        selected = set(); refs = list(route.get('symbols', [])) + PAGE_SYMBOLS.get(route['path'], [])
        if route['path'] in primary: refs.append(primary[route['path']])
        source(route['file'])
        selected.update(PAGE_FILES.get(route['path'], []))
        selected.update(route.get('dependencies', []))
        for name in route.get('layouts', []):
            relative = source(name).relative_to(root).as_posix()
            selected.update(LAYOUT_FILES.get(relative, []))
        for name in route.get('includes', []): source(name)
        if Path(route['file']).suffix == '.md' and not route.get('referencesDeclared'):
            refs += list(markdown_symbols(read(route['file']).decode()))
        for symbol in refs:
            if symbol in SYMBOL_REQUIRES:
                refs += SYMBOL_REQUIRES[symbol]
            elif symbol in symbols:
                name = symbols[symbol]
                selected.add(name)
                selected.update(modules[name]['requires'][symbol])
            else:
                # Documentation's generated provider owns noncatalog refs.
                # Missing/invalid symbols remain compiler diagnostics.
                selected.update(optional)
        selected = {source(name).relative_to(root).as_posix() for name in selected}
        ordered = [name for name in modules if name in selected]
        ordered += sorted(selected - modules.keys())
        result.append({'path': route['path'], 'includes': ordered})
    if Path(__file__).is_relative_to(root): source(Path(__file__))
    # Resolve original spellings afresh: a retargeted symlink cannot reuse a
    # previously resolved input. Publish only a coherent declaration snapshot.
    for name, path in paths.items():
        if (root/name).resolve() != path: raise ValueError('Website dependency path changed: '+name)
    digests.verify(((paths[name], sha) for name, sha in inputs.items()), fresh=True)
    return {'version': 1, 'routes': result,
            'inputs': [{'file': name, 'sha256': sha} for name, sha in sorted(inputs.items())]}

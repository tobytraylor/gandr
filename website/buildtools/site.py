#!/usr/bin/env python3
"""Build discovered GSX pages; route conventions and dispatch generation live in Goose."""
from pathlib import Path
import argparse
import hashlib
import json
import os
import subprocess
import sys
import time

sys.path.insert(0, str(Path(__file__).resolve().parent))
from session import BuildSession
from page_jobs import PageJobs
from fingerprints import FileDigests, WasmSDK, wasm_state

root = Path(__file__).resolve().parents[2]

parser = argparse.ArgumentParser(description=__doc__)
parser.add_argument('--project', default='website', help='Application root containing app.json')
parser.add_argument('--routes', help='Override the routes directory (repository relative)')
parser.add_argument('--shared', help='Override the shared component file (repository relative)')
parser.add_argument('--out', default='build/site_routes')
parser.add_argument('--public', default='build/public/pages')
parser.add_argument('--dev-fast', action='store_true', help='Development only: reuse previously prepared example/download inputs')
parser.add_argument('--prepare-only', action='store_true', help='Prepare contributor examples/content without compiling filesystem pages')
parser.add_argument('--sync-docs', action='store_true', help='Explicitly synchronize source-linked Markdown fences before building')
parser.add_argument('--bootstrap-examples', action='store_true', help='Local runtime preview for refreshing browser receipts; emits no per-example receipt verification claims')
parser.add_argument('--jobs', type=int, default=min(4, os.cpu_count() or 1),
                    help='Concurrent page compiler processes (1–16; default up to 4)')
parser.add_argument('--rebuild-prerequisites', action='store_true',
                    help='Execute shared example prerequisites afresh instead of reusing persistent results')
args = parser.parse_args()
shared_session = None if args.dev_fast else BuildSession(root, force=args.rebuild_prerequisites)
if not 1 <= args.jobs <= 16:
    parser.error('--jobs must be between 1 and 16')
if args.routes is None or args.shared is None:
    project = (root/args.project).resolve()
    config = json.loads((project/'app.json').read_text())
    if config.get('profile') != 'filesystem-site':
        parser.error('Site build requires the filesystem-site project profile')
    def project_input(field):
        value = config[field]
        path = (project/value).resolve()
        if Path(value).is_absolute() or not path.is_relative_to(project):
            parser.error('Project paths must remain inside the application root: '+field)
        return str(path.relative_to(root))
    args.routes = args.routes or project_input('routes')
    args.shared = args.shared or project_input('shared')
project_site = (root/args.routes).resolve() == (root/'website/routes').resolve()
if args.dev_fast and (not project_site or not args.bootstrap_examples):
    parser.error('--dev-fast requires the website and --bootstrap-examples')
if project_site and args.dev_fast:
    subprocess.run(['python3', str(root/'tests/api_links.py')], cwd=root, check=True)
if project_site and not args.dev_fast:
    # Keep documented API/command links checked whenever the public site is
    # built. The checker reads repository Markdown only and does not alter the
    # generated site or consumer build path.
    subprocess.run(['python3', str(root/'tests/api_links.py')], cwd=root, check=True)
    shared_session.proof('async-dependencies-proof')
    shared_session.proof('modules-proof')
    shared_session.proof('server-record-parameters-proof')
    subprocess.run(['python3',str(root/'website/buildtools/site_nav.py')],cwd=root,check=True)
    shared_session.shared('ui-extension')
    shared_session.shared('auth')
    shared_session.shared('auth-reads')
    shared_session.shared('database-reads')
    shared_session.shared('branch-dependencies')
    shared_session.proof('independent-branches-proof')
    shared_session.shared('nested-draft')
    shared_session.shared('nested-record-effect')
    shared_session.shared('nested-record-callback')
    shared_session.shared('imported-record-text')
    subprocess.run([str(root/'scripts/gandr'), 'build', str(root/'examples/routing/public-assets')], cwd=root, check=True)
    auth_publication=json.loads((root/'build/auth-app/build-manifest.json').read_text())
    shared_session.proof('i18n-proof')
    # Publish new live examples only after their actual authored source passes
    # the matching native/Wasm proof; display files are generated below.
    for proof in ('checkbox-proof', 'callback-reset-proof', 'nested-records-proof',
                  'keyed-checkbox-proof', 'indexed-draft-proof', 'record-callback-proof',
                  'enum-callback-proof', 'record-effect-proof', 'imported-record-proof',
                  'record-arguments-proof'):
        shared_session.proof(proof)
    shared_session.shared('async-choice')
    shared_session.shared('async-constants')
    shared_session.shared('async-focus')
    shared_session.shared('async-helpers')
    shared_session.shared('async-keyboard')
    shared_session.shared('async-submit')
    shared_session.shared('async-diagnostics')
    i18n_output = root/'build/packages/i18n'
    i18n_inputs = json.loads((i18n_output/'manifest.json').read_text())
    subprocess.run(['python3', str(root/'extensions/db/build.py'), '--generate-only'], cwd=root, check=True)
    db_publication=json.loads((root/'build/packages/db/dependencies.json').read_text())
    subprocess.run(['python3', str(root/'scripts/package-vscode.py')], cwd=root, check=True)
    subprocess.run(['python3', str(root/'tests/vscode_downloads.py')], cwd=root, check=True)
    # Cache the successful selected-source verification and its published assets.
    # Registry-listed Markdown is an input; unrelated articles are not.
    registry = json.loads((root/'docs/examples.json').read_text())
    doc_sources = (*registry['files'], *(row['file'] for row in registry['snippets']))
    doc_log = root/'build/website-verification/documentation-proof.log'
    from session import COMMON_INPUTS
    shared_session.run('documentation-proof',
                       ['python3', str(root/'scripts/test-doc-examples.py'),
                        '--site-output', 'build/doc-examples/snippets.gsx'],
                       ('build/doc-examples', 'build/documentation-examples.json', str(doc_log.relative_to(root))),
                       cwd=root, env={**os.environ, **db_publication['environment']}, persistent=True,
                       output_dirs=('build/doc-examples',), log_path=doc_log,
                       source_prefixes=(*COMMON_INPUTS, *doc_sources, 'docs/examples.json',
                                        'examples', 'extensions', 'build/packages/db', 'build/packages/i18n'))
    doc_publication = json.loads((root/'build/doc-examples/snippets.json').read_text())
    def verify_doc_publication():
        for group in ('sourcesSha256','outputsSha256'):
            for path,expected in db_publication[group].items():
                if hashlib.sha256((root/path).read_bytes()).hexdigest()!=expected:
                    raise ValueError('Database source/artifact changed during publication: '+path)
        for path,expected in db_publication['externalInputs'].items():
            if hashlib.sha256(Path(path).read_bytes()).hexdigest()!=expected:
                raise ValueError('SQLite development dependency changed during publication: '+path)
        for group in ('sourcesSha256','outputsSha256'):
            for path,expected in auth_publication[group].items():
                if hashlib.sha256((root/path).read_bytes()).hexdigest()!=expected:
                    raise ValueError('Auth application source/artifact changed during publication: '+path)
        for path, expected in i18n_inputs['inputs'].items():
            if hashlib.sha256((root/path).read_bytes()).hexdigest() != expected:
                raise ValueError('i18n catalog/compiler input changed during site build: '+path)
        if hashlib.sha256((i18n_output/'messages.goose').read_bytes()).hexdigest() != i18n_inputs['generatedSha256']:
            raise ValueError('Generated i18n module changed during website publication')
        display = root/'build/doc-examples/snippets.gsx'
        if hashlib.sha256(display.read_bytes()).hexdigest() != doc_publication['displaySha256']:
            raise ValueError('Verified documentation display changed during the site build')
        if hashlib.sha256(Path(doc_publication['registry']).read_bytes()).hexdigest() != doc_publication['registrySha256']:
            raise ValueError('Documentation registry changed during the site build')
        for info in doc_publication.get('previews',{}).values():
            if hashlib.sha256(Path(info['file']).read_bytes()).hexdigest()!=info['sha256']:
                raise ValueError('Verified inline preview changed during publication: '+info['file'])
            for asset in info['assets'].values():
                data = (root/asset['file']).read_bytes()
                if len(data)!=asset['bytes'] or hashlib.sha256(data).hexdigest()!=asset['sha256']:
                    raise ValueError('Verified inline preview artifact changed: '+asset['file'])
        for info in doc_publication['sources'].values():
            if hashlib.sha256((root/info['file']).read_bytes()).hexdigest() != info['sha256']:
                raise ValueError('Documentation source changed during the site build: '+info['file'])
    verify_doc_publication()
    app_manifest = root/'build/apps/todo/build-manifest.json'
    def application_current():
        try:
            receipt = json.loads(app_manifest.read_text())
            return all((root/path).is_file() and hashlib.sha256((root/path).read_bytes()).hexdigest()==expected
                       for group in ('sourcesSha256','outputsSha256') for path,expected in receipt[group].items())
        except (OSError,ValueError,KeyError):
            return False
    if not application_current():
        subprocess.run(['python3', str(root/'examples/apps/todo/build.py')], cwd=root, check=True)
    application_publication = json.loads(app_manifest.read_text())
    def verify_application_publication():
        for group in ('sourcesSha256','outputsSha256'):
            for path, expected in application_publication[group].items():
                if not (root/path).is_file() or hashlib.sha256((root/path).read_bytes()).hexdigest() != expected:
                    raise ValueError('Todo application input/artifact changed; rebuild the application first: '+path)
    verify_application_publication()
    subprocess.run(['python3', str(root/'website/buildtools/benchmark_site.py')], cwd=root, check=True)
    subprocess.run(['python3', str(root/'website/buildtools/benchmark_history.py')], cwd=root, check=True)
    history_publication=json.loads((root/'build/benchmark-site/history-compiled/manifest.json').read_text())
    def verify_history_publication():
        expected=[('build/benchmark-site/history-compiled/registry.goose',history_publication['registrySha256']),('website/routes/benchmarks/history.gsx',history_publication['templateSha256'])]
        for page in history_publication['pages']:
            expected.extend([(page['source'],page['sourceSha256']),('build/benchmark-site/history-compiled/'+page['module']+'.goose',page['compiledSha256'])])
        for path,sha in expected:
            if hashlib.sha256((root/path).read_bytes()).hexdigest()!=sha:
                raise ValueError('Benchmark history source/artifact changed during publication: '+path)
    verify_history_publication()
    subprocess.run(['python3', str(root/'website/buildtools/package_samples.py')], cwd=root, check=True)
    subprocess.run(['python3', str(root/'scripts/build-typed-content.py')], cwd=root, check=True)
    shared_session.shared('async-string-args')
    shared_session.shared('streaming-http')
    shared_session.shared('stream-loading-http')
    subprocess.run(['python3', str(root/'scripts/build-stream-reveal.py')], cwd=root, check=True)
    shared_session.shared('nested-children')
    subprocess.run(['python3', str(root/'scripts/build-compilation-examples.py')], cwd=root, check=True)
    subprocess.run(['python3', str(root/'scripts/check-compilation-examples.py')], cwd=root, check=True)
    subprocess.run(['bash', str(root/'scripts/gsexamples'), *(['--bootstrap'] if args.bootstrap_examples else [])], cwd=root, check=True)
    for directory in ('docs/learn','docs/reference','docs/extensions','docs/contributing'):
        subprocess.run([str(root/'scripts/gsdoc'),'sync',directory,
                        'build/doc-examples/snippets.gsx','build/site-examples/examples.gsx',
                        'website/visualizations/async-player.gsx',
                        *([] if args.sync_docs else ['--check'])],cwd=root,check=True)

    subprocess.run(['bash', str(root/'scripts/gscapabilities')], cwd=root, check=True)
    capability_dir = root/'build/site-capabilities'
    capability_publication = json.loads((capability_dir/'manifest.json').read_text())
    def verify_capability_publication():
        receipt = capability_publication
        if hashlib.sha256((root/receipt['source']).read_bytes()).hexdigest() != receipt['sourceSha256']:
            raise ValueError('Capability backlog changed during the website build')
        if hashlib.sha256((root/'website/features/catalog.goose').read_bytes()).hexdigest()!=receipt['listingSourceSha256']:
            raise ValueError('Curated feature source changed during publication')
        if hashlib.sha256((root/'website/roadmap/roadmap_catalog.goose').read_bytes()).hexdigest()!=receipt['roadmapSourceSha256']:
            raise ValueError('Curated roadmap source changed during publication')
        for name, expected in [('listing.gsx',receipt['listingSha256']),('features.gsx',receipt['featuresSha256']),
                               ('burndown.gsx',receipt['burndownSha256']),('roadmap.gsx',receipt['roadmapSha256']),
                               (receipt['assetsModule'],receipt['assetsModuleSha256'])]:
            if hashlib.sha256((capability_dir/name).read_bytes()).hexdigest() != expected:
                raise ValueError('Generated capability output changed during the website build: '+name)
        for item in receipt['assets'].values():
            asset = (capability_dir/item['path']).resolve()
            if not asset.is_relative_to(capability_dir.resolve()):
                raise ValueError('Generated feature asset is outside its output directory')
            if hashlib.sha256(asset.read_bytes()).hexdigest() != item['sha256']:
                raise ValueError('Generated feature detail changed during the website build: '+item['path'])
        for page in receipt.get('roadmapPages', []):
            source = (root / page['source']).resolve()
            if not source.is_relative_to((root / 'docs/roadmap').resolve()):
                raise ValueError('Roadmap article source escapes its authoring directory')
            output = capability_dir / 'roadmap-pages' / (page['id'] + '.md')
            if hashlib.sha256(source.read_bytes()).hexdigest() != page['sourceSha256'] or hashlib.sha256(output.read_bytes()).hexdigest() != page['outputSha256']:
                raise ValueError('Roadmap article changed during publication: ' + page['id'])
        for asset in receipt.get('roadmapAssets', []):
            source = (root / asset['source']).resolve()
            if not source.is_relative_to((root / 'docs/design').resolve()) or hashlib.sha256(source.read_bytes()).hexdigest() != asset['sha256']:
                raise ValueError('Captured roadmap design reference changed during publication')
    verify_capability_publication()
if args.prepare_only:
    if not project_site or args.dev_fast:
        parser.error('--prepare-only requires normal website prerequisite preparation')
    print('Website prerequisites prepared; filesystem pages are compiled by gandr build.')
    raise SystemExit(0)
if project_site:
    # Website-only preparation ends here. Route compilation is the same native
    # builder used by consumer projects, including its dependency/cache checks.
    sys.path.insert(0, str(root/'website'))
    from buildtools.source_project import DEFAULT, export, publish_host
    publication = export()
    environment = dict(os.environ)
    dependencies = root/'build/packages/db/dependencies.json'
    if dependencies.is_file():
        environment.update(json.loads(dependencies.read_text())['environment'])
    subprocess.run([str(root/'scripts/gandr'), 'build', str(DEFAULT)], cwd=root, env=environment, check=True)
    publish_host(publication,verification='bootstrap-preview' if args.bootstrap_examples else 'strict-prerequisites')
    print('Website compiled through normal gandr build:', publication['routes'], 'routes')
    raise SystemExit(0)
tool = root / '.tools/goose-to-wasm-v2026.6-10-linux-x64'
out = root / args.out
public = root / args.public
shared = root / args.shared
out.mkdir(parents=True, exist_ok=True)
public.mkdir(parents=True, exist_ok=True)

fingerprints = FileDigests()

def digest(path):
    return fingerprints.digest(path)

def write_changed(path, data):
    if not path.exists() or path.read_bytes() != data:
        path.write_bytes(data)

def module_dependencies(manifest):
    """Use the compiler's parsed source graph, never rediscover imports here."""
    dependencies = manifest.get('dependencies', [])
    if not isinstance(dependencies, list):
        raise ValueError('Invalid compiler module dependencies')
    hashes = {}
    for dependency in dependencies:
        if not isinstance(dependency, dict):
            raise ValueError('Invalid compiler module dependency')
        path, sha = dependency.get('path'), dependency.get('sha256')
        if not isinstance(path, str) or not path or not isinstance(sha, str) or len(sha) != 64:
            raise ValueError('Invalid compiler module dependency identity')
        if path in hashes:
            raise ValueError('Duplicate compiler module dependency: ' + path)
        hashes[path] = sha
    return hashes

def dependency_state(dependencies):
    return {path: digest(root/path) if (root/path).is_file() else None for path in dependencies}

documentation_mounts=[]
if project_site:
    documentation_mounts=['--mount','docs/learn','/learn','website/layouts/documentation.gsx',
                          '--mount','docs/reference','/reference','website/layouts/documentation.gsx',
                          '--mount','docs/contributing','/learn/contributing','website/layouts/documentation.gsx',
                          '--mount','build/site-capabilities/roadmap-pages','/roadmap','website/layouts/roadmap.gsx']
    for name in ('auth','database','i18n','ui','search','prompts'):
        documentation_mounts.extend(['--mount','docs/extensions/'+name,'/extensions/'+name,'website/layouts/extension.gsx'])

def scan(emit=False):
    subprocess.run([str(root/'scripts/gsroutes'), args.routes, args.out, args.public,
                    *(['--manifest-only' if args.dev_fast else '--emit'] if emit else []), *documentation_mounts], cwd=root, check=True,
                   env={**os.environ, 'GANDR_SOURCE_ROOT': str(root if project_site else (root/args.routes).resolve().parent)})

# Ensure compiler changes participate in the per-page cache key.
subprocess.run([str(root/'scripts/gsxc'), '--help'], cwd=root, check=True, stdout=subprocess.DEVNULL)
scan()
plan = json.loads((out/'plan.json').read_text())
content_routes = out/'content-links.json'
link_aliases=json.loads((root/'build/site-examples/manifest.json').read_text()).get('links',[]) if project_site else []
write_changed(content_routes,(json.dumps({'routes':[{'file':r['file'],'path':r['path']} for r in plan['routes']],'aliases':link_aliases},sort_keys=True)+'\n').encode())
write_changed(out/'routing.goose', (root/'packages/routing/routing.goose').read_bytes())
# The pinned Wasm compiler and web standard library are compilation inputs too.
_, sdk_state = wasm_state(tool)
provided_key = os.environ.get('GANDR_WEBSITE_WASM_KEY', '')
provided_state = os.environ.get('GANDR_WEBSITE_WASM_STATE', '')
if args.dev_fast and provided_key and provided_state:
    if provided_state != sdk_state or len(provided_key) != 64 or any(c not in '0123456789abcdef' for c in provided_key):
        raise ValueError('Wasm SDK changed after watch planning')
    wasm_key = provided_key
else:
    wasm_key, sdk_state = WasmSDK().fingerprint(tool)
# The emitter reads these canonical sources at runtime. Include their bytes,
# even when an upstream comment-only edit leaves the compiler binary identical.
compiler_sources = hashlib.sha256(fingerprints.read_bytes(root/'build/gsxc'))
for dependency in [root/'packages/runtime/tasks/owned_text.goose',
                   root/'packages/runtime/tasks/third_party/goose_text/text.goose']:
    compiler_sources.update(fingerprints.read_bytes(dependency))
compiler_key = compiler_sources.hexdigest()
report = {'built': [], 'reused': [], 'developmentPreparedInputs': args.dev_fast}
input_snapshot = {p:digest(root/p) for r in plan['routes'] for p in [r['file'],*r.get('layouts',[]),*r.get('stylesheets',[])]}
input_snapshot[str(shared)] = digest(shared)
input_snapshot[str(Path(__file__).with_name('fingerprints.py'))] = digest(Path(__file__).with_name('fingerprints.py'))
def verify_route_inputs(*, fresh=False):
    fingerprints.verify(((root/p, expected) for p, expected in input_snapshot.items()), fresh=fresh)
    if wasm_state(tool)[1] != sdk_state:
        raise ValueError('Wasm SDK changed during site build')
    if fresh and WasmSDK().fingerprint(tool, fresh=True)[0] != wasm_key:
        raise ValueError('Wasm SDK content changed before publication')

def extra_includes_for(route):
    extra_includes = ([root/'build/benchmark-site'/('performance.gsx' if route['path']=='/benchmarks' else 'results.gsx')]
                      if project_site and route['path'] in ('/benchmarks/history','/benchmarks') else [])
    if project_site:
        extra_includes.append(root/'build/doc-examples/snippets.gsx')
    if project_site and (route['path']=='/features' or route['path']=='/roadmap' or route['path'].startswith('/roadmap/')):
        if route['path']=='/features':
            extra_includes.append(root/'build/site-capabilities/listing.gsx')
        if route['path']=='/roadmap':
            extra_includes.append(root/'build/site-capabilities/roadmap.gsx')
    if project_site and route['path']=='/learn/concepts/async-dispatch':
        extra_includes.append(root/'website/visualizations/async-player.gsx')
    if project_site and route['path']=='/demos/modules':
        extra_includes.append(root/'examples/modules/app.gsx')
    if project_site and route['path']=='/demos/callback-reset':
        extra_includes.append(root/'examples/callbacks/ResetButton.gsx')
    if project_site and route['path']=='/demos/reactive-counter':
        extra_includes.append(root/'examples/components/ReactiveCounter.gsx')
    if project_site and route['path']=='/demos/record-callback':
        extra_includes.append(root/'examples/components/RecordCallback.gsx')
    if project_site and route['path']=='/demos/record-effect':
        extra_includes.append(root/'examples/reactivity/RecordEffect.gsx')
    if project_site and route['path']=='/demos/imported-record':
        extra_includes.append(root/'examples/modules/record-result/App.gsx')
    if project_site and route['path']=='/demos/record-arguments':
        extra_includes.append(root/'examples/modules/record-args/App.gsx')
    if project_site and route['path']=='/demos/nested-records':
        extra_includes.append(root/'examples/records/NestedProfile.gsx')
    if project_site and route['path']=='/demos/keyed-checkbox':
        extra_includes.append(root/'examples/reactivity/examples/KeyedCheckbox.gsx')
    if project_site and route['path']=='/demos/indexed-draft':
        extra_includes.append(root/'examples/stores/IndexedDraft.gsx')
    return extra_includes

# The website generator emits one module per example. Resolve their transitive
# component references once using Goose's shared parser, outside the compiler.
selected_includes = {}
if project_site:
    from include_planner import ensure as ensure_include_planner
    planner = ensure_include_planner(root)
    request = out/'example-includes-request.json'
    write_changed(request, (json.dumps({'shared':[str(shared.resolve()), str((root/'build/doc-examples/snippets.gsx').resolve())],
        'routes':[{'path':r['path'], 'file':str((root/r['file']).resolve()),
                   'layouts':[str((root/p).resolve()) for p in r.get('layouts',[])],
                   'includes':[str(p) for p in extra_includes_for(r)]}
                  for r in plan['routes']]}, sort_keys=True)+'\n').encode())
    selection = out/'example-includes.json'
    if args.dev_fast:
        # Website-only scheduling cache; dependency discovery remains in the
        # native Goose planner and normal production builds still plan afresh.
        include_cache = root/'website/buildtools/include_cache.py'
        cache_helper_snapshot = digest(include_cache)
        subprocess.run([sys.executable, str(include_cache), '--root', str(root),
                        '--planner', str(planner), '--catalog', str(root/'build/site-examples/modules.json'),
                        '--request', str(request), '--output', str(selection),
                        '--cache', str(out/'example-includes-cache.json')], cwd=root, check=True)
        if digest(include_cache) != cache_helper_snapshot:
            raise ValueError('Include cache helper changed during planning')
        input_snapshot[str(include_cache)] = cache_helper_snapshot
    else:
        subprocess.run([str(planner), 'build/site-examples/modules.json', str(request), str(selection)],
                       cwd=root, check=True)
    include_plan = json.loads(selection.read_text())
    if include_plan['version'] != 1 or [r['path'] for r in include_plan['routes']] != [r['path'] for r in plan['routes']]:
        raise ValueError('Invalid example include plan')
    for route in include_plan['routes']:
        paths = route['includes']
        if len(paths) != len(set(paths)):
            raise ValueError('Duplicate example include')
        for path in paths:
            candidate = root/path
            if (Path(path).is_absolute() or '..' in Path(path).parts or candidate.is_symlink()
                    or not candidate.resolve().is_relative_to((root/'build/site-examples/modules').resolve())):
                raise ValueError('Invalid generated example module: '+path)
        selected_includes[route['path']] = [root/path for path in paths]
    for item in include_plan['inputs']:
        path, expected = item['file'], item['sha256']
        if path in input_snapshot and input_snapshot[path] != expected:
            raise ValueError('Include input changed during planning: '+path)
        input_snapshot[path] = expected
    input_snapshot[str(planner)] = digest(planner)
    verify_route_inputs()

# Bootstrap is serialized above. Page jobs execute that exact native compiler,
# avoiding per-page bootstrap locking, fingerprinting and C toolchain probing.
compiler = root/'build/gsxc'
compiler_snapshot = digest(compiler)
compiler_runtime_snapshot = {str(p):digest(p) for p in
    (root/'packages/runtime/tasks/owned_text.goose',
     root/'packages/runtime/tasks/third_party/goose_text/text.goose')}
input_snapshot.update(compiler_runtime_snapshot)
input_snapshot[str(compiler)] = compiler_snapshot
jobs = PageJobs(args.jobs, root, {**os.environ, 'GANDR_PROJECT_ROOT':str(root), 'GANDR_REPO_ROOT':str(root)})
started = time.monotonic()

def compile_page(route):
    extra_includes = extra_includes_for(route) + selected_includes.get(route['path'], [])
    module = route['module']
    directory = out/module
    directory.mkdir(exist_ok=True)
    def page_key(dependencies):
        return hashlib.sha256(json.dumps({
        'version': 4, 'contentLinks':digest(content_routes) if route['file'].endswith('.md') else None, 'compiler': compiler_key, 'wasm': wasm_key,
        'shared': digest(shared), 'source': digest(root/route['file']),
        'dataIncludes': {str(p):digest(p) for p in extra_includes},
        'moduleInputs': dependency_state(dependencies),
        'source_path': route['file'], 'layouts': {p:digest(root/p) for p in route.get('layouts',[])},
        'root': 'Page', 'namespace': module, 'flags': ['-O2', '--wasm-max-pages', '256'],
        }, sort_keys=True).encode()).hexdigest()
    try:
        prior_dependencies = module_dependencies(json.loads((directory/'manifest.json').read_text()))
    except (OSError, ValueError, TypeError):
        prior_dependencies = {}
    key = page_key(prior_dependencies)
    cache_file = directory/'build-cache.json'
    try:
        cache = json.loads(cache_file.read_text())
        valid = cache['key'] == key and all(digest(root/p) == value
                                          for p, value in cache['outputs'].items())
    except (OSError, ValueError, KeyError):
        valid = False
    if valid:
        return 'reused', route['path'], prior_dependencies
    log_path = directory/'build.log'
    with log_path.open('wb') as log:
        jobs.run([str(compiler), route['file'], '--include', args.shared,
                    *[part for p in extra_includes for part in ('--include', str(p))],
                    *[part for p in route.get('layouts',[]) for part in ('--layout',p)],
                    *(['--content-routes',str(content_routes)] if route['file'].endswith('.md') else []),
                    '--root', 'Page', '--namespace', module, '--out', str(directory)], log)
    compiled = json.loads((directory/'manifest.json').read_text())
    dependencies = module_dependencies(compiled)
    if dependency_state(dependencies) != dependencies:
        raise ValueError('Module source changed during page compilation: '+route['path'])
    outputs = [directory/(module+'.goose'), directory/'client.goose', directory/'manifest.json']
    # Preserve output-relative package imports by keeping the model in its
    # original compiler directory, reached through a forwarding Goose module.
    model = out/(module+'.goose')
    write_changed(model, ('// Generated route model import. Do not edit.\n'
                          f'import .{module}.{module};\n').encode())
    outputs.append(model)
    if compiled['events'] or compiled['effects']:
        asset = public/(module+'.wasm')
        with log_path.open('ab') as log:
            jobs.run([str(tool/'bin/goosew'), str(directory/'client.goose'), '--stdlib', str(tool/'stdlib-web'),
                        '-O2', '--wasm-max-pages', '256', '-o', str(asset)], log)
        outputs.append(asset)
    cache = {'key': page_key(dependencies), 'outputs': {str(p): digest(p) for p in outputs}}
    write_changed(cache_file, (json.dumps(cache, indent=2)+'\n').encode())
    return 'built', route['path'], dependencies

try:
    page_results = jobs.map(compile_page, plan['routes'])
except BaseException:
    print('Page build failed; per-page logs are in '+str(out)+'/<module>/build.log', file=sys.stderr)
    raise
# Only the coordinator changes publication inputs and the discovery-ordered
# report. A failed batch never emits a new routes manifest or success report.
for status, path, dependencies in page_results:
    for dependency, expected in dependencies.items():
        if dependency in input_snapshot and input_snapshot[dependency] != expected:
            raise ValueError('Module source changed during the site build: '+dependency)
        input_snapshot[dependency] = expected
    report[status].append(path)
    print(('Built page: ' if status == 'built' else 'Reused page: ')+path)
report['jobs'] = args.jobs
report['pageSeconds'] = time.monotonic() - started
verify_route_inputs()
scan(emit=True)
verify_route_inputs(fresh=True)
published_plan=json.loads((out/'manifest.json').read_text())
def discovery_inputs(routes):
    return [(r['path'],r['file'],r.get('layouts',[]),r.get('stylesheets',[])) for r in routes]
if discovery_inputs(plan['routes']) != discovery_inputs(published_plan['routes']):
    raise ValueError('Route/layout/stylesheet discovery changed during the site build')
report['fingerprints'] = fingerprints.report()
write_changed(out/'build-report.json', (json.dumps(report, indent=2)+'\n').encode())

if project_site and not args.dev_fast:
    verify_doc_publication()
    verify_capability_publication()
    verify_application_publication()

if project_site and not args.dev_fast:
    verify_history_publication()

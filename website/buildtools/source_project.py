"""Assemble normal Gandr source inputs. Never compile pages or run renderers."""
from pathlib import Path
import hashlib,json,os,re,shutil,subprocess
from .sitemap import generate as generate_sitemap
from .include_planner import ensure as ensure_include_planner
ROOT=Path(__file__).resolve().parents[2]
DEFAULT=ROOT/'build/website-source'
AUTHORED=('website','docs','packages','extensions','examples','templates','config','third_party')
SKIP={'.git','.tools','node_modules','__pycache__','.pixi','.wrangler','build'}
SOURCE_SUFFIXES={'.goose','.build','.c','.h'}
IMPORT=re.compile(r'^\s*import\s+[^;\n]+?\s+from\s+"([^"]+)"\s*;',re.M)
def digest(data):return hashlib.sha256(data).hexdigest()
def write_changed(path,data,on_change=None):
    path.parent.mkdir(parents=True,exist_ok=True)
    if path.is_symlink():raise ValueError('Refusing generated source symlink: '+str(path))
    if path.is_file() and path.read_bytes()==data:return False
    if on_change:on_change()
    temporary=path.with_name(path.name+'.producer-tmp');temporary.write_bytes(data);temporary.replace(path);return True

def inputs():
    selected={}
    for directory in AUTHORED:
        for base,dirs,files in os.walk(ROOT/directory,followlinks=False):
            dirs[:]=sorted(d for d in dirs if not (directory=='examples' and Path(base)==ROOT/'examples' and re.match(r'[0-9]{2}-',d)) and d not in SKIP and not (directory=='website' and Path(base)==ROOT/'website' and d=='buildtools') and not (Path(base)/d).is_symlink())
            for name in sorted(files):
                path=Path(base)/name
                if path.is_symlink() or path.suffix=='.py' or name.endswith(('.pyc','.swp','~',':Zone.Identifier')):continue
                # Keep the starter PNG; experimental logo vectors are not inputs.
                if path.parent==ROOT/'website/public' and path.name.startswith('logo') and path.suffix=='.svg':continue
                selected[path.relative_to(ROOT).as_posix()]=path
    for name in ('README.md','LICENSE','NOTICE'):
        selected[name]=ROOT/name
    # Prepared native demo libraries remain ordinary Goose inputs here. Their
    # initial preparation/verification is contributor tooling, not this producer.
    generated={'build/public','build/site-examples','build/doc-examples','build/site-capabilities','build/learn-projects','build/isolated-previews','build/config','build/packages'}
    checked=set()
    queue=list((ROOT/'website/host').glob('*.goose'))+[ROOT/'website/server.goose']
    while queue:
        path=queue.pop()
        if path in checked:continue
        checked.add(path)
        for imported in IMPORT.findall(path.read_text(errors='replace')):
            package=(path.parent/imported).resolve()
            if package in {ROOT/'build',ROOT/'build/site_routes'}:continue
            if package.is_relative_to(ROOT) and not package.is_relative_to(ROOT/'build') and package.is_dir():queue.extend(p for p in package.glob('*.goose') if p not in checked)
            if package.is_relative_to(ROOT/'build') and package.is_dir():
                relative=package.relative_to(ROOT).as_posix()
                if relative not in generated:generated.add(relative)
                queue.extend(p for p in package.glob('*.goose') if p not in checked)
    for directory in sorted(generated):
        base=ROOT/directory
        explicit_assets=set()
        if directory=='build/isolated-previews':
            manifest=json.loads((base/'manifest.json').read_text());explicit_assets={ROOT/a['file'] for preview in manifest['previews'] for a in preview['assets'].values()}
        if directory=='build/learn-projects':
            manifest=json.loads((base/'assets.json').read_text());explicit_assets={ROOT/a['file'] for a in manifest['assets']}
        if directory=='build/sdk-downloads':
            manifest=json.loads((base/'manifest.json').read_text());explicit_assets={ROOT/a['file'] for a in manifest['assets'].values()}

        if not base.is_dir():raise ValueError('Prepared input is missing: '+directory+'; prepare website prerequisites first')
        for path in sorted(base.rglob('*')):
            if not path.is_file() or path.is_symlink():continue
            if directory=='build/isolated-previews' and path not in explicit_assets and path!=base/'manifest.json':continue
            if directory=='build/learn-projects' and path not in explicit_assets and path.name!='assets.json':continue
            if directory=='build/sdk-downloads' and path not in explicit_assets and path.name not in {'sdk_downloads.goose','manifest.json'}:continue
            if path not in explicit_assets and path.suffix not in {'.goose','.gsx','.md','.build','.wasm','.bin','.state','.json','.html','.txt','.xml','.js','.css','.zip','.vsix','.gz','.svg','.png','.jpg','.webp','.sh'}:continue
            relative=path.relative_to(base)
            if any(p in SKIP or p.startswith('.') for p in relative.parts):continue
            if path.suffix in {'.log','.o','.a','.so','.png'} and directory!='build/public':continue
            # Generated compiler C/object snapshots and native executables are
            # outputs, not inputs. Required authored C lives in named packages.
            if path.suffix in {'.c','.cpp','.h'} and directory!='build/packages':continue
            with path.open('rb') as f:magic=f.read(4)
            if magic==b'\x7fELF' or magic[:2]==b'MZ':continue
            selected[path.relative_to(ROOT).as_posix()]=path
    # Some generated download/server modules reference fixed runtime files
    # outside their own package directory (for example the VSIX archive).
    runtime_paths=re.compile(r'\b(?:read_file|load)\(\s*"([^"\n]+)"')
    for source in list(selected.values()):
        if source.suffix!='.goose':continue
        for relative in runtime_paths.findall(source.read_text(errors='replace')):
            path=ROOT/relative
            if not relative.startswith(('build/','results/')) or not path.resolve().is_relative_to(ROOT) or not path.is_file() or path.is_symlink():continue
            with path.open('rb') as stream:magic=stream.read(4)
            if magic!=b'\x7fELF':selected[relative]=path
    return selected

def export(output=DEFAULT):
    output=Path(output).resolve()
    if not output.is_relative_to(ROOT/'build') or output==ROOT/'build':raise ValueError('Website source output must be a private directory under build/')
    ensure_include_planner(ROOT)
    catalog=ROOT/'build/site-examples/manifest.json'
    if not catalog.is_file():raise ValueError('Prepare website examples before source export')
    # Discovery and include selection only: both use existing Goose parsers;
    # neither generates executable application code.
    plan_dir=ROOT/'build/website-source-plan';plan_dir.mkdir(exist_ok=True)
    mounts=[{'directory':'docs/learn','prefix':'/learn','layout':'website/layouts/documentation.gsx'},
            {'directory':'docs/reference','prefix':'/reference','layout':'website/layouts/documentation.gsx'},
            {'directory':'docs/contributing','prefix':'/learn/contributing','layout':'website/layouts/documentation.gsx'}]
    mounts.append({'directory':'build/site-capabilities/roadmap-pages','prefix':'/roadmap','layout':'website/layouts/roadmap.gsx'})
    for name in ('auth','database','i18n','ui','search','prompts'):
        mounts.append({'directory':'docs/extensions/'+name,'prefix':'/extensions/'+name,'layout':'website/layouts/extension.gsx'})
    # Documentation previews use their verified HTML/state/Wasm via the
    # existing preview host; do not compile the same examples as routes again.
    command=[str(ROOT/'build/gsroutes'),'website/routes',str(plan_dir),'build/public/pages']
    for m in mounts:command+=['--mount',m['directory'],m['prefix'],m['layout']]
    subprocess.run(command,cwd=ROOT,env=os.environ|{'GANDR_SOURCE_ROOT':str(ROOT)},check=True,stdout=subprocess.DEVNULL)
    routes=json.loads((plan_dir/'plan.json').read_text())['routes']
    generate_sitemap(plan_dir/'plan.json', ROOT/'build/public')
    def extra(route):
        url=route['path'];files=['build/doc-examples/snippets.gsx']
        if url in {'/benchmarks','/benchmarks/history'}:files.append('build/benchmark-site/'+('performance.gsx' if url=='/benchmarks' else 'results.gsx'))
        if url in {'/benchmarks','/optimizations','/roadmap/optimizations'}:files.append('build/site-capabilities/roadmap.gsx')
        if url=='/features':files+=['build/site-capabilities/listing.gsx']
        if url=='/roadmap':files+=['build/site-capabilities/roadmap.gsx']
        direct={'/demos/callback-flush':'examples/components/CallbackFlush.gsx','/demos/callback-argument-snapshots':'examples/components/CallbackArgumentSnapshot.gsx','/demos/keyed-callback-flush':'examples/reactivity/KeyedCallbackFlush.gsx','/demos/logical-refs':'examples/reactivity/LogicalRef.gsx','/demos/ref-focus-reentry':'examples/reactivity/RefFocusReentry.gsx','/demos/ref-focus-writes':'examples/reactivity/RefFocusWrites.gsx','/demos/flush-values':'examples/reactivity/FlushValue.gsx','/learn/concepts/async-dispatch':'website/visualizations/async-player.gsx','/demos/modules':'examples/modules/app.gsx','/demos/callback-reset':'examples/callbacks/ResetButton.gsx','/demos/record-callback':'examples/components/RecordCallback.gsx','/demos/record-effect':'examples/reactivity/RecordEffect.gsx','/demos/imported-record':'examples/modules/record-result/App.gsx','/demos/record-arguments':'examples/modules/record-args/App.gsx','/demos/nested-records':'examples/records/NestedProfile.gsx','/demos/keyed-checkbox':'examples/reactivity/examples/KeyedCheckbox.gsx','/demos/indexed-draft':'examples/stores/IndexedDraft.gsx'}
        direct.update({'/demos/reactive-counter': 'examples/components/ReactiveCounter.gsx',
                       '/demos/ancestor-context': 'examples/reactivity/AncestorContext.gsx',
                       '/demos/named-children': 'examples/reactivity/NamedChildren.gsx',
                       '/demos/nested-collection-draft': 'examples/records/NestedCollectionDraft.gsx'})
        direct.update({'/demos/keyed-callbacks': 'examples/reactivity/KeyedCallbacks.gsx',
                       '/demos/keyed-context-callbacks': 'examples/reactivity/KeyedContextCallbacks.gsx',
                       '/demos/record-leaf-updates': 'examples/reactivity/LeafTracking.gsx',
                       '/demos/nested-record-leaf-updates': 'examples/reactivity/NestedLeafTracking.gsx',
                       '/demos/returning-callbacks': 'examples/components/ReturningCallback.gsx',
                       '/demos/returning-context-callback': 'examples/components/ReturningContextCallback.gsx',
                       '/demos/returning-callback-scalars': 'examples/components/ReturningCallbackScalars.gsx',
                       '/demos/returning-record-projections': 'examples/components/ReturningRecordProjection.gsx',
                       '/demos/returning-enum-projections': 'examples/components/ReturningEnumProjection.gsx',
                       '/demos/returning-enum-results': 'examples/components/ReturningEnumResult.gsx',
                       '/demos/context-callback': 'examples/reactivity/ContextCallback.gsx',
                       '/demos/collection-structure': 'examples/reactivity/CollectionStructure.gsx',
                       '/demos/collection-insert': 'examples/reactivity/CollectionInsertDraft.gsx',
                       '/demos/collection-clear': 'examples/reactivity/CollectionClearDraft.gsx',
                       '/demos/enum-context': 'examples/server_enums/EnumContext.gsx',
                       '/demos/record-enum': 'examples/server_enums/RecordProfile.gsx',
                       '/demos/enum-effects': 'examples/server_enums/EnumEffect.gsx'})
        if url in direct:files.append(direct[url])
        return files
    request={'shared':[str(ROOT/'website/components.gsx'),str(ROOT/'build/doc-examples/snippets.gsx')],
             'routes':[{'path':r['path'],'file':str(ROOT/r['file']),'layouts':[str(ROOT/p) for p in r.get('layouts',[])],'includes':[str(ROOT/p) for p in extra(r)]} for r in routes]}
    request_path=plan_dir/'request.json';write_changed(request_path,(json.dumps(request,sort_keys=True)+'\n').encode())
    selection_path=plan_dir/'includes.json'
    # Source generator's parser cache; shared compiler still validates actual
    # imported files when it consumes the emitted tree.
    subprocess.run([str(Path(os.sys.executable)),str(ROOT/'website/buildtools/include_cache.py'),'--root',str(ROOT),'--planner',str(ROOT/'build/example-includes'),'--catalog',str(ROOT/'build/site-examples/modules.json'),'--request',str(request_path),'--output',str(selection_path),'--cache',str(plan_dir/'includes-cache.json')],cwd=ROOT,check=True,stdout=subprocess.DEVNULL)
    selection={r['path']:r['includes'] for r in json.loads(selection_path.read_text())['routes']}
    files=inputs();out_manifest=output/'.producer-files.json';old=json.loads(out_manifest.read_text()) if out_manifest.exists() else {'files':{}}
    published={};changed=[];generation_started=False
    def begin_generation():
        nonlocal generation_started
        if not generation_started:write_changed(output/'source-generation',b'pending\n');generation_started=True
    for relative,source in sorted(files.items()):
        data=source.read_bytes()
        if relative.startswith('build/') and source.suffix=='.goose':
            # Rebase explicit generated absolute package imports into this
            # source snapshot. Preserve displayed literals and authored code.
            data=IMPORT.sub(lambda m:m.group(0).replace('"'+m.group(1)+'"','"'+str(output/Path(m.group(1)).relative_to(ROOT))+'"') if m.group(1).startswith(str(ROOT)+'/') else m.group(0),data.decode()).encode()
        if relative=='website/server.goose':
            old_import=b'import routes from \"../build/site_routes\";';assert data.count(old_import)==1;data=data.replace(old_import,b'import routes from \"../build/gandr\";')
        if relative=='website/host/reactor.goose':
            old_import=b'import routes from "../../build/site_routes";';assert data.count(old_import)==1;data=data.replace(old_import,b'import routes from "../../build/gandr";')
        if write_changed(output/relative,data,None if relative=='website/site.css' else begin_generation):changed.append(relative)
        published[relative]=digest(data)
    for relative in old['files'].keys()-published.keys():
        path=output/relative
        if path.is_relative_to(output) and path.is_file():begin_generation();path.unlink();changed.append(relative)
    # CSS content is transported live; it does not change a compiler generation.
    generation=digest(json.dumps({p:h for p,h in published.items() if p!='website/site.css'},sort_keys=True).encode())
    aliases=list(json.loads(catalog.read_text()).get('links',[]))
    # Roadmap pages and captured design articles retain their authored source
    # identity so normal Markdown links resolve through the shared route map.
    capabilities=json.loads((ROOT/'build/site-capabilities/manifest.json').read_text())
    linked={a['file'] for a in aliases}
    for item in capabilities.get('roadmapPages',[]):
        if item['source'] not in linked:
            aliases.append({'file':item['source'],'path':'/roadmap/'+item['id']});linked.add(item['source'])
    for item in capabilities.get('roadmapAssets',[]):
        if item['source'] not in linked:
            aliases.append({'file':item['source'],'path':item['url']});linked.add(item['source'])
    spec={'format':1,'generation':generation,'generationFile':'source-generation','mounts':mounts,'includes':[],
          'routes':[{'path':r['path'],'includes':list(dict.fromkeys(extra(r)+selection[r['path']]))} for r in routes],
          'aliases':aliases,
          'nativeInputs':[p for p in sorted(published) if Path(p).suffix in SOURCE_SUFFIXES]}
    write_changed(output/'compiler-inputs.json',(json.dumps(spec,sort_keys=True)+'\n').encode(),begin_generation)
    config='import std; import os; fn main(){ assert(write_file_atomic("build/gandr/build-selection", "profile=filesystem-site\\nroutes=website/routes\\nshared=website/components.gsx\\ninputs=compiler-inputs.json\\nhost=website/host/reactor.goose\\ncss=website/site.css\\n")); }\n'
    write_changed(output/'build.goose',config.encode(),begin_generation)
    write_changed(out_manifest,(json.dumps({'files':published},sort_keys=True)+'\n').encode())
    write_changed(output/'source-generation',(generation+'\n').encode())
    # Do not let the producer's own housekeeping trigger compiler work.
    # Previous inventory is private and ignored by normal source watching.
    report={'output':str(output),'files':len(published),'changed':changed,'routes':len(routes),'generation':generation,'pagesCompiled':0,'nativeRenderersRun':0}
    return report

def publish_host(report, target='reactor', verification='prepared-preview'):
    """Publish a launcher for the actual normal-build executable, without relinking."""
    project=Path(report['output']).resolve()
    if not project.is_relative_to(ROOT/'build'):raise ValueError('Unexpected source project')
    native=project/'build/gandr/native'
    with native.open('rb') as stream:
        if stream.read(4)!=b'\x7fELF':raise ValueError('Expected the actual native website executable')
    if (project/'source-generation').read_text()!=report['generation']+'\n':raise ValueError('Source generation changed before host publication')
    relative=project.relative_to(ROOT/'build').as_posix()
    launcher=('#!/bin/sh\nset -eu\nroot=$(CDPATH= cd -- "$(dirname -- "$0")/'+relative+'" && pwd)\n'
              'cd "$root"\nexec "$root/build/gandr/native" "$@"\n')
    write_changed(ROOT/'build'/target,launcher.encode());(ROOT/'build'/target).chmod(0o755)
    metadata=report|{'native':native.relative_to(ROOT).as_posix(),'nativeSha256':digest(native.read_bytes()),'launcher':'build/'+target,'compiler':'gandr build','verificationMode':verification}
    name='website-build.json' if target=='reactor' else 'website-build-'+target+'.json'
    write_changed(ROOT/'build'/name,(json.dumps(metadata,indent=2)+'\n').encode())
    return metadata

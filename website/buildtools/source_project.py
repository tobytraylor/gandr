"""Assemble normal Gandr source inputs. Never compile pages or run renderers."""
from pathlib import Path,PurePosixPath
import hashlib,json,os,re,shutil,subprocess,stat
from .sitemap import generate as generate_sitemap
from .page_dependencies import catalog_source_inputs, extra, select, request_for, route_providers, include_projection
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

IMMUTABLE_RECEIPT='.immutable-assets.json'

def _identity(path):
    """Mutation-sensitive identity for a regular, non-link file."""
    try: info=path.lstat()
    except FileNotFoundError:return None
    if stat.S_ISLNK(info.st_mode) or not stat.S_ISREG(info.st_mode):return None
    return {'dev':info.st_dev,'ino':info.st_ino,'size':info.st_size,
            'mtime_ns':info.st_mtime_ns,'ctime_ns':info.st_ctime_ns}

def _immutable_receipt(path):
    if not path.is_file() or path.is_symlink():return {}
    try:
        value=json.loads(path.read_text())
        if not isinstance(value,dict):return {}
        records=value.get('records')
        if value.get('format')!=1 or not isinstance(records,dict):return {}
        return records
    except (OSError,ValueError,TypeError):
        return {}

def _immutable_manifest(files):
    """Validate the SDK manifest before using its expected hashes."""
    manifest=files.get('build/sdk-downloads/manifest.json')
    if manifest is None:return {}
    try:value=json.loads(manifest.read_text())
    except (OSError,ValueError) as error:raise ValueError('Invalid SDK download manifest') from error
    if not isinstance(value,dict):raise ValueError('SDK download manifest must be an object')
    assets=value.get('assets')
    if not isinstance(assets,dict):raise ValueError('SDK download manifest has no assets map')
    expected={}
    for entry in assets.values():
        if not isinstance(entry,dict) or not isinstance(entry.get('file'),str) or not isinstance(entry.get('sha256'),str):
            raise ValueError('SDK download manifest contains an invalid asset')
        relative=entry['file']
        parsed=PurePosixPath(relative)
        if (not relative.startswith('build/sdk-downloads/') or parsed.is_absolute() or
                any(part in {'','.','..'} for part in parsed.parts) or relative in expected):
            raise ValueError('SDK download manifest contains an unsafe or duplicate asset path: '+relative)
        if relative not in files:raise ValueError('SDK download manifest asset is missing: '+relative)
        if len(entry['sha256'])!=64:raise ValueError('SDK download manifest has an invalid asset hash: '+relative)
        expected[relative]=entry['sha256']
    return expected

def _reject_symlink_segments(path,root,relative):
    try:parts=path.relative_to(root).parts
    except ValueError:raise ValueError('Immutable path is outside its root: '+relative)
    cursor=root
    for part in parts:
        cursor=cursor/part
        if cursor.is_symlink():raise ValueError('Immutable path contains a symlink segment: '+relative)

def _reuse_immutable(relative,source,destination,old,expected,on_change=None,output_root=None):
    asset_root=(ROOT/'build/sdk-downloads').resolve()
    _reject_symlink_segments(source,asset_root,relative)
    if not source.is_relative_to(asset_root):
        raise ValueError('Immutable source is outside the SDK download root: '+relative)
    if output_root is not None:_reject_symlink_segments(destination,output_root,relative)
    source_id=_identity(source);destination_id=_identity(destination)
    if source_id is None:raise ValueError('Immutable source must be a regular non-symlink file: '+relative)
    record=old.get(relative)
    if (isinstance(record,dict) and destination_id is not None and
            record.get('source')==source_id and record.get('destination')==destination_id and
            record.get('sha256')==expected):
        return record['sha256'],False,record
    data=source.read_bytes();actual=digest(data)
    if expected and actual!=expected:raise ValueError('SDK download asset hash mismatch: '+relative)
    if _identity(source)!=source_id:raise ValueError('SDK download asset changed while being read: '+relative)
    changed=write_changed(destination,data,on_change)
    destination_id=_identity(destination)
    if destination_id is None:raise ValueError('Immutable output must be a regular non-symlink file: '+relative)
    if _identity(source)!=source_id:raise ValueError('SDK download asset changed during export: '+relative)
    return actual,changed,{'source':source_id,'destination':destination_id,'sha256':actual,'bytes':len(data)}

def inputs():
    selected={}
    for directory in AUTHORED:
        for base,dirs,files in os.walk(ROOT/directory,followlinks=False):
            if directory=='docs' and Path(base)==ROOT/'docs':
                dirs[:]=[d for d in dirs if d not in {'design','roadmap'}]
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
            if directory=='build/site-capabilities' and path.relative_to(base).as_posix() not in {'listing.gsx','roadmap.gsx'}:continue
            if directory=='build/isolated-previews' and path not in explicit_assets and path!=base/'manifest.json':continue
            if directory=='build/learn-projects' and path not in explicit_assets and path.name!='assets.json':continue
            if directory=='build/sdk-downloads' and path not in explicit_assets and path.name not in {'sdk_downloads.goose','manifest.json'}:continue
            if path not in explicit_assets and path.suffix not in {'.goose','.gsx','.md','.build','.wasm','.bin','.state','.json','.html','.txt','.xml','.js','.css','.zip','.vsix','.gz','.svg','.png','.jpg','.webp','.sh'}:continue
            if directory=='build/site-examples' and path.name=='tasks.json':continue  # Contributor graph metadata.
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

def watch_inputs():
    selected=inputs()
    # Status authority is observed without exporting private backlog prose.
    selected['docs/design/burndown.md']=ROOT/'docs/design/burndown.md'
    return selected

def _export_source(relative,source,output,record,on_change):
    """Reuse only bytes this producer already verified at both paths."""
    destination=output/relative
    source_id=_identity(source);destination_id=_identity(destination)
    if source_id is None:raise ValueError('Source must be a regular non-symlink file: '+relative)
    if (record is not None and destination_id is not None and
            record['source']==source_id and record['destination']==destination_id):
        return record['sha256'],False,record,True
    data=source.read_bytes()
    if relative.startswith('build/') and source.suffix=='.goose':
        # Rebase imports, preserving displayed literals and authored code.
        data=IMPORT.sub(lambda m:m.group(0).replace('"'+m.group(1)+'"','"'+str(output/Path(m.group(1)).relative_to(ROOT))+'"') if m.group(1).startswith(str(ROOT)+'/') else m.group(0),data.decode()).encode()
    if relative=='website/server.goose':
        old_import=b'import routes from "../build/site_routes";';assert data.count(old_import)==1;data=data.replace(old_import,b'import routes from "../build/gandr";')
    if relative=='website/host/reactor.goose':
        old_import=b'import routes from "../../build/site_routes";';assert data.count(old_import)==1;data=data.replace(old_import,b'import routes from "../../build/gandr";')
    if _identity(source)!=source_id:raise ValueError('Source changed while being read: '+relative)
    changed=write_changed(destination,data,on_change)
    destination_id=_identity(destination)
    if destination_id is None:raise ValueError('Export must be a regular non-symlink file: '+relative)
    sha=digest(data)
    return sha,changed,{'source':source_id,'destination':destination_id,'sha256':sha},False


def export(output=DEFAULT, *, source_inputs=None, cache=None, tasks=False, changes=None, graph=None):
    output=Path(output).resolve()
    if not output.is_relative_to(ROOT/'build') or output==ROOT/'build':raise ValueError('Website source output must be a private directory under build/')
    prepared={}
    context=(str(ROOT),str(output))
    cached=cache if cache is not None and cache.get('context')==context else {}
    planning=dict(cached.get('planning',{}))
    def task(name, action):
        return graph.call(name, action) if graph else action()
    if tasks:
        from .generation_tasks import run_task, sitemap, include_selection
    catalog=ROOT/'build/site-examples/manifest.json'
    if not catalog.is_file():raise ValueError('Prepare website examples before source export')
    catalog_data=json.loads(catalog.read_text());providers=route_providers(catalog_data)
    # Goose discovers route conventions; Python consumes declared includes.
    # Neither generates executable application code here.
    plan_dir=ROOT/'build/website-source-plan';plan_dir.mkdir(exist_ok=True)
    mounts=[{'directory':'docs/learn','prefix':'/learn','layout':'website/layouts/documentation.gsx'},
            {'directory':'docs/reference','prefix':'/reference','layout':'website/layouts/documentation.gsx'},
            {'directory':'docs/contributing','prefix':'/learn/contributing','layout':'website/layouts/documentation.gsx'}]
    for name in ('auth','database','i18n','ui','search','prompts'):
        mounts.append({'directory':'docs/extensions/'+name,'prefix':'/extensions/'+name,'layout':'website/layouts/extension.gsx'})
    # Documentation previews use their verified HTML/state/Wasm via the
    # existing preview host; do not compile the same examples as routes again.
    command=[str(ROOT/'build/gsroutes'),'website/routes',str(plan_dir),'build/public/pages']
    for m in mounts:command+=['--mount',m['directory'],m['prefix'],m['layout']]
    plan_path=plan_dir/'plan.json'
    def discover_routes():
        subprocess.run(command,cwd=ROOT,env=os.environ|{'GANDR_SOURCE_ROOT':str(ROOT)},check=True,stdout=subprocess.DEVNULL)
    if tasks:
        inventory=source_inputs if source_inputs is not None else inputs()
        route_roots=('website/routes/',*(m['directory']+'/' for m in mounts))
        membership=sorted(name for name in inventory if name.startswith(route_roots))
        topology=plan_dir/'route-membership.json'
        data=(json.dumps(membership)+'\n').encode()
        if write_changed(topology,data) and graph:graph.produced(topology,data)
        discovered=task('routes',lambda:run_task(ROOT,'routes',discover_routes,
                        {topology,ROOT/'build/gsroutes'},[plan_path]))
        prepared['routes']=discovered
    else:
        discover_routes();discovered=True
    routes=planning.get('routes') if not discovered else None
    if routes is None:routes=json.loads(plan_path.read_text())['routes']
    planning['routes']=routes
    if tasks:
        prepared['sitemap']=task('sitemap',lambda:sitemap(ROOT,routes,ROOT/'build/public',lambda selected:generate_sitemap(selected,ROOT/'build/public')))
    else:
        generate_sitemap(plan_path, ROOT/'build/public')
    references=dict(planning.get('references',{}))
    request=request_for(ROOT,routes,cache=references,changed=changes,providers=providers)
    planning['references']=references
    request_path=plan_dir/'request.json'
    data=(json.dumps(request,sort_keys=True)+'\n').encode()
    if write_changed(request_path,data) and graph:graph.produced(request_path,data)
    selection_path=plan_dir/'includes.json'
    projection_path=plan_dir/'include-projection.json'
    projection_data=(json.dumps(include_projection(ROOT),sort_keys=True)+'\n').encode()
    if write_changed(projection_path,projection_data) and graph:graph.produced(projection_path,projection_data)
    def select_includes():
        write_changed(selection_path,(json.dumps(select(ROOT,request),sort_keys=True)+'\n').encode())
    if tasks:
        selected=task('include_selection',lambda:include_selection(ROOT,request_path,selection_path,select_includes,projection_path))
        prepared['includeSelection']=selected
    else:
        select_includes();selected=True
    selection=planning.get('selection') if not selected else None
    if selection is None:
        selection={r['path']:[Path(p).relative_to(ROOT).as_posix() if Path(p).is_absolute() else p for p in r['includes']]
                   for r in json.loads(selection_path.read_text())['routes']}
    planning['selection']=selection
    # The watcher may supply its discovered inventory for route/Markdown/CSS
    # content edits after checking directory membership. Structural/import
    # edits rediscover first. Watch may reuse bytes verified by this process;
    # normal exports still read/hash every ordinary source file.
    files=inputs() if source_inputs is None else {name:path for name,path in source_inputs.items() if not name.startswith(('docs/design/','docs/roadmap/'))}
    out_manifest=output/'.producer-files.json';old=json.loads(out_manifest.read_text()) if out_manifest.exists() else {'files':{}}
    incremental=changes is not None and bool(cached) and cached.get('published')==old['files']
    work=set(changes or ()) | (files.keys()-old['files'].keys())
    immutable_expected=(cached['immutableExpected'] if incremental and 'build/sdk-downloads/manifest.json' not in work
                        else _immutable_manifest(files))
    immutable_path=output/IMMUTABLE_RECEIPT
    immutable_old=cached['immutable'] if incremental else _immutable_receipt(immutable_path)
    immutable_new={}
    previous=cached.get('files',{})
    source_records={};reused=0
    published={};changed=[];generation_started=False;processed=set()
    def begin_generation():
        nonlocal generation_started
        if not generation_started:write_changed(output/'source-generation',b'pending\n');generation_started=True
    for relative,source in sorted(files.items()):
        if incremental and relative not in work and cached['sources'].get(relative)==source:
            if relative in immutable_expected:
                immutable_new[relative]=immutable_old[relative]
            else:
                source_records[relative]=previous[relative]
            published[relative]=old['files'][relative];reused+=1
            continue
        processed.add(relative)
        if relative in immutable_expected:
            data_hash,did_change,record=_reuse_immutable(relative,source,output/relative,immutable_old,immutable_expected.get(relative),begin_generation,output)
            immutable_new[relative]=record
            if did_change:begin_generation();changed.append(relative)
            published[relative]=data_hash
            continue
        record=previous.get(relative)
        if record is not None and record['sha256']!=old['files'].get(relative):record=None
        sha,did_change,record,did_reuse=_export_source(relative,source,output,record,None if relative=='website/site.css' else begin_generation)
        source_records[relative]=record
        if did_change:changed.append(relative)
        reused+=did_reuse
        published[relative]=sha
    for relative in old['files'].keys()-published.keys():
        path=output/relative
        if path.is_relative_to(output) and path.is_file():begin_generation();path.unlink();changed.append(relative)
    # CSS content is transported live; it does not change a compiler generation.
    for relative,record in (immutable_new|source_records).items():
        if incremental and relative not in processed:continue
        if _identity(files[relative])!=record['source'] or _identity(output/relative)!=record['destination']:
            raise ValueError('Source or exported file changed before generation completed: '+relative)
    generation=digest(json.dumps({p:h for p,h in published.items() if p!='website/site.css'},sort_keys=True).encode())
    aliases=list(catalog_data.get('links',[]))
    captures=catalog_source_inputs(ROOT)
    source_only={p for paths in captures.values() for p in paths}
    spec={'format':1,'generation':generation,'generationFile':'source-generation','mounts':mounts,'includes':[],
          'routes':[{'path':r['path'],'includes':list(dict.fromkeys(extra(r,providers)+selection[r['path']]))} for r in routes],
          'aliases':aliases,'sourceCaptures':captures,
          'nativeInputs':[p for p in sorted(published) if Path(p).suffix in SOURCE_SUFFIXES and p not in source_only]}
    write_changed(output/'compiler-inputs.json',(json.dumps(spec,sort_keys=True)+'\n').encode(),begin_generation)
    config='import std; import os; fn main(){ assert(write_file_atomic("build/gandr/build-selection", "profile=filesystem-site\\nroutes=website/routes\\nshared=website/components.gsx\\ninputs=compiler-inputs.json\\nhost=website/host/reactor.goose\\ncss=website/site.css\\n")); }\n'
    write_changed(output/'build.goose',config.encode(),begin_generation)
    write_changed(out_manifest,(json.dumps({'files':published},sort_keys=True)+'\n').encode())
    receipt={'format':1,'records':immutable_new}
    write_changed(immutable_path,(json.dumps(receipt,sort_keys=True,separators=(',',':'))+'\n').encode())
    write_changed(output/'source-generation',(generation+'\n').encode())
    if cache is not None:
        cache.clear();cache.update({'context':context,'files':source_records,'planning':planning,
                                    'published':published,'sources':dict(files),'immutable':immutable_new,
                                    'immutableExpected':immutable_expected})
    # Do not let the producer's own housekeeping trigger compiler work.
    # Previous inventory is private and ignored by normal source watching.
    report={'output':str(output),'files':len(published),'reusedFiles':reused,'changed':changed,'routes':len(routes),'generation':generation,'pagesCompiled':0,'nativeRenderersRun':0,'processedFiles':len(processed)}
    if tasks:report['preparation']=prepared
    return report

def changed_outputs(output, cache):
    """Periodic watch safety check, outside the changed-file export path."""
    output=Path(output).resolve()
    if cache.get('context')!=(str(ROOT),str(output)):return set()
    return {name for name,record in (cache['files']|cache['immutable']).items()
            if _identity(output/name)!=record['destination']}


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

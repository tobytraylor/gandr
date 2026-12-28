#!/usr/bin/env python3
"""Prepare Learn workcopies and ZIPs from the canonical sidebar and source map.

The compiler's AST owns imports/components; Python copies files, invokes the
installed SDK and packages sources. A website preview is never evidence that a
source bundle is an independently runnable default-profile application.
"""
from __future__ import annotations
import argparse
import hashlib
import json
import os
from pathlib import Path
import re
import shlex
import shutil
import subprocess
from zipfile import ZipFile, ZipInfo, ZIP_DEFLATED

ROOT = Path(__file__).resolve().parents[1]
DEFAULT_SDK = ROOT / 'build/tool-dist'
SKIP = {'build', '.git', 'node_modules', '__pycache__', '.goose-home', '.pixi'}

class ExportError(ValueError):
    pass

def slug(value):
    return re.sub('[^a-z0-9]+', '-', value.lower()).strip('-') or 'example'

def digest(path):
    return hashlib.sha256(path.read_bytes()).hexdigest()

def save(path, value):
    path.parent.mkdir(parents=True, exist_ok=True)
    data = json.dumps(value, ensure_ascii=False, indent=2) + '\n'
    path.write_text(data)

def file_info(path, relative):
    return {'path': relative, 'sha256': digest(path), 'bytes': path.stat().st_size}

def files(directory, project=False):
    return sorted(p for p in directory.rglob('*') if p.is_file() and not p.is_symlink()
                  and not (p.relative_to(directory).parts[0] in SKIP if project else any(v in SKIP for v in p.relative_to(directory).parts)))

class SDKChecks:
    """Successful delivery checks, independent of curriculum-wide packaging."""
    def __init__(self, root, sdk, cache=None):
        self.root=root;self.sdk=sdk
        self.cache=cache or root/'build/cache/learn-sdk-checks'
        manifest=json.loads((sdk/'manifest.json').read_text())
        inputs={}
        for name,record in sorted(manifest['files'].items()):
            path=sdk/name
            actual=digest(path)
            if actual!=record['sha256']:
                raise ExportError('SDK input differs from its manifest: '+name)
            inputs[name]=[actual,path.stat().st_mode & 0o111]
        identity={'sdk':str(sdk),'manifest':digest(sdk/'manifest.json'),'files':inputs,'recipe':digest(Path(__file__)),
                  'environment':{key:os.environ.get(key,'') for key in ('PATH','CC','CFLAGS','CXXFLAGS','LDFLAGS','GOOSE_CC','GOOSE_STDLIB','CPATH','LIBRARY_PATH','LD_LIBRARY_PATH')}}
        self.identity=hashlib.sha256(json.dumps(identity,sort_keys=True).encode()).hexdigest()

    def verify(self):
        if type(self)(self.root,self.sdk,self.cache).identity!=self.identity:
            raise ExportError('SDK changed during Learn verification')

    def key(self, project, kind, expected=None):
        inputs={p.relative_to(project).as_posix():[digest(p),p.stat().st_mode & 0o111]
                for p in files(project,project=True)}
        return hashlib.sha256(json.dumps({'sdk':self.identity,'kind':kind,'expected':expected,'inputs':inputs},sort_keys=True).encode()).hexdigest()

    def reuse(self, key, logs):
        base=self.cache/key
        try:
            record=json.loads((base/'receipt.json').read_text())
            if record.get('key')!=key or record.get('passed') is not True:return False
            if set(record['logs']) not in ({'check.log','build.log'},{'native-build.log','native-output.log'}):return False
            captured={}
            for name,sha in record['logs'].items():
                if name not in ('check.log','build.log','native-build.log','native-output.log'):return False
                data=(base/name).read_bytes()
                if hashlib.sha256(data).hexdigest()!=sha:return False
                captured[name]=data
        except (OSError,ValueError,KeyError,TypeError):return False
        logs.mkdir(parents=True,exist_ok=True)
        for name,data in captured.items():(logs/name).write_bytes(data)
        print('Reused installed-SDK check:',key[:16])
        return True

    def store(self, key, logs):
        base=self.cache/key;base.mkdir(parents=True,exist_ok=True);captured={}
        for name in ('check.log','build.log','native-build.log','native-output.log'):
            path=logs/name
            if path.is_file():
                data=path.read_bytes();(base/name).write_bytes(data)
                captured[name]=hashlib.sha256(data).hexdigest()
        temporary=base/('receipt.tmp-'+str(os.getpid()))
        save(temporary,{'key':key,'passed':True,'logs':captured})
        temporary.replace(base/'receipt.json')

def run(command, cwd, log, env=None):
    log.parent.mkdir(parents=True, exist_ok=True)
    result = subprocess.run([str(v) for v in command], cwd=cwd, env=env,
                            stdout=subprocess.PIPE, stderr=subprocess.STDOUT, timeout=180)
    log.parent.mkdir(parents=True, exist_ok=True)
    log.write_bytes(result.stdout)
    return result

def canonical_path(root, path):
    value = Path(path)
    if value.is_absolute():
        value = value.resolve().relative_to(root)
    if '..' in value.parts or not value.parts or (root/value).is_symlink():
        raise ExportError('unsafe canonical path: ' + str(path))
    candidate = root / value
    if not candidate.is_file():
        raise ExportError('missing canonical source: ' + str(value))
    return value

def write_build(project, entry):
    text = '''import std;
import os;
const GANDR_PROFILE: const u8[:] = "resumable";
const GANDR_ENTRY: const u8[:] = "src/Entry.gsx";
fn main() {
    var out: u8[>..] = []; format(out, "profile=", GANDR_PROFILE, "\\nentry=", GANDR_ENTRY, "\\n");
    assert(write_file_atomic("build/gandr/build-selection", out));
}
'''
    (project/'build.goose').write_text(text.replace('src/Entry.gsx', entry))

def package_project(root, out, project, relative):
    archive = out/'downloads'/('learn-' + slug(str(relative)) + '.zip')
    archive.parent.mkdir(parents=True, exist_ok=True)
    def put(handle, name, data, executable=False):
        info=ZipInfo(name, (1980,1,1,0,0,0)); info.compress_type=ZIP_DEFLATED
        info.external_attr=(0o100755 if executable else 0o100644)<<16
        handle.writestr(info, data)
    with ZipFile(archive.with_suffix('.tmp'), 'w') as handle:
        for path in files(project,project=True):
            put(handle, project.name+'/'+path.relative_to(project).as_posix(), path.read_bytes(), bool(path.stat().st_mode & 0o111))
        put(handle, 'LICENSE', (root/'LICENSE').read_bytes())
        put(handle, 'NOTICE', (root/'NOTICE').read_bytes())
    archive.with_suffix('.tmp').replace(archive)
    if archive.stat().st_size > 262144:
        raise ExportError('source archive exceeds native 256KiB reply bound: '+str(relative))
    return {'archive': archive.relative_to(out).as_posix(), 'downloadUrl':'/downloads/learn/'+archive.name,
            'sha256':digest(archive), 'bytes':archive.stat().st_size}

def prepare_project(root, out, sdk, inspect_tool, item, identity, relative, lesson, snippets, checks):
    project=out/relative
    if project.exists():
        raise ExportError('fresh output required; refusing to overwrite '+str(project))
    project.mkdir(parents=True)
    logs=out/'checks'/slug(str(relative))
    source_rows={row['path']:row for group in ('sourceFiles','projectFiles') for row in item.get(group,[])}
    if not source_rows:
        raise ExportError('mapped example has no source: '+identity)
    primary=next((p for p,row in source_rows.items() if row.get('role')=='primary'), next(iter(source_rows)))
    canonical={canonical_path(root,p) for p in source_rows}
    context=item.get('sourceContext', {})
    snippet=snippets.get(primary, {}) if item.get('kind')!='docs-inline' else {}
    context={**{k:snippet[k] for k in ('prefix','suffix','root') if k in snippet}, **context}
    inline='body' in context
    generated=None
    if inline:
        assembled=context.get('prefix','')+context['body']+context.get('suffix','')
        generated=Path(primary).with_suffix('.gsx')
    elif context.get('prefix') or context.get('suffix'):
        assembled=context.get('prefix','')+(root/primary).read_text()+context.get('suffix','')
        generated=Path(primary)
    # Use the exact quick-start project including its helper and build entry.
    if primary.startswith('templates/minimal/'):
        canonical.update(p.relative_to(root) for p in files(root/'templates/minimal'))
    inspector=None
    inspect_input=root/primary
    if generated:
        inspect_input=project/'src/tree'/generated
        inspect_input.parent.mkdir(parents=True,exist_ok=True);inspect_input.write_text(assembled)
    if inspect_input.suffix=='.gsx':
        info=logs/'inspect.json'
        result=run([inspect_tool,'--inspect',inspect_input,info],root,logs/'inspect.log')
        if result.returncode==0:
            inspector=json.loads(info.read_text())
            for path in inspector['moduleLoaded']:
                resolved=Path(path)
                if not resolved.is_absolute():resolved=root/resolved
                if resolved.resolve().is_relative_to(root) and not resolved.resolve().is_relative_to(project):
                    canonical.add(canonical_path(root,resolved))
            # Goose package identity includes the whole directory, including
            # sibling source/C/build inputs rather than a flattened basename.
            for module in inspector['importedModules']:
                package=Path(module['path'])
                if not package.is_absolute():package=root/package
                if package.resolve().is_relative_to(root) and package.is_dir():
                    canonical.update(p.relative_to(root) for p in files(package) if p.suffix in ('.goose','.gsx','.build','.c','.h') or p.name in ('LICENSE','NOTICE','COPYING'))
    for path in sorted(canonical):
        row=source_rows.get(path.as_posix())
        if row and row.get('sha256') and row['sha256']!=digest(root/path):
            raise ExportError('source map hash is stale: '+str(path))
        if generated and path==Path(primary):
            continue
        target=project/'src/tree'/path;target.parent.mkdir(parents=True,exist_ok=True);shutil.copyfile(root/path,target)
    if generated:
        target=project/'src/tree'/generated;target.parent.mkdir(parents=True,exist_ok=True);target.write_text(assembled)
    provenance={'format':2,'identity':identity,'title':item.get('title') or identity.split(':')[-1].removeprefix('doc-').replace('-',' ').title(),
                'lessonUrls':[lesson['url']], 'identities':[identity], 'project':str(relative), 'preview':item.get('preview',''),
                'sdkVersion':(sdk/'VERSION').read_text().strip(),
                'sourceFiles':[{**file_info(root/p,p.as_posix()),'workingPath':(Path('src/tree')/(generated if generated and p==Path(primary) else p)).as_posix(),'contextApplied':bool(generated and p==Path(primary))} for p in sorted(canonical)],
                'sourceContext':context, 'siteExecution':item.get('siteExecution',item.get('execution','source-only')),
                'catalogSlug':item.get('slug') if identity.startswith('catalog:') else None,
                'verificationSuite':item.get('verification',{}).get('verificationSuite',''),
                'executionClass':'source-only', 'commands':[], 'localVerification':'not-applicable'}
    provenance['sourceEntry']=(Path('src/tree')/(generated or Path(primary))).as_posix()
    provenance['declaredProfile']=item.get('profile') or context.get('profile','')
    reason='This example needs its documented compiler/host profile or application context. It is supplied as a source bundle; the standard app commands are not claimed for it.'
    if inspector and inspector['components']:
        components=inspector['components']; root_name=item.get('root') or context.get('root')
        names={c['name'] for c in components}
        if not root_name:root_name='App' if 'App' in names else next((c['name'] for c in reversed(components) if c['propCount']==0),None)
        if root_name in names:
            entry=generated or Path(primary)
            selected=Path('src/tree')/entry
            wrapper=None
            if root_name!='App':
                wrapper=project/'src/tree'/entry.parent/'LearnEntry.gsx'
                if re.fullmatch('[A-Za-z_][A-Za-z0-9_]*',entry.stem):
                    text='import .'+entry.stem+';\n'
                else:
                    text=(project/'src/tree'/entry).read_text()+'\n'
                text+='fn App() { return (<'+root_name+' />); }\n'
                wrapper.write_text(text);selected=wrapper.relative_to(project)
            write_build(project,selected.as_posix())
            key=checks.key(project,'gandr-project')
            passed=checks.reuse(key,logs)
            if not passed:
                check=run([sdk/'gandr','check'],project,logs/'check.log')
                if check.returncode==0:
                    build=run([sdk/'gandr','build'],project,logs/'build.log')
                    passed=build.returncode==0
                if passed:
                    if checks.key(project,'gandr-project')!=key:raise ExportError('Learn project changed during SDK verification: '+identity)
                    checks.store(key,logs)
            if passed:
                provenance.update(executionClass='gandr-project',commands=['gandr check','gandr build','gandr dev --watch'],localVerification='check-and-build-passed')
                reason='Run these commands from this project folder. The entry wrapper only connects the original lesson component to the standard project root.'
            if provenance['executionClass']=='source-only':
                (project/'build.goose').unlink()
                if wrapper:wrapper.unlink()
                reason+=' The default-profile check/build did not pass; see the lesson and its existing verification suite.'
    # Run only documented executable Goose examples. Helpers are source, not apps.
    expected=snippet.get('stdout')
    verified=item.get('verification',{})
    if 'stdout' in verified:expected=verified['stdout']
    if Path(primary).suffix=='.goose' and expected is not None:
        native=project/'build/native';native.parent.mkdir(parents=True,exist_ok=True)
        key=checks.key(project,'native-goose',expected)
        passed=checks.reuse(key,logs)
        if not passed:
            result=run([sdk/'toolchains/goose/goose','build','--debug','--stdlib',sdk/'toolchains/goose/stdlib','-o',native,project/'src/tree'/primary],project,logs/'native-build.log',dict(os.environ,GOOSE_HOME=str(out/'goose-home')))
            if result.returncode==0:
                result=run([native],project,logs/'native-output.log')
                if result.returncode!=0 or result.stdout.decode()!=expected:
                    raise ExportError('documented native output differs: '+identity)
                if checks.key(project,'native-goose',expected)!=key:raise ExportError('Learn project changed during SDK verification: '+identity)
                passed=True;checks.store(key,logs)
        if passed:
            text='''#!/usr/bin/env bash
set -euo pipefail
cd -- "$(dirname -- "${BASH_SOURCE[0]}")"
if [[ -z "${GANDR_SDK:-}" && -n "${GANDR_HOME:-}" ]]; then
    IFS= read -r learn_sdk_version < .gandr-version
    export GANDR_SDK="$GANDR_HOME/versions/$learn_sdk_version"
fi
: "${GANDR_SDK:?Set GANDR_SDK to the installed version directory or source the Gandr home/env file}"
mkdir -p build
export GOOSE_HOME="$PWD/build/goose-home"
"$GANDR_SDK/toolchains/goose/goose" build --debug --stdlib "$GANDR_SDK/toolchains/goose/stdlib" -o build/native '''+shlex.quote('src/tree/'+primary)+''' >&2\nexec ./build/native
'''
            (project/'run.sh').write_text(text);(project/'run.sh').chmod(0o755)
            provenance.update(executionClass='native-goose',commands=['./run.sh'],localVerification='native-exact-stdout-passed',expectedStdout=expected)
            reason='This is an ordinary native Goose program. Set GANDR_SDK to your installed version directory, then run the command from this folder.'
    (project/'.gandr-version').write_text(provenance['sdkVersion']+'\n')
    (project/'.gitignore').write_text('/build/\n')
    commands='\n'.join(provenance['commands'])
    context_text='Primary teaching source: `'+provenance['sourceEntry']+'`.\n'
    if provenance['declaredProfile']:context_text+='Declared profile/context: `'+provenance['declaredProfile']+'`.\n'
    (project/'README.md').write_text('# '+provenance['title']+'\n\nLesson: '+lesson['url']+'\n\nKind: **'+provenance['executionClass']+'**.\n\n'+reason+'\n\n'+context_text+'\n'+('```sh\n'+commands+'\n```\n' if commands else '')+'\nEdit the files in `src/tree/`; this is the project\'s only source tree. Partial/inline examples include the same verification context the documentation uses. Source paths and hashes are recorded in `.learn-project.json` without storing backup copies. This source package does not claim the website host, HTTP services or specialized profile are bundled.\n')
    provenance['workingFiles']=[file_info(p,p.relative_to(project).as_posix()) for p in files(project,project=True)]
    save(project/'.learn-project.json',provenance)
    return {**provenance,**package_project(root,out,project,relative)}

def export(root, nav_path, associations_path, out, sdk=DEFAULT_SDK, only=None):
    root=root.resolve();out=out.resolve();sdk=sdk.resolve()
    if not (sdk/'gandr').is_file():raise ExportError('qualified SDK directory is required')
    if out.exists() and any(out.iterdir()):raise ExportError('use a fresh candidate directory; workcopies are never overwritten')
    requested=set(only or ())
    nav=json.loads(nav_path.read_text());registry=json.loads(associations_path.read_text())
    snippets={r['file']:r for r in json.loads((root/'docs/examples.json').read_text()).get('snippets',[]) if r.get('file')}
    inspect_tool=root/'build/gslearn'
    if not inspect_tool.is_file():raise ExportError('run scripts/gslearn to prepare the shared AST inspector')
    checks=SDKChecks(root,sdk)
    recipe=digest(Path(__file__));nav_hash=digest(nav_path);association_hash=digest(associations_path)
    lessons=[];homes={};sections=[]
    for si,section in enumerate(nav['sections'],1):
        section_rel=Path('examples')/f'{si:02d}-{section["slug"]}'
        sections.append((section,section_rel,[]))
        for gi,group in enumerate(section['groups'],1):
            group_rel=section_rel if len(section['groups'])==1 else section_rel/f'{gi:02d}-{group["slug"]}'
            group_lessons=[];sections[-1][2].append((group,group_rel,group_lessons))
            for lesson in group['lessons']:
                association=registry['lessons'].get(lesson['url'])
                if association is None:raise ExportError('lesson missing from source map: '+lesson['url'])
                row={**lesson,'section':section['title'],'subtopic':group['title'],'projects':[],
                     'classification':association['classification'],'keys':[],'groupDirectory':str(group_rel)}
                lessons.append(row);group_lessons.append(row)
                refs=[] if association['classification'] in ('reading-guide','reading-only') else association.get('examples',[])
                for ref in refs:
                    identity=ref['id'];item=registry['examples'][identity]
                    paths=tuple(sorted({r['path'] for k in ('sourceFiles','projectFiles') for r in item.get(k,[])}))
                    context=item.get('sourceContext',{})
                    key=paths+(json.dumps({k:context.get(k,'') for k in ('body','prefix','suffix')},sort_keys=True),)
                    if key not in row['keys']:row['keys'].append(key)
                    # Embedded teaching examples win over cross-reference links.
                    # The same source/context gets one leaf, linked by all lessons.
                    score=(0 if ref.get('relation') in ('embedded-player','template-reference') else 1,
                           1 if ref.get('relation') not in ('embedded-player','template-reference') and lesson['url'] in ('/learn','/learn/by-example','/learn/learning-path') else 0,
                           len(lessons))
                    if key not in homes:homes[key]={'score':score,'row':row,'item':item,'identity':identity,'identities':[],'lessonUrls':[],'alternates':[]}
                    home=homes[key]
                    if score<home['score']:home.update(score=score,row=row,item=item,identity=identity)
                    if identity not in home['identities']:home['identities'].append(identity);home['alternates'].append(item)
                    if lesson['url'] not in home['lessonUrls']:home['lessonUrls'].append(lesson['url'])
    available={identity for home in homes.values() for identity in home['identities']}
    unknown=requested-available
    if unknown:raise ExportError('example selector is not in the Learn curriculum: '+', '.join(sorted(unknown)))
    out.mkdir(parents=True,exist_ok=True)
    records=[];bykey={};counts={}
    for row in lessons:
        for key in row['keys']:
            home=homes[key]
            if home['row'] is not row:continue
            item=dict(home['item'])
            if not item.get('title'):item['title']=next((a['title'] for a in home['alternates'] if a.get('title')),None)
            if not item.get('preview'):item['preview']=next((a['preview'] for a in home['alternates'] if a.get('preview')),'')
            group=Path(row['groupDirectory']);counts[str(group)]=counts.get(str(group),0)+1
            name=item.get('slug') or home['identity'].split(':')[-1]
            relative=group/f'{counts[str(group)]:02d}-{slug(name)}'
            if requested and requested.isdisjoint(home['identities']):continue
            record=prepare_project(root,out,sdk,inspect_tool,item,home['identity'],relative,row,snippets,checks)
            record['identities']=home['identities'];record['lessonUrls']=home['lessonUrls']
            meta_path=out/relative/'.learn-project.json';meta=json.loads(meta_path.read_text())
            meta.update(identities=record['identities'],lessonUrls=record['lessonUrls']);save(meta_path,meta)
            record.update(package_project(root,out,out/relative,relative));records.append(record);bykey[key]=record
    for row in lessons:
        row['projects']=[bykey[key]['project'] for key in row.pop('keys') if key in bykey]
    # Write reading order as indices, including lessons without runnable examples.
    for section,section_rel,groups in sections:
        section_lines=['# '+section['title'],'','Order follows the Learn sidebar. Each numbered example is one independent app or source bundle.','']
        for group,group_rel,group_lessons in groups:
            lines=['# '+group['title'],'']
            for row in group_lessons:
                lines.extend(['## '+row['title'],'',row['url'],''])
                for project in row['projects']:
                    record=next(r for r in records if r['project']==project)
                    link=os.path.relpath(out/project,out/group_rel)
                    lines.append('- ['+record['title']+']('+link+'/) — '+record['executionClass'])
                if not row['projects']:lines.append('No example selected for this lesson in this partial batch.' if requested else 'Reading or cross-reference lesson; no independent example project.')
                lines.append('')
            (out/group_rel).mkdir(parents=True,exist_ok=True);(out/group_rel/'README.md').write_text('\n'.join(lines)+'\n')
            if group_rel==section_rel:section_lines=lines
            else:section_lines.append('- ['+group['title']+']('+group_rel.name+'/README.md)')
        (out/section_rel/'README.md').write_text('\n'.join(section_lines)+'\n')
    for record in records:
        for source in record['sourceFiles']:
            if digest(root/source['path'])!=source['sha256']:raise ExportError('canonical source changed during preparation: '+source['path'])
    checks.verify()
    if digest(Path(__file__))!=recipe or digest(nav_path)!=nav_hash or digest(associations_path)!=association_hash:
        raise ExportError('preparation inputs changed while projects were being checked')
    if sum(r['bytes'] for r in records)>16777216:raise ExportError('Learn ZIP total exceeds 16MiB')
    manifest={'format':2,'navSha256':nav_hash,'associationsSha256':association_hash,'recipeSha256':recipe,
              'sdkVersion':(sdk/'VERSION').read_text().strip(),'sections':[str(p) for _,p,_ in sections],
              'lessons':lessons,'projects':records}
    if requested:manifest.update(partial=True,selectedIdentities=sorted(requested))
    save(out/'manifest.json',manifest)
    assets={'format':1,'assets':[{'url':r['downloadUrl'],'file':'build/learn-projects/'+r['archive'],'sha256':r['sha256'],'bytes':r['bytes']} for r in records],
            'lessons':[{'url':l['url'],'examples':[{'title':r['title'],'download':r['downloadUrl'],'executionClass':r['executionClass'],'project':r['project']} for r in records if r['project'] in l['projects']]} for l in lessons]}
    save(out/'assets.json',assets)
    lines=['# Learn examples','','The directory order, subtopics and example sequence follow the full Learn sidebar. Reused code/context has one project, linked from every applicable lesson.','','Enter one numbered leaf before running its README commands. `gandr-project` folders use `gandr check`, `gandr build` and `gandr dev --watch`. Native programs and specialized source bundles are labeled separately.','','For the local prerelease SDK, run `source examples/env.sh` once from the repository root before entering a project. A normal installed SDK needs no repository activation.','','The numbered sections below are the examples to browse and run. Unnumbered directories contain shared canonical website/test sources, helpers and compiler fixtures; they are contributor inputs, not a second set of independent starter projects. The earlier six trial copies have been removed.','']
    lines+=['- ['+section['title']+']('+relative.name+'/README.md)' for section,relative,_ in sections]
    if requested:lines[0]='# Selected Learn examples';lines.insert(2,'This partial batch is for focused development. It cannot replace the complete website download inventory.')
    (out/'examples/README.md').write_text('\n'.join(lines)+'\n')
    return manifest

def main():
    parser=argparse.ArgumentParser();parser.add_argument('--root',type=Path,default=ROOT);parser.add_argument('--nav',type=Path,required=True);parser.add_argument('--associations',type=Path,default=ROOT/'website/learn/examples.json');parser.add_argument('--out',type=Path,required=True);parser.add_argument('--sdk',type=Path,default=Path(os.environ.get('GANDR_LEARN_SDK',DEFAULT_SDK)))
    parser.add_argument('--only',action='append',default=[],metavar='EXAMPLE_ID',help='Prepare only these curriculum identities (repeatable); preserve full numbering and mark the batch partial')
    a=parser.parse_args()
    try:result=export(a.root,a.nav,a.associations,a.out,a.sdk,only=a.only)
    except (ExportError,subprocess.TimeoutExpired) as error:raise SystemExit(str(error))
    counts={k:sum(r['executionClass']==k for r in result['projects']) for k in ('gandr-project','native-goose','source-only')}
    print(json.dumps({'lessons':len(result['lessons']),'projects':len(result['projects']),'classes':counts}))
if __name__=='__main__':main()

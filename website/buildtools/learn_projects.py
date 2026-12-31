#!/usr/bin/env python3
"""Contributor preparation/publication of the full Learn example hierarchy."""
from pathlib import Path
import argparse, hashlib, json, os, runpy, subprocess
from zipfile import ZipFile
ROOT=Path(__file__).resolve().parents[2]
TARGET=ROOT/'build/learn-projects'

def digest(path):return hashlib.sha256(path.read_bytes()).hexdigest()
def write(path,data):
    path.parent.mkdir(parents=True,exist_ok=True)
    if path.is_file() and path.read_bytes()==data:return
    temp=path.with_name(path.name+'.learn-tmp');temp.write_bytes(data);temp.replace(path)
def validate(candidate):
    from zipfile import ZipFile
    manifest=json.loads((candidate/'manifest.json').read_text())
    if manifest.get('format')!=2:raise ValueError('Learn projects need the current source-only package format')
    if manifest.get('partial'):raise ValueError('partial Learn preparation cannot replace the full website inventory')
    for row in manifest['projects']:
        path=candidate/row['archive']
        if path.stat().st_size!=row['bytes'] or digest(path)!=row['sha256']:raise ValueError('Learn archive changed: '+row['archive'])
        with ZipFile(path) as archive:
            prefix=Path(row['project']).name+'/'
            if any(name.startswith(prefix+'canonical/') for name in archive.namelist()):raise ValueError('Learn archives must not contain source snapshots')
            for source in row['sourceFiles']:
                if digest(ROOT/source['path'])!=source['sha256']:raise ValueError('Learn source changed: '+source['path'])
                expected=(ROOT/source['path']).read_bytes()
                context=row['sourceContext']
                if source['contextApplied']:
                    expected=(context.get('prefix','')+context.get('body',expected.decode())+context.get('suffix','')).encode()
                data=archive.read(prefix+source['workingPath'])
                if data!=expected:raise ValueError('Learn archive source differs: '+source['path'])
            for file in row['workingFiles']:
                data=archive.read(prefix+file['path'])
                if len(data)!=file['bytes'] or hashlib.sha256(data).hexdigest()!=file['sha256']:raise ValueError('Learn working file differs: '+file['path'])
    return manifest

def publish(candidate,install=False):
    manifest=validate(candidate)
    # Publication is separate from user workcopies: a local edit never becomes
    # the website download, and site rebuilds never overwrite that edit.
    assets=json.loads((candidate/'assets.json').read_text())
    by_project={row['project']:row for row in manifest['projects']}
    assets['lessons']=[{'url':lesson['url'],'examples':[{'title':by_project[project]['title'],'download':by_project[project]['downloadUrl'],'executionClass':by_project[project]['executionClass'],'project':project} for project in lesson['projects']]} for lesson in manifest['lessons']]
    for asset in assets['assets']:
        name=Path(asset['file']).relative_to('build/learn-projects')
        write(TARGET/name,(candidate/name).read_bytes())
    write(TARGET/'assets.json',(json.dumps(assets,ensure_ascii=False,indent=2)+'\n').encode())
    write(TARGET/'manifest.json',(candidate/'manifest.json').read_bytes())
    installed=[]
    if install:
        for row in manifest['projects']:
            destination=ROOT/row['project'];source=candidate/row['project']
            if destination.exists():
                installed.append({'project':row['project'],'status':'preserved-existing'});continue
            if any(p.is_symlink() for p in [destination,*destination.parents] if p.is_relative_to(ROOT)):
                raise ValueError('refusing workcopy symlink: '+str(destination))
            # Copy only the prepared source package, never its verification caches.
            with ZipFile(candidate/row['archive']) as archive:
                prefix=source.name+'/'
                for member in archive.infolist():
                    if not member.filename.startswith(prefix):continue
                    relative=Path(member.filename[len(prefix):])
                    if relative.is_absolute() or '..' in relative.parts:raise ValueError('unsafe Learn member')
                    path=destination/relative;path.parent.mkdir(parents=True,exist_ok=True);path.write_bytes(archive.read(member))
                    if (member.external_attr>>16)&0o111:path.chmod(0o755)
            installed.append({'project':row['project'],'status':'created'})
        # Index changes are applied only to unedited generated indices. Preserve
        # the original root README once, and retain future manually edited indices.
        prior_path=TARGET/'installed-indices.json'
        prior=json.loads(prior_path.read_text()) if prior_path.exists() else {}
        indices={}
        for source in (candidate/'examples').rglob('README.md'):
            if any((ancestor/'.learn-project.json').is_file() for ancestor in source.parents if ancestor.is_relative_to(candidate/'examples')):continue
            relative=source.relative_to(candidate).as_posix();destination=ROOT/relative
            if destination.exists() and relative in prior and digest(destination)!=prior[relative]:continue
            if destination.exists() and relative not in prior:
                if relative!='examples/README.md':continue
                backup=TARGET/'previous-examples-README.md'
                if not backup.exists():backup.write_bytes(destination.read_bytes())
            write(destination,source.read_bytes());indices[relative]=digest(destination)
        write(prior_path,(json.dumps({**prior,**indices},indent=2)+'\n').encode())
        write(TARGET/'workcopies.json',(json.dumps(installed,indent=2)+'\n').encode())
    return manifest

def prepare(sdk,adopt=None,install=False):
    sdk=sdk.resolve()
    nav=ROOT/'build/learn-curriculum/learn-curriculum.json';nav.parent.mkdir(parents=True,exist_ok=True)
    subprocess.run([ROOT/'scripts/gslearn',ROOT/'website/components.gsx',nav],cwd=ROOT,check=True)
    subprocess.run(['python3',ROOT/'scripts/refresh-learn-example-inventory.py','--nav',nav],cwd=ROOT,check=True)
    dependencies=[Path(__file__),ROOT/'scripts/prepare-learn-examples.py',ROOT/'tools/learn_curriculum.goose',ROOT/'website/learn/examples.json',ROOT/'docs/examples.json',ROOT/'LICENSE',ROOT/'NOTICE',sdk/'manifest.json',nav]
    checks=runpy.run_path(str(ROOT/'scripts/prepare-learn-examples.py'))['SDKChecks'](ROOT,sdk)
    key=hashlib.sha256(json.dumps({'sdkChecks':checks.identity,'inputs':{str(p.relative_to(ROOT)) if p.is_relative_to(ROOT) else str(p):digest(p) for p in dependencies}},sort_keys=True).encode()).hexdigest()
    stamp=TARGET/'preparation.json'
    if not adopt and stamp.is_file():
        previous=json.loads(stamp.read_text());candidate=ROOT/previous['candidate']
        if previous['inputsSha256']==key:
            checks.verify()
            manifest=publish(candidate,install);print('Learn projects current:',len(manifest['projects']));return manifest
    if adopt:
        candidate=adopt.resolve()
    else:
        parent=ROOT/'build/learn-project-candidates';parent.mkdir(parents=True,exist_ok=True)
        candidate=parent/key[:16];suffix=0
        while candidate.exists():suffix+=1;candidate=parent/(key[:16]+'-attempt'+str(suffix))
        result=subprocess.run(['python3',ROOT/'scripts/prepare-learn-examples.py','--nav',nav,'--out',candidate,'--sdk',sdk],cwd=ROOT,capture_output=True)
        (parent/(candidate.name+'.log')).write_bytes(result.stdout+result.stderr)
        if result.returncode:raise RuntimeError('Learn preparation failed; see '+str(parent/(candidate.name+'.log')))
    meta=json.loads((candidate/'manifest.json').read_text())
    if meta.get('recipeSha256')!=digest(ROOT/'scripts/prepare-learn-examples.py') or meta['navSha256']!=digest(nav) or meta['associationsSha256']!=digest(ROOT/'website/learn/examples.json') or meta['sdkVersion']!=(sdk/'VERSION').read_text().strip():raise ValueError('candidate no longer matches curriculum/source map/SDK')
    checks.verify()
    manifest=publish(candidate,install)
    write(stamp,(json.dumps({'inputsSha256':key,'candidate':str(candidate.relative_to(ROOT)),'projects':len(manifest['projects'])},indent=2)+'\n').encode())
    print('Prepared Learn projects:',len(manifest['projects']))
    return manifest

if __name__=='__main__':
    p=argparse.ArgumentParser();p.add_argument('--sdk',type=Path,default=Path(os.environ.get('GANDR_LEARN_SDK',ROOT/'build/tool-dist')));p.add_argument('--adopt',type=Path);p.add_argument('--install-workcopies',action='store_true');a=p.parse_args()
    prepare(a.sdk,a.adopt,a.install_workcopies)

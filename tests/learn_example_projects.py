#!/usr/bin/env python3
"""Real project-root checks for Learn exports, provenance and safe workcopies."""
from pathlib import Path
from zipfile import ZipFile
import hashlib, importlib.util, json, os, shutil, subprocess, tempfile
ROOT=Path(__file__).resolve().parents[1]
spec=importlib.util.spec_from_file_location('learn_export',ROOT/'scripts/prepare-learn-examples.py')
module=importlib.util.module_from_spec(spec);spec.loader.exec_module(module)
SDK=Path(os.environ.get('GANDR_LEARN_SDK',ROOT/'build/tool-dist')).resolve()
if not (SDK/'gandr').is_file() and SDK==ROOT/'build/tool-dist':
    subprocess.run(['python3',ROOT/'scripts/package-tool-dist.py'],cwd=ROOT,check=True)
OUT=ROOT/'build/learn-example-project-checks';OUT.mkdir(parents=True,exist_ok=True)
nav={'version':1,'sections':[{'title':'Getting Started','slug':'getting-started','groups':[{'title':'Getting Started','slug':'getting-started','lessons':[
 {'url':'/learn/first-component','title':'First component'},
 {'url':'/learn/goose-introduction','title':'Goose'},
 {'url':'/learn/effect-context','title':'Effects'},
 {'url':'/learn/starter-context','title':'Starter'},
 {'url':'/learn/context-required','title':'Native helper'},
 {'url':'/learn/reading','title':'Reading'}]}]}]}
registry=json.loads((ROOT/'website/learn/examples.json').read_text())
selected=[('doc-inline:first-counter','/learn/first-component'),('snippet:doc-goose-basics','/learn/goose-introduction'),('snippet:doc-effects','/learn/effect-context'),('catalog:starter','/learn/starter-context'),('catalog:interactive-scaffold','/learn/context-required')]
inputs={'examples':{k:registry['examples'][k] for k,_ in selected},'lessons':{url:{'classification':'demonstration','examples':[{'id':key}]} for key,url in selected}}
inputs['lessons']['/learn/reading']={'classification':'reading-only','examples':[]}
with tempfile.TemporaryDirectory(prefix='run-',dir=OUT) as tmp:
    base=Path(tmp);navpath=base/'nav.json';navpath.write_text(json.dumps(nav));assoc=base/'associations.json';assoc.write_text(json.dumps(inputs))
    cache_type=module.SDKChecks
    module.SDKChecks=lambda root,sdk:cache_type(root,sdk,cache=base/'sdk-cache')
    first=module.export(ROOT,navpath,assoc,base/'first',SDK)
    assert first['format']==2 and len(first['lessons'])==6 and len(first['projects'])==5
    assert not first['lessons'][-1]['projects']
    original_run=module.run; sdk_calls=[]
    def counted(command,*args,**kwargs):
        if '--inspect' not in command:sdk_calls.append([str(v) for v in command])
        return original_run(command,*args,**kwargs)
    module.run=counted
    warm=module.export(ROOT,navpath,assoc,base/'warm',SDK)
    assert sdk_calls==[],sdk_calls
    metadata_script=base/'prepare-learn-examples.py'
    metadata_script.write_text((ROOT/'scripts/prepare-learn-examples.py').read_text().replace('Kind: **','Project kind: **'))
    metadata_spec=importlib.util.spec_from_file_location('learn_metadata_edit',metadata_script)
    metadata_module=importlib.util.module_from_spec(metadata_spec);metadata_spec.loader.exec_module(metadata_module)
    metadata_module.SDKChecks=module.SDKChecks;metadata_module.run=counted
    republished=metadata_module.export(ROOT,navpath,assoc,base/'metadata-only',SDK)
    assert sdk_calls==[], 'README-only recipe edit reran SDK compilers'
    assert republished['projects'][0]['sha256']!=first['projects'][0]['sha256']
    receipt=next((base/'sdk-cache').glob('*/receipt.json'))
    record=json.loads(receipt.read_text());cached_log=receipt.parent/next(iter(record['logs']))
    saved_log=cached_log.read_bytes();cached_log.write_bytes(b'corrupt cached proof')
    checker=module.SDKChecks(ROOT,SDK)
    assert not checker.reuse(record['key'],base/'corrupt-cache-check')
    cached_log.write_bytes(saved_log)
    changed=json.loads(json.dumps(inputs))
    context=changed['examples']['doc-inline:first-counter']['sourceContext']
    context['body']=context['body'].replace('Clicked','Pressed')
    edited=base/'edited.json';edited.write_text(json.dumps(changed))
    module.export(ROOT,navpath,edited,base/'edited',SDK)
    assert [c[1] for c in sdk_calls]==['check','build'],sdk_calls
    (OUT/'sdk-cache-proof.json').write_text(json.dumps({'passed':True,'sdk':str(SDK),'sdkVersion':(SDK/'VERSION').read_text().strip(),'warmSDKCommands':0,'editedProjectSDKCommands':len(sdk_calls),'corruptProofRejected':True},indent=2)+'\n')
    # A source diagnostic may retain a source-only classification, never a
    # successful app claim. Unrelated host failures remain retryable.
    rejected=json.loads(json.dumps(inputs))
    rejected['examples']['doc-inline:first-counter']['sourceContext']['body']=context['body'].replace('signal count = 0;', 'signal count = missing_call();')
    rejected_path=base/'rejected.json';rejected_path.write_text(json.dumps(rejected))
    sdk_calls.clear()
    diagnostic=module.export(ROOT,navpath,rejected_path,base/'diagnostic',SDK,only={'doc-inline:first-counter'})
    assert [c[1] for c in sdk_calls]==['check'],sdk_calls
    sdk_calls.clear()
    diagnostic_warm=module.export(ROOT,navpath,rejected_path,base/'diagnostic-warm',SDK,only={'doc-inline:first-counter'})
    assert sdk_calls==[],sdk_calls
    assert diagnostic_warm['projects'][0]['executionClass']=='source-only'
    assert diagnostic_warm['projects'][0]['commands']==[]
    assert diagnostic_warm['projects'][0]['sha256']==diagnostic['projects'][0]['sha256']
    failed_receipt=next(p for p in (base/'sdk-cache').glob('*/receipt.json') if json.loads(p.read_text()).get('reason')=='source-diagnostic')
    failure=json.loads(failed_receipt.read_text())
    assert not checker.reuse(failure['key'],base/'not-a-success')
    (failed_receipt.parent/'check.log').write_text('tampered diagnostic')
    assert not checker.reuse(failure['key'],base/'bad-diagnostic',source_diagnostic=True)
    module.run=original_run
    byid={r['identity']:r for r in first['projects']}
    for identity in ('doc-inline:first-counter','snippet:doc-effects','catalog:starter'):
        assert byid[identity]['executionClass']=='gandr-project',(identity,byid[identity]['executionClass'])
        assert byid[identity]['commands']==['gandr check','gandr build','gandr dev --watch']
    assert byid['snippet:doc-goose-basics']['executionClass']=='native-goose'
    assert byid['catalog:interactive-scaffold']['executionClass']=='source-only'
    assert not byid['catalog:interactive-scaffold']['commands']
    for row in first['projects']:
        project=base/'first'/row['project']
        assert row['sourceEntry'] in {item['workingPath'] for item in row['sourceFiles']}
        assert row['sourceEntry'] in (project/'README.md').read_text()
        with ZipFile(base/'first'/row['archive']) as archive:
            names=archive.namelist()
            assert 'LICENSE' in names and 'NOTICE' in names
            assert not (project/'canonical').exists()
            assert not any(n.startswith(project.name+'/canonical/') for n in names)
            assert not any(n.startswith(project.name+'/build/') or '/.goose-home/' in n for n in names)
            assert not any(archive.read(n).startswith(b'\x7fELF') for n in names)
            for source in row['sourceFiles']:
                expected=(ROOT/source['path']).read_bytes()
                assert hashlib.sha256(expected).hexdigest()==source['sha256']
                if source['contextApplied']:
                    context=row['sourceContext']
                    expected=(context.get('prefix','')+context.get('body',expected.decode())+context.get('suffix','')).encode()
                assert archive.read(project.name+'/'+source['workingPath'])==expected
            for file in row['workingFiles']:
                data=archive.read(project.name+'/'+file['path'])
                assert len(data)==file['bytes'] and hashlib.sha256(data).hexdigest()==file['sha256']
    # Deterministic ZIP bytes are a packaging property. Reuse the already
    # checked workcopies rather than building all five projects again.
    for row in first['projects']:
        repacked=module.package_project(ROOT,base/'repacked',base/'first'/row['project'],Path(row['project']))
        assert repacked['sha256']==row['sha256'],row['identity']
    publisher_spec=importlib.util.spec_from_file_location('learn_publish',ROOT/'website/buildtools/learn_projects.py')
    publisher=importlib.util.module_from_spec(publisher_spec);publisher_spec.loader.exec_module(publisher)
    assert publisher.validate(base/'first')==first
    wanted={'snippet:doc-goose-basics','catalog:interactive-scaffold'}
    partial=module.export(ROOT,navpath,assoc,base/'selected',SDK,only=wanted)
    assert partial['partial'] is True and set(partial['selectedIdentities'])==wanted
    assert {r['identity'] for r in partial['projects']}==wanted
    for row in partial['projects']:
        assert row['project']==byid[row['identity']]['project'], 'selection changed curriculum numbering'
        assert row['sha256']==byid[row['identity']]['sha256'], 'selection changed a source archive'
    assert not (base/'selected'/byid['catalog:starter']['project']).exists()
    assert 'partial batch' in (base/'selected/examples/README.md').read_text()
    try:publisher.validate(base/'selected')
    except ValueError as error:assert 'partial' in str(error)
    else:raise AssertionError('partial preparation was accepted as the full website inventory')
    try:module.export(ROOT,navpath,assoc,base/'unknown',SDK,only={'catalog:does-not-exist'})
    except module.ExportError as error:assert 'not in the Learn curriculum' in str(error)
    else:raise AssertionError('unknown selection silently produced an empty inventory')
    assert not (base/'unknown').exists()
    # An extracted starter works outside the checkout with its actual helper.
    starter=byid['catalog:starter']
    with tempfile.TemporaryDirectory(prefix='gandr-learn-extract-') as extract:
        extract=Path(extract)
        with ZipFile(base/'first'/starter['archive']) as archive:archive.extractall(extract)
        project=extract/Path(starter['project']).name
        for command in ('check','build'):
            result=subprocess.run([str(SDK/'gandr'),command],cwd=project,stdout=subprocess.PIPE,stderr=subprocess.STDOUT)
            (OUT/(command+'.log')).write_bytes(result.stdout)
            assert result.returncode==0,result.stdout.decode()
        assert (project/'build/gandr/native').is_file()
    # Fresh output is required: no regeneration is allowed to replace local edits.
    native=base/'first'/byid['snippet:doc-goose-basics']['project']
    work=native/'src/tree/website/snippets/GooseBasics.goose';work.write_text('// user edit\n')
    before={str(p.relative_to(base/'first')):hashlib.sha256(p.read_bytes()).hexdigest() for p in module.files(base/'first')}
    try:module.export(ROOT,navpath,assoc,base/'first',SDK)
    except module.ExportError:pass
    else:raise AssertionError('export silently overwrote existing output')
    after={str(p.relative_to(base/'first')):hashlib.sha256(p.read_bytes()).hexdigest() for p in module.files(base/'first')}
    assert before==after
    env={**os.environ,'GANDR_SDK':str(SDK)}
    # Run the unedited original ZIP, starting without build output.
    with tempfile.TemporaryDirectory(prefix='gandr-learn-native-') as extract:
        row=byid['snippet:doc-goose-basics']
        with ZipFile(base/'first'/row['archive']) as archive:archive.extractall(extract)
        project=Path(extract)/Path(row['project']).name
        result=subprocess.run(['bash','run.sh'],cwd=project,env=env,stdout=subprocess.PIPE,stderr=subprocess.PIPE)
        assert result.returncode==0,result.stderr.decode()
        assert result.stdout.decode()=='answer=42 count=1\n'
print('PASS Learn independent ZIP projects, exact sources/context, native output, deterministic archives and edit preservation')

#!/usr/bin/env python3
"""Exercise publication gates without modifying immutable historical run artifacts."""
from pathlib import Path
import copy
import importlib.util
import json
import shutil
import tempfile

root=Path(__file__).resolve().parents[1]
def module(name,file):
    spec=importlib.util.spec_from_file_location(name,root/'website/buildtools'/file)
    value=importlib.util.module_from_spec(spec); spec.loader.exec_module(value); return value
runner=module('benchmark_data_checks','benchmark_results.py')
publisher=module('publish_benchmark_checks','benchmark_site.py')
paths=sorted((root/'results/framework-benchmark/runs').glob('*/manifest.json'),reverse=True)
original=next(p for p in paths if (lambda m:m['status']=='passed' and m['mode']=='cpu'
    and set(m['cases'])==set(runner.LOCK['cpuCases']) and {runner.canonical_framework(name) for name in m['frameworks']}==set(runner.LOCK['frameworks']))(json.loads(p.read_text())))
manifest=json.loads(original.read_text()); checks=[]
publisher.runner.LOCK={**publisher.runner.LOCK,'frameworks':manifest['frameworks']}
def check(name): checks.append(name);print('PASS',name)
def rejects(action):
    try: action()
    except (ValueError,TypeError,KeyError): return
    raise AssertionError('Accepted invalid benchmark data')

with tempfile.TemporaryDirectory(prefix='goose-benchmark-checks-') as temp:
    fixture=Path(temp); directory=fixture/'results/framework-benchmark/runs'/manifest['id']
    directory.mkdir(parents=True)
    shutil.copytree(original.parent/'results',directory/'results')
    shutil.copy2(original.parent/'summary.json',directory/'summary.json')
    shutil.copytree(root/'website/benchmarks',fixture/'website/benchmarks')
    (fixture/'website/routes/benchmarks').mkdir(parents=True)
    shutil.copy2(root/'website/routes/benchmarks/history.gsx',fixture/'website/routes/benchmarks/history.gsx')
    metadata=copy.deepcopy(manifest)
    metadata['artifacts']={name:info for name,info in metadata['artifacts'].items() if name.startswith('results/') or name=='summary.json'}
    def save(): (directory/'manifest.json').write_text(json.dumps(metadata))
    save()
    publisher.ROOT=fixture;publisher.OUT=fixture/'build/benchmark-site';publisher.OUT.mkdir(parents=True)
    publisher.main()
    index=json.loads((publisher.OUT/'index.json').read_text())
    assert index['runs'][0]['results']==len(manifest['cases'])*len(manifest['frameworks'])
    assert index['historyPageSize'] == 8
    assert len(index['historyPages']) == 1
    assert index['historyPages'][0]['runs'] == [manifest['id']]
    assert max(len(page['runs']) for page in index['historyPages']) <= index['historyPageSize']
    for page in index['historyPages']:
        source = fixture / page['source']
        assert source.is_file()
        assert source.read_text().count('<section class="benchmark-run"') == len(page['runs'])
    check('real raw samples/statistics validate and produce a complete site matrix')
    performance=index['performance'];assert performance['id']==manifest['id']
    assert performance['gandrComparisonColumn'] is True
    assert performance['gandrRankColumn'] is False
    samples=json.loads((directory/'summary.json').read_text())['results']
    actual={(row['benchmark'],row['framework']):row for row in samples}
    assert len(performance['matrix'])==len(manifest['cases'])
    for row in performance['matrix']:
        assert len(row['values'])==len(manifest['frameworks'])
        for cell in row['values']:
            data=actual[(row['case'],cell['framework'])]
            assert cell['median']==data['values']['total']['median']
            assert cell['samples']==len(data['values']['total']['values'])
            assert cell['raw'] in index['assets']
            assert cell['rank']==1+sum(other['median']<cell['median'] for other in row['values'])
        gandr=next(value for value in row['values'] if value['framework'].startswith('gandr-') or value['framework'].startswith('goose-plus-'))
        assert len(row['gandrComparisons'])==len(manifest['frameworks'])-1
        for comparison in row['gandrComparisons']:
            reference=next(value for value in row['values'] if value['framework']==comparison['framework'])
            assert comparison['referenceMedian']==reference['median']
            expected=(gandr['median']/reference['median']-1)*100
            assert comparison['percentChange']==expected
            assert comparison['label'].endswith('slower' if expected>0 else 'faster') if expected!=0 else comparison['label']=='Same time'
    assert performance['summary'] in index['assets']
    check('performance matrix and downloads come from one complete validated run')
    assert publisher.duration_ranks([4,1,1,2,4,3])==[5,1,1,3,5,4]
    assert publisher.duration_ranks([1.04,1.01,1.04])==[2,1,2]
    check('duration ranks share ties and use unrounded values with lower durations first')
    assert publisher.comparison_label(50,100)=='50.0% faster'
    assert publisher.comparison_label(100,50)=='100.0% slower'
    assert publisher.comparison_label(50,50)=='Same time'
    check('selectable comparisons use the reference duration for both faster and slower labels')
    newer=directory.with_name('20991231T235959Z-deadbeef')
    shutil.copytree(directory,newer)
    newer_metadata=copy.deepcopy(metadata);newer_metadata['id']=newer.name
    (newer/'manifest.json').write_text(json.dumps(newer_metadata))
    publisher.main();updated=json.loads((publisher.OUT/'index.json').read_text())
    assert updated['performance']['id']==newer.name
    assert performance['summary'] in updated['assets']
    assert [run for page in updated['historyPages'] for run in page['runs']] == [newer.name, manifest['id']]
    shutil.rmtree(newer);publisher.main()
    check('a newer run preserves the previous current matrix summary download URL')
    shutil.copytree(directory,newer)
    selected=copy.deepcopy(metadata);selected['id']=newer.name;selected['cases']=manifest['cases'][:1]
    selected_samples=[row for row in samples if row['benchmark'] in selected['cases']]
    for file in (newer/'results').glob('*.json'):
        if json.loads(file.read_text())['benchmark'] not in selected['cases']:file.unlink()
    (newer/'summary.json').write_text(json.dumps({'schema':1,'results':selected_samples}))
    selected['artifacts']={str(file.relative_to(newer)):{'bytes':file.stat().st_size,'sha256':runner.sha(file)}
        for file in newer.rglob('*') if file.is_file() and file.name!='manifest.json'}
    (newer/'manifest.json').write_text(json.dumps(selected))
    publisher.main();subset=json.loads((publisher.OUT/'index.json').read_text())
    assert subset['performance']['id']==manifest['id']
    assert subset['runs'][0]['results']==len(manifest['frameworks'])
    shutil.rmtree(newer);publisher.main()
    check('selected-case measurements stay in history without replacing a complete performance matrix')
    shutil.copytree(directory,newer)
    focused=copy.deepcopy(metadata);focused['id']=newer.name;focused['runScope']='goose-only'
    focused['frameworkMetadata']=[f for f in focused['frameworkMetadata'] if publisher.framework_label(f)=='Gandr']
    focused['frameworks']=[f'{f["type"]}/{f["directory"]}' for f in focused['frameworkMetadata']]
    focused_ids={f['frameworkVersionString'] for f in focused['frameworkMetadata']}
    focused_samples=[row for row in samples if row['framework'] in focused_ids]
    for file in (newer/'results').glob('*.json'):
        if json.loads(file.read_text())['framework'] not in focused_ids:file.unlink()
    (newer/'summary.json').write_text(json.dumps({'schema':1,'results':focused_samples}))
    focused['artifacts']={str(file.relative_to(newer)):{'bytes':file.stat().st_size,'sha256':runner.sha(file)}
        for file in newer.rglob('*') if file.is_file() and file.name!='manifest.json'}
    (newer/'manifest.json').write_text(json.dumps(focused))
    publisher.main();focused_index=json.loads((publisher.OUT/'index.json').read_text())
    assert focused_index['performance']['id']==manifest['id']
    assert focused_index['runs'][0]['archivedResults']==len(manifest['cases'])
    assert 'Focused Gandr optimization run' in (publisher.OUT/'results.gsx').read_text()
    assert 'earlier reference set' not in (publisher.OUT/'results.gsx').read_text()
    shutil.rmtree(newer);publisher.main()
    check('Goose-only runs retain scores with explicit labels without changing the reference matrix')
    expected={(f['frameworkVersionString'],case) for f in manifest['frameworkMetadata'] for case in manifest['cases']}
    case=next((directory/'results').glob('*.json')); before=case.read_text()
    case.unlink(); rejects(lambda:runner.validate_results(directory/'results',expected,manifest['count']));case.write_text(before)
    check('missing cases cannot become a passed comparison')
    data=json.loads(before);data['values']['total']['values'][0]=-1;case.write_text(json.dumps(data))
    rejects(lambda:runner.validate_results(directory/'results',expected,manifest['count']));case.write_text(before)
    check('negative/nonphysical timing samples are rejected')
    data=json.loads(before);data['values']['total']['median']+=100;case.write_text(json.dumps(data))
    rejects(lambda:runner.validate_results(directory/'results',expected,manifest['count']));case.write_text(before)
    check('summary statistics must agree with retained samples')
    case.write_text(before+' ');old_index=(publisher.OUT/'index.json').read_bytes()
    rejects(publisher.main);assert (publisher.OUT/'index.json').read_bytes()==old_index;case.write_text(before)
    check('artifact tampering fails before replacing the published index')
    metadata['artifacts']['../escape.json']={'bytes':0,'sha256':'0'*64};save();rejects(publisher.main)
    del metadata['artifacts']['../escape.json'];save()
    check('artifact paths cannot escape their owned run directory')
    metadata['artifacts']['traces/archived.json']={'bytes':10,'sha256':'0'*64};save();publisher.main()
    assert json.loads((publisher.OUT/'index.json').read_text())['validation']['scope']=='published-data'
    del metadata['artifacts']['traces/archived.json'];save()
    check('separately archived traces are not required or claimed reverified for publication')
    original_hash_entry=metadata['artifacts'].pop('results/'+case.name);save();rejects(publisher.main)
    metadata['artifacts']['results/'+case.name]=original_hash_entry;save()
    check('every displayed raw result retains its original manifest hash')

    primary=publisher.runner.LOCK
    publisher.runner.LOCK={**primary,'frameworks':['keyed/a-different-reference-set']}
    publisher.main();archived=json.loads((publisher.OUT/'index.json').read_text())
    assert archived['runs'][0]['results']==0 and archived['runs'][0]['archivedResults']>0
    assert archived['performance'] is None
    assert len(archived['assets'])>1
    publisher.runner.LOCK=primary
    check('old reference sets retain raw downloads without appearing as primary comparisons')
    metadata['status']='failed';metadata['failures']=['Example incomplete run'];save();publisher.main()
    assert json.loads((publisher.OUT/'index.json').read_text())['runs'][0]['results']==0
    assert json.loads((publisher.OUT/'index.json').read_text())['performance'] is None
    assert 'Example incomplete run' in (publisher.OUT/'results.gsx').read_text()
    check('failed runs stay visible without presenting comparative scores')
    metadata['status']='passed';metadata['mode']='smoke';save();publisher.main()
    assert json.loads((publisher.OUT/'index.json').read_text())['runs'][0]['results']==0
    assert 'no comparative timing JSON' in (publisher.OUT/'results.gsx').read_text()
    check('smoke runs cannot be mislabeled as measured comparisons')

(root/'build/framework-benchmark-checks.json').write_text(json.dumps({'checks':checks,'sampleRun':manifest['id']},indent=2)+'\n')

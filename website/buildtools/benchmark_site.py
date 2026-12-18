#!/usr/bin/env python3
"""Validate stored runs and embed data into GSX-authored result templates."""
from pathlib import Path
import hashlib
import importlib.util
import json
import re

ROOT = Path(__file__).resolve().parents[2]
OUT = ROOT/'build/benchmark-site'
OUT.mkdir(parents=True, exist_ok=True)
spec=importlib.util.spec_from_file_location('benchmark_runner', ROOT/'website/buildtools/benchmark_results.py')
runner=importlib.util.module_from_spec(spec); spec.loader.exec_module(runner)

def changed(path, content):
    if not path.exists() or path.read_text()!=content: path.write_text(content)

def template(name, values, fragments=None):
    content=(ROOT/'website/benchmarks'/name).read_text()
    for name,value in (fragments or {}).items(): content=content.replace('@@'+name+'@@',value)
    for name, value in values.items(): content=content.replace('@@'+name+'@@', json.dumps(str(value), ensure_ascii=False))
    if '@@' in content: raise ValueError('Unfilled benchmark site template')
    return content

def framework_label(meta):
    directory=meta['directory'];versions=meta.get('versions',{})
    if runner.canonical_framework('keyed/'+directory)=='keyed/gandr': return 'Gandr'
    package={'solid-latest':'solid-js','react-latest':'react','vue-latest':'vue','svelte-latest':'svelte'}.get(directory)
    if package:
        return {'solid-latest':'Solid','react-latest':'React','vue-latest':'Vue','svelte-latest':'Svelte'}[directory]+' '+versions[package]
    if directory=='leptos-latest': return 'Leptos '+meta['version']
    return meta['frameworkVersionString']

def duration_ranks(medians):
    """Competition ranks on unrounded medians: 1 is fastest; ties share rank."""
    return [1+sum(other<value for other in medians) for value in medians]

def slowdown_percent(value, fastest):
    # A zero-duration reference cannot define a finite relative slowdown.
    return max(0.0, (value / fastest - 1.0) * 100.0) if fastest > 0 else (0.0 if value == 0 else None)

def performance_matrix(manifest, results, prefix, labels, assets, directory):
    """Select cells from one validated complete run; never merge different runs."""
    by_directory={runner.canonical_framework(f'{meta["type"]}/{meta["directory"]}'):meta for meta in manifest['frameworkMetadata']}
    frameworks=[by_directory[runner.canonical_framework(name)] for name in runner.LOCK['frameworks']]
    by_cell={(row['benchmark'],row['framework']):row for row in results}
    header_cells=[]
    for meta in frameworks:
        label=framework_label(meta)
        name,_,version=label.partition(' ')
        version_html=' <small class="benchmark-version">{'+json.dumps(version)+'}</small>' if version else ''
        header_cells.append(template('PerformanceHeader.gsx.in',{'NAME':name},{'VERSION':version_html}))
        if label=='Gandr':header_cells.append('<th>Gandr rank</th>')
    headers='\n'.join(header_cells)
    rows=[];values=[]
    for case in runner.LOCK['cpuCases']:
        cells=[];record={'case':case,'label':labels[case],'values':[]}
        medians=[by_cell[(case,meta['frameworkVersionString'])]['values']['total']['median'] for meta in frameworks]
        fastest=min(medians);record['fastestMedian']=fastest
        fastest_names=[framework_label(meta).split(' ',1)[0] for meta,median in zip(frameworks,medians) if median==fastest]
        record['fastestFrameworks']=fastest_names
        ranks=duration_ranks(medians)
        for meta,rank in zip(frameworks,ranks):
            data=by_cell[(case,meta['frameworkVersionString'])]; stats=data['values']['total']
            raw=prefix+'results/'+data['file']
            display=f'{stats["median"]:.1f}'
            # Gandr's rank has its own presentation column, not part of the duration.
            percent=slowdown_percent(stats['median'],fastest)
            cells.append(template('PerformanceCell.gsx.in',{'VALUE':display,'RAW':raw}))
            if framework_label(meta)=='Gandr':
                baseline=' / '.join(fastest_names)
                relative=('Tied fastest' if len(fastest_names)>1 else 'Fastest') if stats['median']==fastest else f'n/a vs {baseline} (zero baseline)' if percent is None else f'{percent:.1f}% slower than {baseline}'
                cells.append(template('PerformanceRank.gsx.in',{'RANK':rank,'RELATIVE':relative}))
            record['values'].append({'framework':meta['frameworkVersionString'],'median':stats['median'],
                                     'samples':len(stats['values']),'rank':rank,'slowerThanFastestPercent':percent,'raw':raw})
        rows.append(template('PerformanceRow.gsx.in',{'CASE':labels[case],'CASE_ID':case},{'CELLS':'\n'.join(cells)}))
        values.append(record)
    summary=prefix+'summary.json';assets[summary]=str((directory/'summary.json').relative_to(ROOT))
    html=template('PerformanceRun.gsx.in',{'RUN':manifest['id'],
        'ENVIRONMENT':manifest['browser']['version']+' · '+manifest['launchMode']+' · '+manifest['system']['platform']+' · '+manifest.get('workloadContext','shared development workload'),
        'SAMPLING':f'{manifest["count"]} samples per case, plus 10 extra selection samples per build; standard warmups retained. All {len(frameworks)} builds passed upstream keyed checks.',
        'SUMMARY':summary,'MANIFEST':prefix+'manifest.json','HISTORY':'/benchmarks/history#run-'+manifest['id']},
        {'HEADERS':headers,'ROWS':'\n'.join(rows)})
    public={'id':manifest['id'],'units':'ms','aggregate':'median total duration','gandrRankColumn':True,
            'frameworks':[{'directory':meta['directory'],'name':framework_label(meta),'fullName':meta['frameworkVersionString']} for meta in frameworks],
            'matrix':values,'manifest':prefix+'manifest.json','summary':summary}
    return html,public

def main():
    runs=[]; assets={}; rendered=[];performance=None;performance_html=None
    for directory in sorted((ROOT/'results/framework-benchmark/runs').glob('*'),reverse=True):
        if not re.fullmatch(r'\d{8}T\d{6}Z-[a-f0-9]{8}',directory.name): continue
        path=directory/'manifest.json'
        if not path.is_file(): continue # A live run is not published as a completed run.
        manifest=json.loads(path.read_text())
        if manifest['id']!=directory.name or manifest['status'] not in ('passed','failed'): raise ValueError(f'Invalid run {directory}')
        runner.validate_published_artifacts(directory, manifest['artifacts'])
        prefix='/benchmarks/data/'+directory.name+'/'
        assets[prefix+'manifest.json']=str(path.relative_to(ROOT))
        results=[]
        if manifest['status']=='passed' and manifest['mode']=='cpu':
            expected={(f['frameworkVersionString'],case) for f in manifest['frameworkMetadata'] for case in manifest['cases']}
            results=runner.validate_results(directory/'results',expected,manifest['count'])
            if 'summary.json' not in manifest['artifacts'] or any('results/'+row['file'] not in manifest['artifacts'] for row in results):
                raise ValueError('Published result data is missing its original artifact hash')
            summary=json.loads((directory/'summary.json').read_text())
            if summary!={'schema':1,'results':results}: raise ValueError('Stored summary does not match raw upstream data')
            # Keep a previous performance page's download URL valid after a new
            # run with the same reference group becomes the current matrix.
            if (directory/'summary.json').stat().st_size<=250000:
                assets[prefix+'summary.json']=str((directory/'summary.json').relative_to(ROOT))
        primary={runner.canonical_framework(name) for name in manifest.get('frameworks',[])}=={runner.canonical_framework(name) for name in runner.LOCK['frameworks']}
        rows=[]
        labels={'01_run1k':'Create 1k','02_replace1k':'Replace 1k','03_update10th1k_x16':'Update 10th',
                '04_select1k':'Select row','05_swap1k':'Swap rows','06_remove-one-1k':'Remove row',
                '07_create10k':'Create 10k','08_create1k-after1k_x2':'Append 1k','09_clear1k_x8':'Clear 1k'}
        names={f['frameworkVersionString']:framework_label(f) for f in manifest.get('frameworkMetadata',[])}
        for data in sorted(results,key=lambda row:(row['benchmark'],row['framework'])):
            stats=data['values']['total']; href=prefix+'results/'+data['file']
            assets[href]=str((directory/'results'/data['file']).relative_to(ROOT))
            if not primary: continue
            rows.append(template('Case.gsx.in',{'CASE':labels.get(data['benchmark'],data['benchmark']), 'CASE_ID':data['benchmark'],
                'FRAMEWORK':names.get(data['framework'],data['framework']), 'FRAMEWORK_ID':data['framework'],
                'MEDIAN':f'{stats["median"]:.2f}','MEAN':f'{stats["mean"]:.2f}','STDDEV':f'{stats["stddev"]:.2f}',
                'SAMPLES':len(stats['values']),'RAW':href}))
        build=manifest.get('build',{}).get('assets',{}).get('app.wasm',{})
        cpu=next((line.split(':',1)[1].strip() for line in manifest['system']['cpuInfo'].splitlines() if line.startswith('model name')), 'CPU recorded in manifest')
        notes=' '.join([*manifest.get('warnings',[]),*manifest.get('failures',[])])
        if results and not primary:
            notes+=(' Archived build-to-build experiment; renderer snapshots and raw measurements are retained.' if manifest.get('comparisonBuilds')
                    else ' Focused Gandr optimization run; reference measurements were not rerun. The complete comparison matrix remains separate.' if manifest.get('runScope')=='goose-only'
                    else ' Archived comparison with an earlier reference set. Its measurements and original build details remain available.')
        elif not rows: notes+=' No comparative timing samples published for this run.'
        archive=''
        if results and not primary and (directory/'summary.json').stat().st_size<=250000:
            summary_url=prefix+'summary.json';assets[summary_url]=str((directory/'summary.json').relative_to(ROOT))
            archive=template('Archive.gsx.in',{'RAW_SUMMARY':summary_url})
        if primary and results and performance is None and set(manifest['cases'])==set(runner.LOCK['cpuCases']):
            performance_html,performance=performance_matrix(manifest,results,prefix,labels,assets,directory)
        methodology=(f'Upstream {manifest["upstreamRevision"][:12]}. {manifest["count"]} requested repetitions; upstream warmups, throttling and extra select-row samples retained. Driver: {manifest["runner"]}.'
            if manifest['mode']=='cpu' else f'Upstream {manifest["upstreamRevision"][:12]} smoke mode: one execution per selected case, standard warmups retained, no comparative timing JSON. Driver: {manifest["runner"]}.')
        run=template('Run.gsx.in',{'ANCHOR':'run-'+directory.name,'ID':directory.name,
            'STATUS':f'{manifest["status"].upper()} · {manifest["mode"]} · {manifest["launchMode"]}',
            'ENVIRONMENT':manifest['browser']['version']+' · '+cpu,
            'METHODOLOGY':methodology,
            'DELIVERY':f'Gandr Wasm: {build.get("bytes","unknown")} bytes; {build.get("gzipBytes","unknown")} bytes gzip (supplemental build size).',
            'MANIFEST':prefix+'manifest.json','NOTES':notes}, {'TABLE':template('Table.gsx.in',{}, {'ROWS':'\n'.join(rows)}) if rows else '', 'ARCHIVE':archive})
        rendered.append(run)
        runs.append({'id':directory.name,'status':manifest['status'],'mode':manifest['mode'],'manifest':prefix+'manifest.json','results':len(rows),'archivedResults':len(results) if not primary else 0})
    if not rendered: rendered=['<p>No completed benchmark runs yet. The runner preserves failed and successful attempts here.</p>']
    # Keep the generated history navigable as the archive grows. Each static
    # document is deliberately bounded to eight runs, while every run and raw
    # artifact remains published.
    page_size = 8
    pages = []
    page_count = max(1, (len(rendered) + page_size - 1) // page_size)
    for offset in range(0, len(rendered), page_size):
        number = offset // page_size + 1
        links = []
        for target in range(1, page_count + 1):
            links.append(f'<a class="benchmark-history-page-link" href="/benchmarks/history/page/{target}">Page {target}</a>')
        body = '\n'.join(rendered[offset:offset + page_size])
        pages.append(
            f'<section class="benchmark-history-page" id="history-page-{number}">\n'
            f'    <h2>History page {number} of {page_count}</h2>\n'
            f'    <nav class="benchmark-history-pages" aria-label="Benchmark history pages">'
            + ' '.join(links) + '</nav>\n' + body + '\n</section>'
        )
    if not pages:
        pages.append('<section class="benchmark-history-page" id="history-page-1"><h2>History page 1 of 1</h2><p>No completed benchmark runs yet.</p></section>')
    # The existing history route is the canonical authored source.  Emit
    # independent GSX sources by replacing its results component for each page;
    # the site build compiles these sources into `/benchmarks/history/page/N`.
    first_page = pages[0]
    source=(ROOT/'website/benchmarks/Results.gsx.in').read_text().replace('@@RUNS@@',first_page)
    page_template = (ROOT/'website/routes/benchmarks/history.gsx').read_text()
    history_dir = OUT/'history'
    history_dir.mkdir(parents=True, exist_ok=True)
    for index, page in enumerate(pages, 1):
        page_source = page_template.replace('<BenchmarkResults />', page)
        changed(history_dir/f'page-{index}.gsx', page_source)
    changed(OUT/'results.gsx',source)
    changed(OUT/'performance.gsx',template('Performance.gsx.in',{},
        {'BODY':performance_html or template('PerformanceEmpty.gsx.in',{})}))
    history_pages = []
    for offset in range(0, len(runs), page_size):
        number = offset // page_size + 1
        history_pages.append({
            'number': number,
            'anchor': f'/benchmarks/history/page/{number}',
            'url': f'/benchmarks/history/page/{number}',
            'runs': [run['id'] for run in runs[offset:offset + page_size]],
            'source': f'build/benchmark-site/history/page-{number}.gsx',
            'path': f'/benchmarks/history/page/{number}',
        })
    if not history_pages:
        history_pages.append({'number': 1, 'anchor': '/benchmarks/history#history-page-1', 'runs': []})
    changed(OUT/'index.json',json.dumps({'schema':1,'runs':runs,'historyPages':history_pages,
        'historyPageSize':page_size,'assets':assets,'performance':performance,
        'validation':{'scope':'published-data','fullRunArtifacts':'separate-archives'}},indent=2)+'\n')
    # Only exact generated URLs are served; request paths never become filesystem paths.
    module=['namespace benchmark_assets;\nimport std;\nimport os;\nfn read(path: const u8[:], out: u8[>..]&) -> bool {']
    for url,filename in sorted(assets.items()):
        if (ROOT/filename).stat().st_size>250000: raise ValueError('Published artifact exceeds bounded native response size')
        module.append(f'    if path == {json.dumps(url)} {{ return read_file({json.dumps(filename)},out); }}')
    module.append('    return false;\n}\n')
    changed(OUT/'benchmark_assets.goose','\n'.join(module))
    print(f'Benchmark site: {len(runs)} completed runs, {len(assets)} exact artifact URLs')

if __name__=='__main__': main()

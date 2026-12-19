"""Publish compact, validated local SSR/HTTP evidence independently of browser scores."""
from pathlib import Path
import hashlib,json,math,re,statistics
IDS=['gandr','go-html-template','react']

def same(actual,expected):
    if not isinstance(actual,(int,float)) or not math.isfinite(actual) or not math.isclose(actual,expected,rel_tol=1e-9,abs_tol=1e-9):
        raise ValueError('Server benchmark statistic disagrees with retained process/phase data')

def load(root):
    directories=sorted((root/'results/server-benchmark/runs').glob('*'),reverse=True)
    if not directories:return None
    directory=directories[0]
    if not re.fullmatch(r'\d{8}T\d{6}Z-[a-f0-9]{8}',directory.name):raise ValueError('Invalid server benchmark run ID')
    manifest=json.loads((directory/'manifest.json').read_text())
    names={'summary.json','rendering.json','http.json','process-summaries.json','admission.json'}
    if manifest.get('schema')!=1 or manifest.get('status')!='passed' or manifest.get('id')!=directory.name or set(manifest.get('artifacts',{}))!=names:
        raise ValueError('Incomplete server benchmark publication inventory')
    values={}
    for name in names:
        path=directory/name;entry=manifest['artifacts'][name];raw=path.read_bytes()
        if len(raw)!=entry['bytes'] or hashlib.sha256(raw).hexdigest()!=entry['sha256']:raise ValueError('Changed server benchmark evidence: '+name)
        values[name]=json.loads(raw)
    summary=values['summary.json'];ssr=values['rendering.json'];http=values['http.json'];processes=values['process-summaries.json'];proof=values['admission.json']
    if summary['id']!=directory.name or ssr['status']!='pass' or ssr['capture_kind']!='engineering' or http['status']!='pass' or http['captureKind']!='engineering':raise ValueError('Server benchmarks require two passed local engineering captures')
    if summary['workload']!='cards' or summary['cardinality']!=32 or [r['id'] for r in summary['rows']]!=IDS:raise ValueError('Unexpected server benchmark scope')
    if len(processes)!=9 or len(proof['checks'])!=8 or {e['id'] for e in http['engines']}!=set(IDS):raise ValueError('Missing renderer/process/admission evidence')
    if {r['id'] for r in ssr['renderers']}!=set(IDS) or [w['id'] for w in ssr['workloads']]!=['cards']:raise ValueError('Unexpected rendering capture roster')
    for row in summary['rows']:
        id=row['id'];cell=ssr['measurements'][id]['cards'];group=[p for p in processes if p['framework_id']==id]
        if len(group)!=3 or {p['repeat'] for p in group}!={0,1,2}:raise ValueError('Incomplete SSR process rotations')
        if any(p['iterations']!=2000 or p['warmup']!=200 or p['workload']!='cards' or p['workload_cardinality']!=32 for p in group):raise ValueError('Incorrect SSR workload/sample budget')
        same(row['ssrMedianUs'],statistics.median(p['p50_us'] for p in group));same(row['ssrMedianUs'],cell['p50_us'])
        same(row['ssrP95Us'],statistics.median(p['p95_us'] for p in group));same(row['responseBytes'],cell['output_bytes'])
        if ssr['parity'][id]['cards']['status']!='pass':raise ValueError('Renderer admission did not pass')
        if id=='gandr':
            for p in group:
                samples=p['samples_us']
                if len(samples)!=2000 or not all(isinstance(x,(float,int)) and math.isfinite(x) and x>=0 for x in samples):raise ValueError('Invalid Gandr render observations')
                same(p['p50_us'],statistics.median(samples));same(p['mean_us'],statistics.mean(samples))
        h=next(e for e in http['engines'] if e['id']==id)['workloads']['cards']
        phases=h['phases']
        if len(phases)!=6 or {(p['mode'],p['repeat']) for p in phases}!={(k,n) for k in ['closed','open'] for n in [1,2,3]}:raise ValueError('Incomplete HTTP phase rotations')
        if not h['parity']['byteIdenticalToCanonicalDump'] or h['parity']['sha256']!=h['canonicalDump']['sha256']:raise ValueError('HTTP response mismatch')
        for p in phases:
            if p['errorCount']!=0 or p['loadGeneratorValid'] is not True or p['durationSeconds']!=5:raise ValueError('Invalid HTTP phase')
            same(p['completionThroughputRps'],p['steadyStateCompletedResponses']/5)
        closed=[p for p in phases if p['mode']=='closed'];opened=[p for p in phases if p['mode']=='open']
        same(row['httpRequestsPerSecond'],statistics.median(p['completionThroughputRps'] for p in closed))
        same(row['httpCpuMsPerResponse'],statistics.median(p['cpu']['cpuMsPerSuccessfulRequest'] for p in closed))
        same(row['httpFixedRateP50Ms'],statistics.median(p['latencyMs']['scheduledComplete']['p50'] for p in opened))
        same(row['httpFixedRateP99Ms'],statistics.median(p['latencyMs']['scheduledComplete']['p99'] for p in opened))
    return directory,summary

def publish(root,assets,template):
    loaded=load(root)
    if loaded is None:return '',None
    directory,summary=loaded;prefix='/benchmarks/server-data/'+directory.name+'/'
    for path in directory.glob('*.json'):
        if path.stat().st_size>250000:raise ValueError('Server benchmark evidence exceeds native download bound')
        assets[prefix+path.name]=path.relative_to(root).as_posix()
    ssr=[];http=[]
    for row in summary['rows']:
        ssr.append(template('ServerRenderRow.gsx.in',{'NAME':row['label'],'VERSION':row['ssrVersion'],'MEDIAN':f"{row['ssrMedianUs']:.1f}",'P95':f"{row['ssrP95Us']:.1f}",'BYTES':f"{row['responseBytes']:,}"}))
        http.append(template('ServerHttpRow.gsx.in',{'NAME':row['label'],'RUNTIME':row['httpRuntime'],'RPS':f"{row['httpRequestsPerSecond']:,.0f}",'CPU':f"{row['httpCpuMsPerResponse']:.3f}",'P50':f"{row['httpFixedRateP50Ms']:.2f}",'P99':f"{row['httpFixedRateP99Ms']:.2f}"}))
    html=template('ServerPerformance.gsx.in',{'ID':summary['id'],'SUMMARY':prefix+'summary.json','RENDERING':prefix+'rendering.json','HTTP':prefix+'http.json','MANIFEST':prefix+'manifest.json','ADMISSION':prefix+'admission.json'}, {'SSR_ROWS':'\n'.join(ssr),'HTTP_ROWS':'\n'.join(http)})
    return html,summary

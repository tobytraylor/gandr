"""Validate saved benchmark data; no runner, compiler or upstream checkout."""
from pathlib import Path
import hashlib,json,math,re,statistics
ROOT=Path(__file__).resolve().parents[2]
LOCK=json.loads((ROOT/'website/benchmarks/comparison-policy.json').read_text())
def canonical_framework(name):return LOCK.get('historicalFrameworkAliases',{}).get(name,name)
def sha(path):return hashlib.sha256(Path(path).read_bytes()).hexdigest()

def validate_results(directory, expected, count):
    """A zero exit status is insufficient: require every expected framework/case."""
    if not expected or count<2: raise ValueError('CPU comparison requires a nonempty expected matrix and at least two samples')
    found = {}
    for path in sorted(directory.glob('*.json')):
        data = json.loads(path.read_text())
        identity = (data['framework'], data['benchmark'])
        if identity not in expected or identity in found or data['type'] != 'cpu' or data['keyed'] is not True:
            raise ValueError(f'Unexpected/duplicate result {path.name}')
        for metric in ('total', 'script', 'paint'):
            stats = data['values'][metric]
            values = stats['values']
            # Upstream intentionally records ten extra select-row samples.
            minimum = count + (10 if data['benchmark']=='04_select1k' else 0)
            if len(values) != minimum or not all(isinstance(x,(int,float)) and math.isfinite(x) and x>=0 for x in values):
                raise ValueError(f'Invalid samples in {path.name}/{metric}')
            if not all(math.isfinite(stats[k]) and stats[k]>=0 for k in ('min','max','median','mean','stddev')):
                raise ValueError(f'Invalid statistics in {path.name}/{metric}')
            recomputed={'min':min(values),'max':max(values),'median':statistics.median(values),
                        'mean':statistics.mean(values),'stddev':statistics.stdev(values)}
            if not all(math.isclose(stats[key],value,rel_tol=1e-9,abs_tol=1e-9) for key,value in recomputed.items()):
                raise ValueError(f'Statistics disagree with raw samples in {path.name}/{metric}')
        found[identity] = {'file': path.name, **data}
    missing = expected-set(found)
    if missing:
        raise ValueError(f'Missing expected results: {sorted(missing)}')
    return list(found.values())


def validate_published_artifacts(directory, artifacts):
    """Verify published JSON; full recordings remain in external immutable archives.

    Every original manifest entry is still checked for safe paths and well-formed
    metadata. Only raw result data and the summary are required locally. This is
    not a replay or full-archive verification claim.
    """
    if not isinstance(artifacts, dict):
        raise ValueError('Invalid run artifact inventory')
    for name, info in artifacts.items():
        if not isinstance(name, str):
            raise ValueError('Invalid artifact path')
        relative = Path(name)
        if relative.is_absolute() or '..' in relative.parts or '\\' in name or relative.as_posix() != name:
            raise ValueError('Unsafe run artifact path: ' + name)
        if not isinstance(info, dict) or type(info.get('bytes')) is not int or info['bytes'] < 0 or not isinstance(info.get('sha256'), str) or not re.fullmatch(r'[0-9a-f]{64}', info['sha256']):
            raise ValueError('Invalid run artifact metadata: ' + name)
        if name != 'summary.json' and not name.startswith('results/'):
            continue
        file = directory / relative
        if not file.resolve().is_relative_to(directory.resolve()) or not file.is_file() or file.stat().st_size != info['bytes'] or sha(file) != info['sha256']:
            raise ValueError('Changed/missing published artifact: ' + str(file))

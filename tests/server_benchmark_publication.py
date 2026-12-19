"""Check compact server evidence without running workloads or changing archives."""
from pathlib import Path
import hashlib
import importlib.util
import json
import shutil
import tempfile

ROOT = Path(__file__).resolve().parents[1]
spec = importlib.util.spec_from_file_location('server_data', ROOT/'website/buildtools/server_results.py')
publisher = importlib.util.module_from_spec(spec)
spec.loader.exec_module(publisher)
directory, summary = publisher.load(ROOT)
checks = ['published metrics agree with retained process and HTTP phase data']

with tempfile.TemporaryDirectory(prefix='gandr-server-publication-') as name:
    fixture = Path(name)
    target = fixture/directory.relative_to(ROOT)
    shutil.copytree(directory, target)
    path = target/'summary.json'
    data = json.loads(path.read_text())
    data['rows'][0]['ssrMedianUs'] += 1
    path.write_text(json.dumps(data))
    manifest_path = target/'manifest.json'
    manifest = json.loads(manifest_path.read_text())
    manifest['artifacts']['summary.json'] = {
        'bytes': path.stat().st_size,
        'sha256': hashlib.sha256(path.read_bytes()).hexdigest(),
    }
    manifest_path.write_text(json.dumps(manifest))
    try:
        publisher.load(fixture)
    except ValueError:
        checks.append('rehashed but incorrect displayed metric rejected')
    else:
        raise AssertionError('accepted changed metric')
    path = target/'http.json'
    path.write_text(path.read_text()+' ')
    try:
        publisher.load(fixture)
    except ValueError:
        checks.append('modified raw evidence rejected')
    else:
        raise AssertionError('accepted changed evidence')

(ROOT/'build/server-benchmark-publication-checks.json').write_text(json.dumps({
    'run': summary['id'], 'checks': checks, 'workloadTimingsRun': False,
}, indent=2)+'\n')
print(f'{len(checks)} compact server-publication checks passed')

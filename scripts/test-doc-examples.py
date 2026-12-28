#!/usr/bin/env python3
"""Process capability for the Goose documentation checker; no extraction/verdict rules."""
from pathlib import Path
import argparse
import hashlib
import json
import os
import signal
import subprocess
import tempfile
import time

ROOT = Path(__file__).resolve().parents[1]
parser = argparse.ArgumentParser(description=__doc__)
parser.add_argument('--registry', default='docs/examples.json')
parser.add_argument('--out')
parser.add_argument('--timeout', type=float, default=30)
parser.add_argument('--report', default='build/documentation-examples.json')
parser.add_argument('--site-output', help='Publish verified Goose-generated display components here')
args = parser.parse_args()
if not 0 < args.timeout <= 300:
    parser.error('--timeout must be positive and at most 300 seconds')
out = Path(args.out).resolve() if args.out else Path(tempfile.mkdtemp(prefix='doc-examples-', dir=ROOT/'build'))
out.mkdir(parents=True, exist_ok=True)
if any(out.iterdir()):
    parser.error('--out must be empty; existing attempts are preserved')
tool = Path(os.environ.get('GANDR_DOC_TOOL', str(ROOT/'scripts/gsdoc')))
subprocess.run([str(tool), 'extract', str(Path(args.registry).resolve()), str(out)], cwd=ROOT, check=True)
plan_file = out/'plan.json'
plan_bytes = plan_file.read_bytes()
plan = json.loads(plan_bytes)

def observe(kind, command, directory):
    """Capture a process, with a deadline and bounded files, including failed attempts."""
    stdout_file, stderr_file = directory/f'{kind}.stdout', directory/f'{kind}.stderr'
    status = 'exited'
    code = -1
    with stdout_file.open('wb') as stdout, stderr_file.open('wb') as stderr:
        started = time.monotonic()
        try:
            child = subprocess.Popen(command, cwd=ROOT, stdin=subprocess.DEVNULL,
                                     stdout=stdout, stderr=stderr, start_new_session=True)
            while child.poll() is None:
                if time.monotonic()-started > args.timeout:
                    status = 'timeout'
                elif max(stdout_file.stat().st_size, stderr_file.stat().st_size) > 1024*1024:
                    status = 'output-limit'
                if status != 'exited':
                    os.killpg(child.pid, signal.SIGKILL)
                    break
                time.sleep(.01)
            code = child.wait()
            # A child may exit before the poll notices its final output size.
            if max(stdout_file.stat().st_size, stderr_file.stat().st_size) > 1024*1024:
                status = 'output-limit'
        except OSError as error:
            status = 'spawn-failed'
            stderr.write(str(error).encode())
    try:
        with stdout_file.open('rb') as stream:
            stdout = stream.read(1024*1024).decode('utf-8')
        with stderr_file.open('rb') as stream:
            stderr = stream.read(1024*1024).decode('utf-8')
    except UnicodeDecodeError:
        status, stdout, stderr = 'invalid-output', '', 'Process output is not UTF-8'
    return {'kind': kind, 'command': list(map(str, command)), 'status': status,
            'code': code, 'stdout': stdout, 'stderr': stderr}

observations = {'version': 1, 'planSha256': hashlib.sha256(plan_bytes).hexdigest(), 'cases': []}
for case in plan['cases']:
    directory = Path(case['directory'])
    steps = []
    for request in case['commands']:
        observation = observe(request['kind'], request['argv'], directory)
        steps.append(observation)
        if observation['status'] != 'exited' or observation['code'] != 0:
            break
    observations['cases'].append({'id': case['id'], 'steps': steps})
observation_file = out/'observations.json'
observation_file.write_text(json.dumps(observations, indent=2)+'\n')
result = subprocess.run([str(tool), 'verify', str(plan_file), str(observation_file)], cwd=ROOT)
report = Path(str(plan_file)+'.report.json')
if report.exists():
    saved = json.loads(report.read_text())
    saved.update(plan=str(plan_file), observations=str(observation_file),
                 note='Selected-source coverage; native runs and GSX native/Wasm builds, not browser UI assertions.')
    target = ROOT/args.report
    target.parent.mkdir(parents=True, exist_ok=True)
    target.write_text(json.dumps(saved, indent=2)+'\n')
if result.returncode == 0 and args.site_output:
    target = ROOT/args.site_output
    target.parent.mkdir(parents=True, exist_ok=True)
    data = (out/'snippets.gsx').read_bytes()
    if not target.exists() or target.read_bytes() != data:
        temporary = target.with_suffix(target.suffix+'.tmp')
        temporary.write_bytes(data)
        os.replace(temporary, target)
    previews = {}
    preview_dir = target.parent/'previews'
    for case in plan['cases']:
        if not case.get('preview'):
            continue
        original = ROOT/case['file']
        if hashlib.sha256(original.read_bytes()).hexdigest() != case['sourceSha256']:
            raise ValueError('Documentation changed before preview publication: '+case['file'])
        data_preview = (Path(case['directory'])/'preview.gsx').read_bytes()
        preview_dir.mkdir(parents=True, exist_ok=True)
        destination = preview_dir/(case['id']+'.gsx')
        if not destination.exists() or destination.read_bytes() != data_preview:
            temporary_preview = destination.with_suffix('.gsx.tmp')
            temporary_preview.write_bytes(data_preview)
            os.replace(temporary_preview, destination)
        assets = {}
        for key, name in [('body', 'preview.html'), ('state', 'preview.bin'), ('wasm', 'client.wasm')]:
            data_asset = (Path(case['directory'])/name).read_bytes()
            path_asset = target.parent/'preview-assets'/case['id']/name
            path_asset.parent.mkdir(parents=True, exist_ok=True)
            if not path_asset.exists() or path_asset.read_bytes() != data_asset:
                path_asset.write_bytes(data_asset)
            assets[key] = {'file': path_asset.relative_to(ROOT).as_posix(),
                           'bytes': len(data_asset), 'sha256': hashlib.sha256(data_asset).hexdigest()}
        previews[case['id']] = {'file': str(destination), 'sha256': hashlib.sha256(data_preview).hexdigest(),
                                'source': case['file'], 'sourceSha256': case['sourceSha256'], 'assets': assets}
    if preview_dir.is_dir():
        for previous in preview_dir.glob('*.gsx'):
            if previous.stem not in previews:
                if not previous.read_bytes().startswith(b'// Generated from a verified Markdown fence.'):
                    raise ValueError('Refusing to remove an unknown documentation preview: '+str(previous))
                previous.unlink()
    publication = target.with_suffix('.json')
    publication.write_text(json.dumps({'version': 1, 'plan': str(plan_file),
        'planSha256': hashlib.sha256(plan_bytes).hexdigest(), 'report': str(report),
        'displaySha256': hashlib.sha256(data).hexdigest(),
        'registry': plan['config'], 'registrySha256': plan['configSha256'],
        'previews': previews,
        'sources': {c['id']: {'file': c['file'], 'sha256': c['sourceSha256']}
                    for c in plan['cases']}}, indent=2)+'\n')
raise SystemExit(result.returncode)

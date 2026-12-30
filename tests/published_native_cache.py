#!/usr/bin/env python3
"""Two-route watch reuse, with checksum rejection before loading carried code."""
from pathlib import Path
import hashlib
import json
import os
import signal
import socket
import subprocess
import tempfile
import time
import urllib.request
import urllib.error

ROOT = Path(__file__).resolve().parents[1]
OUT = ROOT / 'build/published-native-cache'
OUT.mkdir(exist_ok=True)
ORIGIN = 'http://127.0.0.1:5590'


def get(path):
    with urllib.request.urlopen(ORIGIN + path, timeout=3) as response:
        return response.read().decode()


def until(check):
    deadline = time.monotonic() + 50
    while time.monotonic() < deadline:
        try:
            if check():
                return
        except OSError:
            pass
        time.sleep(.1)
    raise AssertionError('watch update timed out; see ' + str(OUT / 'watch.log'))


with socket.socket() as probe:
    assert probe.connect_ex(('127.0.0.1', 5590)) != 0, '5590 is already owned'

with tempfile.TemporaryDirectory(prefix='published-native-', dir=ROOT / 'build') as temporary:
    project = Path(temporary)
    (project / 'routes').mkdir()
    (project / 'build.goose').write_text('import std; import os; fn main() { assert(write_file_atomic("build/gandr/build-selection", "profile=filesystem-site\\nroutes=routes\\nshared=components.gsx\\n")); }\n')
    (project / 'components.gsx').write_text('// No shared components needed.\n')
    first = project / 'routes/index.gsx'
    first.write_text('fn Page() { return <h1>FIRST ROUTE</h1>; }\n')
    (project / 'routes/other.gsx').write_text('fn Page() { return <h1>SECOND ROUTE</h1>; }\n')
    env = os.environ | {'GANDR_DEV_PORT': '5590'}
    with (OUT / 'watch.log').open('w') as log:
        process = subprocess.Popen([str(ROOT / 'scripts/gandr'), 'dev', '--watch', str(project)], cwd=project, env=env, stdout=log, stderr=subprocess.STDOUT, start_new_session=True)
        try:
            until(lambda: 'FIRST ROUTE' in get('/'))
            out = project / 'build/gandr'
            plan = json.loads((out / 'plan.json').read_text())
            module = next(row['module'] for row in plan['routes'] if row['path'] == '/other')
            metadata = out / module / 'native-module.json'
            before = json.loads(metadata.read_text())
            library = Path(before['library'])
            body = library.read_bytes()
            stamp = library.stat().st_mtime_ns
            first.write_text('fn Page() { return <h1>EDITED ROUTE</h1>; }\n')
            until(lambda: 'EDITED ROUTE' in get('/'))
            assert library.stat().st_mtime_ns == stamp
            assert json.loads(metadata.read_text()) == before
            assert 'native publication-reused 1' in (OUT / 'watch.log').read_text()
            # A carried identity remains tied to its original checksum. The
            # dispatcher rejects modified bytes before entering that runtime.
            with library.open('ab') as stream:
                stream.write(b'checksum-mismatch')
            first.write_text('fn Page() { return <h1>ANOTHER EDIT</h1>; }\n')
            until(lambda: 'ANOTHER EDIT' in get('/'))
            assert json.loads(metadata.read_text()) == before
            try:
                get('/other')
                raise AssertionError('corrupted native module was served')
            except urllib.error.HTTPError as error:
                assert error.code == 500
                assert b'resource initialization failed' in error.read()
            with library.open('r+b') as stream:
                stream.truncate(len(body))
            assert hashlib.sha256(library.read_bytes()).hexdigest() == before['sha256']
            assert 'SECOND ROUTE' in get('/other')
            (OUT / 'checks.json').write_text(json.dumps({'checks': ['unchanged published library retained through a page edit', 'carried checksum rejects modified bytes before load; restored bytes load'], 'fullSuiteRun': False}, indent=2) + '\n')
        finally:
            os.killpg(process.pid, signal.SIGTERM)
            try:
                process.wait(timeout=10)
            except subprocess.TimeoutExpired:
                os.killpg(process.pid, signal.SIGKILL)
                process.wait()

print('PASS published native reuse and checksum-before-load')

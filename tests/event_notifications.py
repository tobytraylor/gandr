#!/usr/bin/env python3
"""Actual native directory notifications + contributor quiet-window integration."""
import json
import os
from pathlib import Path
import select
import subprocess
import sys
import tempfile
import time

ROOT = Path(__file__).resolve().parents[1]
OUT = ROOT / 'build/event-notifications'
OUT.mkdir(parents=True, exist_ok=True)
TOOL = Path(os.environ.get('GANDR_NOTIFICATION_TOOL', ROOT / 'build/gandr'))
if 'GANDR_NOTIFICATION_TOOL' not in os.environ:
    subprocess.run([str(ROOT / 'scripts/gandr'), '--help'], cwd=ROOT,
                   check=True, stdout=subprocess.DEVNULL)
checks = []


def receive(process, token, timeout=5):
    data = b''
    deadline = time.monotonic() + timeout
    while time.monotonic() < deadline:
        ready, _, _ = select.select([process.stdout], [], [], max(0, deadline-time.monotonic()))
        if ready:
            chunk = os.read(process.stdout.fileno(), 65536)
            assert chunk, (process.poll(), data)
            data += chunk
            if token in data:
                return data
    raise AssertionError(('notification timeout', token, data))


with tempfile.TemporaryDirectory(dir=OUT) as temporary:
    root = Path(temporary)
    directories = [root / f'directory-{n}' for n in range(300)]
    for path in directories:
        path.mkdir()
    listing = root / 'directories.txt'
    listing.write_text('\n'.join(map(str, directories))+'\n')
    process = subprocess.Popen([str(TOOL), '--notify-directories', str(listing)], stdout=subprocess.PIPE)
    try:
        assert b'detection=notifications' in receive(process, b'ready\n')
        assert not select.select([process.stdout], [], [], .1)[0]
        checks.append('300 directories use notifications and idle produces no events')
        target = directories[-1] / 'App.gsx'
        temporary_file = target.with_suffix('.tmp')
        temporary_file.write_text('first')
        temporary_file.replace(target)
        receive(process, b'changed\n')
        checks.append('atomic-save rename wakes the native capability')
        # Existing library reports directory loss explicitly; caller rescans.
        directories[0].rmdir()
        receive(process, b'rescan\n')
        checks.append('removed watched directory requests recovery scan')
    finally:
        process.terminate()
        process.wait(timeout=5)
        process.stdout.close()
    process = subprocess.Popen([str(TOOL), '--notify-directories', str(listing)],
                               stdout=subprocess.PIPE, env=os.environ | {'GANDR_WATCH_BACKEND': 'poll'})
    try:
        assert b'detection=polling' in receive(process, b'poll\n')
        receive(process, b'rescan\n')
        checks.append('explicit polling fallback requests scans')
    finally:
        process.terminate()
        process.wait(timeout=5)
        process.stdout.close()

    sys.path.insert(0, str(ROOT / 'website'))
    from buildtools.notifications import Changes
    os.environ['GANDR_NOTIFICATION_TOOL'] = str(TOOL)
    changes = Changes(root, root)
    try:
        changes.update({'App.gsx': target})
        assert changes.wait(5)  # Ready handshake is a harmless wakeup.
        changes.settle()
        target.write_text('changed again')
        assert changes.wait(5)
        started = time.monotonic()
        changes.settle()
        assert time.monotonic() - started >= .020
        checks.append('website producer uses native notifications and 25ms quiet window')
    finally:
        changes.close()

(OUT / 'report.json').write_text(json.dumps({'passed': True, 'checks': checks,
    'listenersStarted': False, 'fullSuiteRun': False}, indent=2)+'\n')
print('PASS', len(checks), 'filesystem notification checks')

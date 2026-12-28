#!/usr/bin/env python3
"""Focused B333 real HTTP/shared runtime/old-new stream proof on reserved5590."""
from concurrent.futures import ThreadPoolExecutor
import argparse
import hashlib
import http.client
import json
import os
from pathlib import Path
import re
import shutil
import signal
import socket
import subprocess
import sys
import time

ROOT = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(ROOT / 'scripts/profiling'))
from native_modules import build_route, digest, run, atomic, GOOSE, HOST


def get(path, expected=200):
    conn = http.client.HTTPConnection('127.0.0.1', 5590, timeout=12)
    try:
        conn.request('GET', path); response = conn.getresponse(); body = response.read()
        assert response.status == expected, (path, response.status, body)
        return body
    finally:
        conn.close()


def memory(pid):
    # Observed process snapshots, not isolated or allocation-specific measurements.
    return {line.split(':', 1)[0]: line.split(':', 1)[1].strip()
            for line in Path(f'/proc/{pid}/status').read_text().splitlines()
            if line.startswith(('VmRSS:', 'VmSize:', 'Threads:'))}


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--output', type=Path, default=ROOT / 'build/native-route-modules' / time.strftime('%Y%m%dT%H%M%SZ', time.gmtime()))
    args = parser.parse_args(); output = args.output.resolve(); output.mkdir(parents=True, exist_ok=False)
    sources = output / 'sources'; sources.mkdir()
    logs = output / 'logs'; logs.mkdir()
    for name in ['a', 'b']:
        shutil.copyfile(ROOT / f'tests/fixtures/development-modules/{name}.gsx', sources / f'{name}.gsx')
    report = {'format': 1, 'passed': False, 'checks': [], 'builds': [], 'memory': {},
              'scope': 'Linux-x64 isolated two-route proof, not SDK integration',
              'quietMachine': False, 'resultsWrites': False, 'websiteUpdated': False}
    tracked = [HOST, ROOT / 'packages/server/development/modules/loader.c',
               ROOT / 'packages/server/development/modules/module.goose.in',
               ROOT / 'packages/server/development/modules/host.build',
               ROOT / 'packages/server/transport.c', ROOT / 'packages/runtime/tasks/async_tasks.goose',
               ROOT / 'tests/fixtures/development-modules/a.gsx', ROOT / 'tests/fixtures/development-modules/b.gsx',
               Path(__file__), ROOT / 'tests/native_route_modules.mjs', ROOT / 'scripts/profiling/native_modules.py']
    report['sourceHashes'] = {str(p.relative_to(ROOT)): digest(p) for p in tracked}
    host = None; log = None; pending = None
    def check(name):
        report['checks'].append(name); print('PASS', name, flush=True)
    def candidate(route):
        built = build_route(output, sources, route); report['builds'].append(built); return Path(built['directory'])
    def wasm_proof(directory, html, number, multiple, label):
        html_file = output / f'{label}.html'; html_file.write_bytes(html)
        meta = json.loads((directory / 'metadata.json').read_text())
        wasm = get('/_modules/' + meta['identity'])
        assert hashlib.sha256(wasm).hexdigest() == meta['artifacts']['client.wasm']
        path = output / f'{label}.wasm'; path.write_bytes(wasm)
        run(['node', ROOT / 'tests/native_route_modules.mjs', path, html_file, str(number), str(multiple)], logs / f'{label}-wasm.log')
    try:
        # Fail if someone owns the proof port. Never stop another listener.
        with socket.socket() as probe:
            assert probe.connect_ex(('127.0.0.1', 5590)) != 0, '5590 already owned'
        report['hostBuildSeconds'] = run([GOOSE, 'build', '--debug', '-o', output / 'host', HOST], logs / 'host-build.log')
        first = candidate('a'); second = candidate('b')
        pointer_mtime = (output / 'b.current').stat().st_mtime_ns
        reused = candidate('b')
        assert (output / 'b.current').stat().st_mtime_ns == pointer_mtime
        assert reused == second and report['builds'][-1]['built'] is False
        check('unchanged route build reuses checksum-validated artifacts')
        unchanged = {str(p): [digest(p), p.stat().st_mtime_ns] for p in
                     [output / 'host', second / 'module.so', second / 'client.wasm', second / 'model/model.goose']}
        log = (logs / 'host.log').open('w')
        host = subprocess.Popen([str(output / 'host')], cwd=output, stdout=log, stderr=subprocess.STDOUT)
        report['hostPid'] = host.pid
        deadline = time.monotonic() + 10
        while True:
            assert host.poll() is None, (logs / 'host.log').read_text()
            try:
                status = get('/__status'); break
            except (OSError, http.client.HTTPException):
                if time.monotonic() >= deadline: raise
                time.sleep(.025)
        report['memory']['twoModules'] = memory(host.pid)
        assert status == b'loaded=2 a=1 b=2', status
        html = get('/a?n=7'); assert b'Route A version one' in html and b'>14</span>' in html
        assert b'>22</span>' in get('/a?n=11')
        assert b'Route B unchanged' in get('/b?n=9')
        wasm_proof(first, html, 7, 2, 'old')
        check('two independently loaded Goose modules; request-time input-dependent GSX SSR and matching Wasm')
        pending = http.client.HTTPConnection('127.0.0.1', 5590, timeout=12)
        pending.request('GET', '/stream/a?n=13'); response = pending.getresponse()
        assert response.status == 200 and response.getheader('Transfer-Encoding') == 'chunked'
        prefix = response.readline(); assert b'Waiting' in prefix
        started = time.perf_counter()
        (sources / 'a.gsx').write_text((sources / 'a.gsx').read_text().replace('version one', 'version two').replace('count * 2', 'count * 3'))
        updated = candidate('a')
        with ThreadPoolExecutor(max_workers=1) as pool:
            tail = pool.submit(response.read)
            assert not tail.done(), 'old request already completed before publication'
            assert get('/__reload/a') == b'published'
            html = get('/a?n=7')
            assert b'Route A version two' in html and b'>21</span>' in html
            report['editToNewResponseSeconds'] = time.perf_counter() - started
            assert not tail.done(), 'new response must finish before old pending request'
            old_tail = tail.result(timeout=12)
        assert b'Route A version one' in old_tail and b'>26</span>' in old_tail and b'version two' not in old_tail
        pending.close(); pending = None
        (output / 'old-stream.html').write_bytes(prefix + old_tail)
        check('new requests use updated module while old async stream completes on its original module')
        wasm_proof(updated, html, 7, 3, 'new')
        wasm_proof(first, old_tail, 13, 2, 'old-stream')
        check('old and new stream state each resume with their matching retained Wasm')
        for path, before in unchanged.items():
            p = Path(path); assert [digest(p), p.stat().st_mtime_ns] == before, path
        assert host.poll() is None and get('/__status') == b'loaded=3 a=3 b=2'
        report['memory']['threeModules'] = memory(host.pid)
        check('host PID/binary and other route GSX/native/Wasm outputs remain unchanged')
        current = (output / 'a.current').read_bytes()
        valid_source = (sources / 'a.gsx').read_text()
        (sources / 'a.gsx').write_text('fn Page() { signal = ; }')
        try:
            candidate('a'); raise AssertionError('invalid GSX accepted')
        except RuntimeError as error:
            (logs / 'expected-compile-failure.log').write_text(str(error))
        finally:
            (sources / 'a.gsx').write_text(valid_source)
        assert (output / 'a.current').read_bytes() == current
        assert b'version two' in get('/a?n=4')
        check('failed compile retains published pointer and serving module')
        # A real valid shared image with a deliberately incompatible ABI must be
        # rejected after initialization, then cleaned up while it is topmost.
        bad = output / 'modules' / ('a-' + 'f' * 64)
        shutil.copytree(updated, bad)
        adapter = (bad / 'module.goose').read_text().replace('route_abi() -> i64 { return 1;', 'route_abi() -> i64 { return 2;')
        (bad / 'module.goose').write_text(adapter)
        run([GOOSE, 'build', '--debug', '--shared', '-o', bad / 'module.so', bad / 'module.goose'], logs / 'wrong-abi-build.log')
        fields = (bad / 'publication').read_text().split('\n'); fields[3] = digest(bad / 'module.so')
        (bad / 'publication').write_text('\n'.join(fields)); atomic(output / 'a.current', bad.name)
        get('/__reload/a', 409)
        assert b'version two' in get('/a?n=4')
        assert get('/__status') == b'loaded=3 a=3 b=2'
        check('incompatible candidate rejected after runtime initialization; prior module remains usable')
        # Corrupt candidate Wasm instead of weakening its source/schema guard.
        (bad / 'client.wasm').write_bytes(b'not wasm')
        get('/__reload/a', 409)
        assert b'version two' in get('/a?n=4')
        check('mismatched Wasm bytes rejected before module publication')
        atomic(output / 'a.current', first.name); get('/__reload/a')
        assert b'version one' in get('/a?n=4')
        publication = updated / 'publication'; good_publication = publication.read_text()
        mismatched = good_publication.split('\n'); mismatched[1] = str(int(mismatched[1]) ^ 1)
        publication.write_text('\n'.join(mismatched)); atomic(output / 'a.current', updated.name)
        get('/__reload/a', 409)
        assert b'version one' in get('/a?n=4')
        publication.write_text(good_publication); get('/__reload/a')
        assert b'version two' in get('/a?n=4')
        check('mismatched schema on a retained image cannot reinitialize or tear down that runtime')
        assert get('/__status') == b'loaded=3 a=3 b=2'
        check('rollback/reselection reuses retained runtime without duplicating handler ownership')
        # Disconnect after a real first chunk; allow the close event to drain,
        # then prove another task/stream succeeds in that same module.
        aborted = http.client.HTTPConnection('127.0.0.1', 5590, timeout=12)
        aborted.request('GET', '/stream/a?n=99'); partial = aborted.getresponse()
        assert b'Waiting' in partial.readline(); partial.close(); aborted.close()
        stream = get('/stream/a?n=5')
        assert b'Waiting' in stream and b'>15</span>' in stream
        check('disconnect cancels pending module task; subsequent async stream finishes')
        assert b'Route B unchanged' in get('/b?n=8')
        report['passed'] = True
    finally:
        if pending: pending.close()
        if host is not None:
            if host.poll() is None:
                host.send_signal(signal.SIGINT)
                try: host.wait(timeout=10)
                except subprocess.TimeoutExpired:
                    host.kill(); host.wait(); report['passed'] = False
            report['hostExit'] = host.returncode
            if host.returncode != 0: report['passed'] = False
        if log: log.close()
        if host is not None and 'B333 reverse-order module shutdown complete' not in (logs / 'host.log').read_text():
            report['passed'] = False
        after = {str(p.relative_to(ROOT)): digest(p) for p in tracked}
        report['sourceUnchanged'] = after == report['sourceHashes']
        if not report['sourceUnchanged']:
            report['sourceDrift'] = [path for path, value in after.items() if report['sourceHashes'].get(path) != value]
            report['passed'] = False
        (output / 'report.json').write_text(json.dumps(report, indent=2) + '\n')
    assert report['passed'], output / 'report.json'
    print(json.dumps({'passed': True, 'checks': len(report['checks']), 'report': str(output / 'report.json'),
                      'editToNewResponseSeconds': report['editToNewResponseSeconds'], 'memory': report['memory']}, indent=2))


if __name__ == '__main__':
    main()

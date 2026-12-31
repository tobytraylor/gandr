#!/usr/bin/env python3
"""Actual TCP short writes, borrowed-buffer overwrite and retained-suffix cleanup."""
from pathlib import Path
import hashlib
import http.client
import json
import socket
import subprocess
import time

ROOT = Path(__file__).resolve().parents[1]
OUT = ROOT / 'build/gathered-output'
OUT.mkdir(parents=True, exist_ok=True)
PORT = json.loads((ROOT / 'config/ports.json').read_text())['tests']['regions']
entry = ROOT / 'tests/transport_contexts/gathered.goose'
# Include the exact current production bytes in the fixture's C translation
# unit, with only accepted-socket buffering overridden. This also makes the
# test compiler key depend on current transport bytes, not a stale include.
prefix = (ROOT / 'tests/transport_contexts/small_send_buffer.h').read_bytes()
(OUT / 'transport-test.c').write_bytes(prefix + b'\n' + (ROOT / 'packages/server/transport.c').read_bytes())
(OUT / 'gathered.goose').write_text(entry.read_text().replace('"../../packages/server/native"',
                                                            json.dumps(str(ROOT / 'packages/server/native'))))
(OUT / 'gathered.build').write_text('c_sources = ["transport-test.c"];\n'
    'c_libs = ["uv", "pthread", "dl"];\n'
    f'c_flags_cc = {json.dumps(["-Wall", "-Wextra", "-I" + str(ROOT / "packages/server")])};\n')
with (OUT / 'build.log').open('w') as log:
    subprocess.run([ROOT / 'scripts/goose', 'build', '--debug', '-o', OUT / 'server',
                    OUT / 'gathered.goose'], cwd=ROOT, stdout=log, stderr=subprocess.STDOUT, check=True)
with socket.socket() as probe:
    assert probe.connect_ex(('127.0.0.1', PORT)) != 0, f'port {PORT} already in use'


def get(path):
    peer = http.client.HTTPConnection('127.0.0.1', PORT, timeout=4)
    try:
        peer.request('GET', path, headers={'Accept-Encoding': 'identity', 'Connection': 'close'})
        response = peer.getresponse(); body = response.read()
        assert response.status == 200
        return body
    finally:
        peer.close()


def slow_reader():
    peer = socket.socket()
    peer.setsockopt(socket.SOL_SOCKET, socket.SO_RCVBUF, 65536)
    peer.settimeout(5)
    peer.connect(('127.0.0.1', PORT))
    peer.sendall(b'GET /large HTTP/1.1\r\nHost: localhost\r\nAccept-Encoding: identity\r\nConnection: close\r\n\r\n')
    response = http.client.HTTPResponse(peer); response.begin()
    assert response.status == 200
    return peer, response


def settled():
    for _ in range(100):
        stats = json.loads(get('/stats'))
        if stats['output_bytes'] == 0:
            return stats
        time.sleep(.02)
    raise AssertionError(('retained output did not drain', stats))


with (OUT / 'native.log').open('w') as log:
    server = subprocess.Popen([OUT / 'server', str(PORT)], cwd=ROOT, stdout=log, stderr=subprocess.STDOUT)
    slow = response = None
    try:
        for _ in range(100):
            assert server.poll() is None, (OUT / 'native.log').read_text()
            try:
                if get('/small') == b'small response':
                    break
            except OSError:
                time.sleep(.02)
        else:
            raise AssertionError('server did not start')
        before = json.loads(get('/stats'))
        assert before['try_write_full'] > 0 and before['copied_write_bytes'] == 0
        expected = b'0123456789abcdef' * 65536
        slow, response = slow_reader()
        held = json.loads(get('/stats'))
        assert held['try_write_partial'] > before['try_write_partial'], held
        copied = held['copied_write_bytes'] - before['copied_write_bytes']
        assert 0 < copied < len(expected) and held['output_bytes'] > 0, held
        assert int(response.getheader('Content-Length')) == len(expected)
        assert response.read() == expected, 'response retained a borrow into overwritten Goose bytes'
        response.close(); response = None; slow.close(); slow = None
        drained = settled()
        # Cancellation must release the queued suffix while siblings progress.
        slow, response = slow_reader()
        assert json.loads(get('/stats'))['output_bytes'] > 0
        response.close(); response = None; slow.close(); slow = None
        final = settled()
        assert get('/small') == b'small response'
        assert get('/stop') == b'stopping'
        assert server.wait(timeout=5) == 0, (OUT / 'native.log').read_text()
    finally:
        if response is not None:
            response.close()
        if slow is not None:
            slow.close()
        if server.poll() is None:
            server.terminate(); server.wait(timeout=5)

(OUT / 'checks.json').write_text(json.dumps({
    'passed': True, 'smallResponsesCopiedBytes': before['copied_write_bytes'],
    'largeResponseBytes': len(expected), 'firstQueuedSuffixBytes': copied,
    'immediatePrefixBytes': len(expected) - copied,
    'exactBytesAfterGooseOverwrite': True, 'disconnectReleasedSuffix': True,
    'queuedCompletionStopDrained': True, 'before': before, 'held': held, 'final': final,
    'sourceSha256': {name: hashlib.sha256((ROOT / name).read_bytes()).hexdigest() for name in [
        'packages/server/transport.c', 'tests/transport_contexts/gathered.goose',
        'tests/transport_contexts/small_send_buffer.h', 'tests/gathered_output.py']},
    'limits': ['Native TCP copy-path proof with test-only small socket send buffers',
               'No throughput/latency, TLS, compiler fragment API or kernel zero-copy claim']
}, indent=2) + '\n')
print('PASS gathered native writes, uncopied full sends, owned short-write suffix and disconnect cleanup')

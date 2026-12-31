#!/usr/bin/env python3
"""One real Goose-worker integration: ownership, bounded work and shutdown."""
from pathlib import Path
import hashlib
import ctypes
import http.client
import json
import os
import socket
import subprocess
import time

ROOT = Path(__file__).resolve().parents[1]
OUT = ROOT / 'build/owner-loops'
PORTS = json.loads((ROOT / 'config/ports.json').read_text())['tests']
LEFT, RIGHT = PORTS['tasks'], PORTS['regions']
OUT.mkdir(parents=True, exist_ok=True)
with (OUT / 'build.log').open('w') as log:
    subprocess.run([str(ROOT / 'scripts/goose'), 'build', '--debug', '-o', str(OUT / 'server'),
                    'tests/transport_contexts/goose_owners.goose'], cwd=ROOT, check=True,
                   stdout=log, stderr=subprocess.STDOUT)
for port in [LEFT, RIGHT]:
    with socket.socket() as probe:
        assert probe.connect_ex(('127.0.0.1', port)) != 0, f'port {port} already in use'


def pending(port, path):
    peer = http.client.HTTPConnection('127.0.0.1', port, timeout=4)
    peer.request('GET', path)
    return peer


def receive(peer):
    response = peer.getresponse()
    status, body = response.status, response.read()
    peer.close()
    return status, body


def get(port, path):
    return receive(pending(port, path))


def decoded_brotli(body):
    # Match the existing stream-transport oracle; no extra Python package.
    library = ctypes.CDLL('libbrotlidec.so.1')
    decode = library.BrotliDecoderDecompress
    decode.argtypes = [ctypes.c_size_t, ctypes.c_void_p, ctypes.POINTER(ctypes.c_size_t), ctypes.c_void_p]
    decode.restype = ctypes.c_int
    output = ctypes.create_string_buffer(65536); size = ctypes.c_size_t(len(output))
    assert decode(len(body), body, ctypes.byref(size), output) == 1
    return output.raw[:size.value]


def state(port, predicate=lambda s: True):
    for _ in range(120):
        assert server.poll() is None, (OUT / 'native.log').read_text()
        try:
            status, body = get(port, '/state')
            assert status == 200
            value = json.loads(body)
            assert value['owner'] == port
            if predicate(value):
                return value
        except OSError:
            pass
        time.sleep(.02)
    raise AssertionError(f'owner {port} did not reach expected state')


with (OUT / 'native.log').open('w') as log:
    server = subprocess.Popen([str(OUT / 'server'), str(LEFT), str(RIGHT)], cwd=ROOT,
                              stdout=log, stderr=subprocess.STDOUT,
                              env={**os.environ, 'UV_THREADPOOL_SIZE': '2'})
    try:
        for port in (LEFT, RIGHT):
            transport = state(port)['transport']
            assert transport['slot_capacity'] == 8
            assert transport['slot_bytes'] == 8 * ctypes.sizeof(ctypes.c_void_p)
            assert transport['input_live'] >= 1
            assert transport['input_pool_count'] <= 8
            assert transport['input_live'] + transport['input_pool_count'] <= transport['slot_capacity']
            assert transport['input_pool_bytes'] == transport['input_pool_count'] * (8192 + 1024 + 1)
        def compressed_stream(port):
            peer = http.client.HTTPConnection('127.0.0.1', port, timeout=4)
            peer.request('GET', '/brotli-stream', headers={'Accept-Encoding': 'br, identity;q=0'})
            response = peer.getresponse()
            assert response.status == 200 and response.getheader('Content-Encoding') == 'br'
            return peer, response
        left_br, right_br = compressed_stream(LEFT), compressed_stream(RIGHT)
        left_budget = state(LEFT)['transport']; right_budget = state(RIGHT)['transport']
        assert left_budget['brotli_live'] == right_budget['brotli_live'] == 1
        assert left_budget['brotli_bytes'] > 0 and right_budget['brotli_bytes'] > 0
        for port in [LEFT, RIGHT]:
            peer = http.client.HTTPConnection('127.0.0.1', port, timeout=4)
            peer.request('GET', '/brotli-payload', headers={'Accept-Encoding': 'br, identity;q=0'})
            response = peer.getresponse()
            assert response.status == 200 and response.getheader('Content-Encoding') == 'br'
            assert decoded_brotli(response.read()) == b'Brotli belongs to this owner.\n' * 64
            peer.close()
        left_br[1].close(); left_br[0].close()
        state(LEFT, lambda s: s['transport']['brotli_live'] == 0 and s['transport']['brotli_bytes'] == 0)
        after_left_close = state(RIGHT)['transport']
        assert after_left_close['brotli_live'] == 1 and after_left_close['brotli_bytes'] == right_budget['brotli_bytes']
        left_br = compressed_stream(LEFT)
        left_work, right_work = pending(LEFT, '/work'), pending(RIGHT, '/work')
        for port in [LEFT, RIGHT]:
            state(port, lambda s: s['transport']['blocking_inflight'] == 1)
        busy_status, busy_body = get(LEFT, '/work')
        assert busy_status == 503, (busy_status, busy_body)
        # A waiting auxiliary job must not block its owner's timer or sibling.
        status, timer_body = get(LEFT, '/timer')
        assert status == 200 and json.loads(timer_body)['value'] == LEFT
        assert get(RIGHT, '/health') == (200, b'ok')
        results = []
        for port, peer in [(LEFT, left_work), (RIGHT, right_work)]:
            status, body = receive(peer)
            value = json.loads(body)
            assert status == 200 and value['owner'] == port and value['value'] == port
            results.append(value)
        assert len({x['request'] for x in results} | {json.loads(timer_body)['request']}) == 3
        for port in [LEFT, RIGHT]:
            snapshot = state(port, lambda s: s['transport']['active_ops'] == 0)
            assert snapshot['transport']['blocking_peak'] == 1
            assert snapshot['transport']['blocking_limit'] == 1
            assert snapshot['transport']['input_pool_count'] <= 8
            assert snapshot['transport']['input_reuses'] > 0
        assert state(LEFT)['completed'] == 2
        assert state(RIGHT)['completed'] == 1, 'Goose request state stays local'

        cancelled = pending(LEFT, '/work')
        state(LEFT, lambda s: s['transport']['blocking_inflight'] == 1)
        cancelled.close()
        state(LEFT, lambda s: s['transport']['blocking_inflight'] == 0)
        assert state(LEFT)['completed'] == 2, 'closed requests cannot publish late work'

        retiring = pending(LEFT, '/work')
        state(LEFT, lambda s: s['transport']['blocking_inflight'] == 1)
        assert get(LEFT, '/stop') == (200, b'stopping')
        assert get(RIGHT, '/health') == (200, b'ok'), 'sibling survives owner shutdown'
        assert state(RIGHT)['transport']['brotli_live'] == 1, 'sibling encoder survives owner shutdown'
        try:
            status, body = receive(retiring)
            assert status != 200, body
        except (http.client.RemoteDisconnected, ConnectionResetError):
            retiring.close()
        assert get(RIGHT, '/stop') == (200, b'stopping')
        assert server.wait(timeout=6) == 0, (OUT / 'native.log').read_text()
        for peer, response in [left_br, right_br]:
            response.close(); peer.close()
    finally:
        if server.poll() is None:
            server.terminate()
            try:
                server.wait(timeout=5)
            except subprocess.TimeoutExpired:
                server.kill(); server.wait()

sources = ['packages/server/native/owner_loop.goose', 'packages/server/native/transport_context.h',
           'packages/server/native/http_policy.goose', 'packages/server/native/compression.h', 'packages/server/transport.c',
           'tests/transport_contexts/brotli_owner_probe.c', 'tests/transport_contexts/goose_owners.build',
           'tests/transport_contexts/goose_owners.goose', 'tests/owner_loops.py']
(OUT / 'checks.json').write_text(json.dumps({'passed': True, 'ports': [LEFT, RIGHT],
    'gooseWorkerPrograms': 2, 'localTaskResults': results, 'auxiliaryLimitPerOwner': 1,
    'cancelAndShutdownDrain': True, 'siblingProgress': True, 'callerOwnedWorkspace': True,
    'brotliOwnersIndependent': True, 'brotliRoundTrips': 2, 'codecCloseReturnsOwnerBudget': True,
    'sourceSha256': {p: hashlib.sha256((ROOT / p).read_bytes()).hexdigest() for p in sources},
    'limits': ['Brotli is per-owner; gzip/auth/SQLite retain their shared lease',
               'Distinct test listeners; no same-port ingress or production launcher',
               'Simulated blocking work; no throughput or zero-copy claim']}, indent=2) + '\n')
print('PASS two Goose owner loops: sticky tasks, per-owner Brotli, bounded work, workspace reuse, cancellation and independent shutdown')

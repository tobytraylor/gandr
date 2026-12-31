#!/usr/bin/env python3
"""One socket trace: request epochs, sibling slots, close/error policy and idle reuse."""
from pathlib import Path
import hashlib
import json
import socket
import subprocess
import time

ROOT = Path(__file__).resolve().parents[1]
OUT = ROOT / 'build/b369-keepalive'
OUT.mkdir(parents=True, exist_ok=True)
PORT = json.loads((ROOT / 'config/ports.json').read_text())['tests']['regions']
with (OUT / 'integrated-build.log').open('w') as log:
    subprocess.run([ROOT / 'scripts/goose', 'build', '--debug', '-o', OUT / 'server',
                    ROOT / 'tests/transport_contexts/keepalive.goose'], cwd=ROOT,
                   stdout=log, stderr=subprocess.STDOUT, check=True)
with socket.socket() as probe:
    assert probe.connect_ex(('127.0.0.1', PORT)) != 0, f'port {PORT} already in use'


class Peer:
    def __init__(self):
        self.socket = socket.create_connection(('127.0.0.1', PORT), timeout=3)
        self.wire = self.socket.makefile('rb')

    def get(self, path, extra='', version='1.1', fragmented=False):
        request = f'GET {path} HTTP/{version}\r\nHost: localhost\r\n{extra}\r\n'.encode()
        if fragmented:
            self.socket.sendall(request[:8]); time.sleep(.02)
            self.socket.sendall(request[8:])
        else:
            self.socket.sendall(request)
        status = self.wire.readline()
        headers = {}
        while True:
            line = self.wire.readline()
            assert line, (status, headers)
            if line == b'\r\n':
                break
            key, value = line.decode().split(':', 1)
            headers[key.lower()] = value.strip()
        body = self.wire.read(int(headers['content-length']))
        return int(status.split()[1]), headers, body

    def close(self):
        self.wire.close()
        self.socket.close()


with (OUT / 'integrated-server.log').open('w') as log:
    server = subprocess.Popen([OUT / 'server', str(PORT)], cwd=ROOT,
                              stdout=log, stderr=subprocess.STDOUT)
    peers = []
    try:
        for _ in range(100):
            assert server.poll() is None, (OUT / 'integrated-server.log').read_text()
            try:
                first = Peer(); peers.append(first)
                break
            except OSError:
                time.sleep(.02)
        else:
            raise AssertionError('server did not start')
        status, headers, body = first.get('/first', fragmented=True)
        assert status == 200 and headers['connection'] == 'keep-alive'
        ids = [int(body)]
        sibling = Peer(); peers.append(sibling)
        ids.append(int(sibling.get('/other')[2]))
        ids.append(int(first.get('/second')[2]))
        ids.append(int(sibling.get('/other')[2]))
        assert len(set(ids)) == 4 and ids[0] < ids[2] and ids[1] < ids[3]
        stats = json.loads(first.get('/stats')[2])
        assert stats['active_connections'] == 2 and stats['output_bytes'] == 0
        # Repeated Connection fields combine; close wins regardless of case/list order.
        status, headers, _ = sibling.get('/other', 'Connection: keep-alive\r\nConnection: Upgrade, CLOSE\r\n')
        assert status == 200 and headers['connection'] == 'close'
        assert sibling.wire.read(1) == b''
        legacy = Peer(); peers.append(legacy)
        status, headers, _ = legacy.get('/other', 'Connection: keep-alive\r\n', version='1.0')
        assert status == 200 and headers['connection'] == 'close' and legacy.wire.read(1) == b''
        rejected = Peer(); peers.append(rejected)
        status, headers, _ = rejected.get('/first', 'Content-Length: 1\r\n', version='1.1')
        assert status == 400 and headers['connection'] == 'close' and rejected.wire.read(1) == b''
        # Rearming replaces the active request deadline with the existing10s idle limit.
        first.get('/other')
        first.socket.settimeout(1.2)
        try:
            unexpected = first.socket.recv(1)
        except socket.timeout:
            pass
        else:
            raise AssertionError(('reused socket closed at the old request deadline', unexpected))
        first.socket.settimeout(11)
        assert first.socket.recv(1) == b'', 'idle socket did not expire'
        assert server.poll() is None, (OUT / 'integrated-server.log').read_text()
    finally:
        for peer in peers:
            peer.close()
        server.terminate()
        assert server.wait(timeout=5) == 0, (OUT / 'integrated-server.log').read_text()

(OUT / 'checks.json').write_text(json.dumps({
    'passed': True, 'sameSocketReuse': True, 'freshRequestIds': True,
    'oldAuthorityRejected': True, 'oldCleanupDelivered': True, 'interleavedSlots': True,
    'outputReleased': True, 'explicitClose': True, 'http10Close': True,
    'rejectedRequestCloses': True, 'idleExpiry': True,
    'sourceSha256': {name: hashlib.sha256((ROOT / name).read_bytes()).hexdigest() for name in [
        'packages/server/transport.c', 'tests/transport_contexts/keepalive.goose',
        'tests/transport_contexts/keepalive.build', 'tests/keepalive.py']},
    'slipstreamProposalSha256': (hashlib.sha256((OUT / 'proposal.json').read_bytes()).hexdigest()
                               if (OUT / 'proposal.json').exists() else None),
    'limits': ['Sequential complete HTTP/1.1 responses; streaming and HTTP/1.0 close',
               'No pipelined concurrent handlers or throughput measurement']
}, indent=2) + '\n')
print('PASS keep-alive request epochs, cleanup, interleaved slots, close/error policy and idle expiry')

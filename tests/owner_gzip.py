#!/usr/bin/env python3
"""One native socket proof for caller-owned Goose complete-response gzip."""
from pathlib import Path
import gzip
import hashlib
import http.client
import json
import os
import socket
import subprocess
import time

ROOT = Path(__file__).resolve().parents[1]
OUT = ROOT/'build/owner-gzip';OUT.mkdir(parents=True, exist_ok=True)
ports = json.loads((ROOT/'config/ports.json').read_text())['tests']
LEFT, RIGHT = ports['tasks'], ports['regions']
with (OUT/'build.log').open('w') as log:
    subprocess.run([ROOT/'scripts/goose', 'build', '--debug', '-o', OUT/'server',
                    ROOT/'tests/transport_contexts/goose_gzip_owners.goose'], cwd=ROOT,
                   stdout=log, stderr=subprocess.STDOUT, check=True)
for port in (LEFT, RIGHT):
    with socket.socket() as probe:
        assert probe.connect_ex(('127.0.0.1', port)) != 0, f'port {port} already in use'


def request(port, path, encoding=None):
    peer = http.client.HTTPConnection('127.0.0.1', port, timeout=5)
    try:
        peer.request('GET', path, headers={'Accept-Encoding':encoding} if encoding else {})
        response = peer.getresponse()
        return response.status, dict(response.getheaders()), response.read()
    finally:
        peer.close()


def payload(port):
    return f'owner={port}\n'.encode()+b'Goose owns and reuses this gzip encoder.\n'*128


noise = bytearray();seed = 1
for _ in range(4096):
    seed = (seed*1103515245+12345) & 2147483647;noise.append((seed >> 16) & 255)

with (OUT/'native.log').open('w') as log:
    server = subprocess.Popen([OUT/'server', str(LEFT), str(RIGHT)], cwd=ROOT,
                              stdout=log, stderr=subprocess.STDOUT, env=os.environ.copy())
    try:
        for port in (LEFT, RIGHT):
            for _ in range(100):
                assert server.poll() is None, (OUT/'native.log').read_text()
                try:
                    if request(port, '/health')[0] == 200:break
                except OSError:time.sleep(.02)
            else:raise AssertionError(f'owner {port} did not start')
        for port in (LEFT, RIGHT):
            for _ in range(2):
                status, headers, body = request(port, '/payload', 'gzip, identity;q=0')
                assert status == 200 and headers['Content-Encoding'] == 'gzip'
                assert headers['Vary'] == 'Accept-Encoding' and int(headers['Content-Length']) == len(body)
                assert gzip.decompress(body) == payload(port)
        status, headers, body = request(LEFT, '/payload', 'identity')
        assert status == 200 and 'Content-Encoding' not in headers and body == payload(LEFT)
        status, headers, body = request(LEFT, '/noise', 'gzip')
        assert status == 200 and 'Content-Encoding' not in headers and body == noise
        status, headers, body = request(LEFT, '/noise', 'gzip, identity;q=0')
        assert status == 200 and headers['Content-Encoding'] == 'gzip' and gzip.decompress(body) == noise
        assert request(LEFT, '/payload', 'deflate, identity;q=0')[0] == 406
        assert request(LEFT, '/identity-only', 'gzip, identity;q=0')[0] == 406
        assert request(LEFT, '/binary', 'gzip, identity;q=0')[0] == 406
        assert request(LEFT, '/error', 'gzip, identity;q=0')[::2] == (404, b'missing')
        status, headers, body = request(LEFT, '/empty', 'identity')
        assert status == 200 and body == b'' and headers['Content-Length'] == '0'
        assert request(LEFT, '/invalid', 'identity')[::2] == (200, b'guards passed')
        assert request(LEFT, '/stop')[::2] == (200, b'stopping')
        status, headers, body = request(RIGHT, '/payload', 'gzip, identity;q=0')
        assert status == 200 and gzip.decompress(body) == payload(RIGHT)
        assert request(RIGHT, '/stop')[0] == 200
        assert server.wait(timeout=6) == 0, (OUT/'native.log').read_text()
    finally:
        if server.poll() is None:
            server.terminate()
            try:server.wait(timeout=5)
            except subprocess.TimeoutExpired:server.kill();server.wait()

sources = ['packages/server/transport.c', 'packages/server/native/transport_context.h',
           'packages/server/native/gzip_response/gzip_response.goose', 'packages/server/native-files.txt',
           'tests/transport_contexts/goose_gzip_owners.goose', 'tests/transport_contexts/goose_gzip_owners.build',
           'tests/owner_gzip.py']
(OUT/'checks.json').write_text(json.dumps({'passed':True, 'owners':2, 'ports':[LEFT, RIGHT],
    'reusedGooseEncoders':True, 'gzipRoundTrips':True, 'identityFallback':True,
    'identityExclusion':True, 'invalidMetadataPreservesRequest':True, 'independentShutdown':True,
    'sourceSha256':{name:hashlib.sha256((ROOT/name).read_bytes()).hexdigest() for name in sources},
    'limits':['Complete responses only; no streaming banks/caches',
              'No throughput, aggregate-memory, static FTLC or default-launcher claim']}, indent=2)+'\n')
print('PASS Goose-owned gzip: reused workspaces, exact responses, bounds/negotiation and sibling shutdown')

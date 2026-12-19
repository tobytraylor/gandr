#!/usr/bin/env python3
"""Real resident compiler: byte parity, private children and prefix invalidation."""
import hashlib
import json
import os
from pathlib import Path
import socket
import struct
import subprocess
import time

ROOT = Path(__file__).resolve().parents[1]
OUT = Path(os.environ.get('GANDR_COMPILER_SERVICE_OUTPUT', str(ROOT / 'build/b328/compiler-service')))
OUT.mkdir(parents=True, exist_ok=True)
BIN = Path(os.environ.get('GANDR_COMPILER_SERVICE_BIN', str(ROOT / 'build/gsxc')))
ENV = {**os.environ, 'GANDR_PROJECT_ROOT': str(ROOT), 'GANDR_REPO_ROOT': str(ROOT), 'GANDR_TEST_RESULTS_DIR': 'build'}
if not os.environ.get('GANDR_COMPILER_SERVICE_BIN'):
    subprocess.run([str(ROOT/'scripts/gsxc'), '--help'], cwd=ROOT, env=ENV, check=True, stdout=subprocess.DEVNULL)

def digest_outputs():
    return {p.name: hashlib.sha256(p.read_bytes()).hexdigest() for p in sorted((OUT/'generated').rglob('*')) if p.is_file()}

def exact(sock, count):
    data = bytearray()
    while len(data) < count:
        chunk = sock.recv(count-len(data))
        if not chunk:
            raise AssertionError('resident compiler closed its channel')
        data.extend(chunk)
    return bytes(data)

(OUT/'leaf.gsx').write_text('fn Caption() { return <span>shared one</span>; }\n')
(OUT/'shared.gsx').write_text('import.leaf;\nfn Shared() { return <Caption />; }\n')
(OUT/'page.gsx').write_text('fn Page() { signal count = 1; return <main><Shared /><button onClick={() => count++}>{count}</button></main>; }\n')
client, server = socket.socketpair()
client.settimeout(20)
log = (OUT/'resident.log').open('wb')
p = subprocess.Popen([str(BIN), '--serve-fd', str(server.fileno())], pass_fds=[server.fileno()], cwd=ROOT, env=ENV, stdout=log, stderr=log)
server.close()
checks = []

def request(extra=None, success=True, cached=None):
    args = [str(BIN), str(OUT/'page.gsx'), '--include', str(OUT/'shared.gsx'), '--root', 'Page', '--namespace', 'page_model', '--out', str(OUT/'generated')]
    if extra:
        args += extra
    raw = json.dumps(args).encode()
    start = time.perf_counter()
    client.sendall(struct.pack('=I', len(raw)) + raw)
    result = json.loads(exact(client, struct.unpack('=I', exact(client,4))[0]))
    result['seconds'] = time.perf_counter()-start
    assert (result['status']==0)==success, result
    if cached is not None:
        assert result['prefixReused'] is cached, result
    if success:
        before = digest_outputs()
        fresh = subprocess.run(args, cwd=ROOT, env=ENV, stdout=subprocess.PIPE, stderr=subprocess.PIPE)
        assert fresh.returncode == 0, fresh.stderr.decode()
        assert before == digest_outputs(), ('standalone/resident byte mismatch', before, digest_outputs())
    checks.append(result)
    return result

try:
    request(cached=False)
    request(cached=True)
    (OUT/'page.gsx').write_text('fn Page() { return <article><Shared /><p>another page</p></article>; }\n')
    request(cached=True)
    (OUT/'page.gsx').write_text('fn Page() { return <Missing />; }\n')
    request(success=False, cached=True)
    (OUT/'page.gsx').write_text('fn Page() { return <Shared />; }\n')
    request(cached=True)
    (OUT/'leaf.gsx').write_text('fn Caption() { return <span>shared two</span>; }\n')
    request(cached=False)
    assert b'shared two' in (OUT/'generated/page_model.goose').read_bytes()
    (OUT/'leaf.gsx').write_text('fn Caption( {\n')
    request(success=False, cached=False)
    (OUT/'leaf.gsx').write_text('fn Caption() { return <span>repaired</span>; }\n')
    request(cached=False)
    request(extra=['--diagnostics', 'json'], cached=False)
    request(cached=False)
    (OUT/'helper').mkdir(exist_ok=True)
    (OUT/'helper/numbers.goose').write_text('namespace numbers; fn add(value:i64)->i64 { value+1 }\n')
    (OUT/'shared.gsx').write_text('import numbers from "./helper"; fn Shared() { return <p>{numbers::add(2)}</p>; }\n')
    request(cached=False)
    request(cached=False)
finally:
    client.close()
    try:
        p.wait(timeout=5)
    except subprocess.TimeoutExpired:
        p.kill(); p.wait(); raise
    log.close()
assert p.returncode == 0, p.returncode
report={'passed':True,'checks':checks,'compilerSha256':hashlib.sha256(BIN.read_bytes()).hexdigest(),'residentPid':p.pid,'residentExit':p.returncode,'listenersStarted':False,'quietMachine':False}
(OUT/'report.json').write_text(json.dumps(report, indent=2)+'\n')
print(f'Resident compiler: {len(checks)} real requests; standalone byte parity, failure recovery and transitive invalidation pass')

#!/usr/bin/env python3
"""One native application proof: worker routing, owned codecs and shutdown."""
import ctypes
import ctypes.util
import gzip
import hashlib
import http.client
import json
import os
from pathlib import Path
import socket
import subprocess
import time
import zlib

ROOT = Path(__file__).resolve().parents[1]
OUT = ROOT / 'build/b371-workers'
APP = OUT / 'app'
OUTPUT = APP / 'build/gandr'
PORT = json.loads((ROOT / 'config/ports.json').read_text())['tests']['regions']
OUT.mkdir(parents=True, exist_ok=True)


def run(args, log, *, cwd=ROOT, success=True):
    with (OUT / log).open('w') as f:
        result = subprocess.run(args, cwd=cwd, stdout=f, stderr=subprocess.STDOUT, timeout=180)
    assert (result.returncode == 0) == success, (OUT / log).read_text()
    return (OUT / log).read_text()


def configuration(workers):
    (APP / 'build.goose').write_text('''import std; import os;
fn main() { assert(write_file_atomic("build/gandr/build-selection",
"profile=resumable\\nentry=src/App.gsx\\nworkers=%s\\n")); }
''' % workers)


def peer():
    return http.client.HTTPConnection('127.0.0.1', PORT, timeout=5)


def get(client, path='/', encoding='identity'):
    client.request('GET', path, headers={'Accept-Encoding': encoding})
    response = client.getresponse()
    return response.status, {k.lower(): v for k, v in response.getheaders()}, response.read()


def start(binary):
    log = (OUT / (Path(binary).name + '-server.log')).open('w')
    process = subprocess.Popen([binary, str(PORT), '8'], cwd=OUTPUT, stdout=log, stderr=log)
    try:
        for _ in range(100):
            assert process.poll() is None, (OUT / (Path(binary).name + '-server.log')).read_text()
            with socket.socket() as s:
                if s.connect_ex(('127.0.0.1', PORT)) == 0:
                    return process, log
            time.sleep(.05)
        raise AssertionError('worker listener did not start')
    except BaseException:
        process.terminate(); process.wait(timeout=5); log.close(); raise


def stop(process, log):
    process.terminate()
    assert process.wait(timeout=10) == 0
    log.close()


with socket.socket() as s:
    assert s.connect_ex(('127.0.0.1', PORT)) != 0, 'test port occupied'
if not APP.exists():
    run([ROOT / 'scripts/gandr', 'new', APP], 'scaffold.log')
configuration(2)
run([ROOT / 'scripts/gandr', 'build', APP], 'application-build.log')
assert (OUTPUT / 'app.wasm').read_bytes()[:4] == b'\0asm'
process, log = start(OUTPUT / 'native')
try:
    client = peer()
    status, headers, original = get(client)
    assert status == 200 and b'Count: ' in original and b'solid-state' in original
    assert headers['connection'] == 'keep-alive'
    assert get(client)[2] == original
    client.close()
    for encoding, decode in [('gzip', gzip.decompress), ('deflate', zlib.decompress)]:
        client = peer()
        status, headers, body = get(client, encoding=encoding + ', identity;q=0')
        assert status == 200 and headers['content-encoding'] == encoding and decode(body) == original
        client.close()
    decoder = ctypes.util.find_library('brotlidec')
    if decoder:
        library = ctypes.CDLL(decoder)
        decompress = library.BrotliDecoderDecompress
        decompress.argtypes = [ctypes.c_size_t, ctypes.c_void_p, ctypes.POINTER(ctypes.c_size_t), ctypes.c_void_p]
        decompress.restype = ctypes.c_int
        client = peer()
        status, headers, body = get(client, encoding='br, identity;q=0')
        assert status == 200 and headers['content-encoding'] == 'br'
        buffer = ctypes.create_string_buffer(len(original)); size = ctypes.c_size_t(len(original))
        assert decompress(len(body), body, ctypes.byref(size), buffer) == 1
        assert buffer.raw[:size.value] == original
        client.close()
finally:
    stop(process, log)

# Test-only instrumentation of the actual staged host. The shipped native stays
# untouched; normal SSR and asset handlers above already ran without probes.
staged = OUTPUT / 'framework/application.goose'
authored = staged.read_text()
probe = '''
extern fn r_application_worker_index() -> i32;
extern fn r_timer(id:i64,token:i32,delay:i64) -> bool;
extern fn r_stats(out:u8[>..]&);
var worker_requests:i64=0;
'''
source = authored.replace('thread_fn application_worker', probe + '\nthread_fn application_worker', 1)
source = source.replace('        if event != 1 { continue; }', '''        if event == 2 {
            var body:u8[>..]=[]; format(body,r_application_worker_index(),":held");
            reply(output,r_id(),200,0,body); continue;
        }
        if event != 1 { continue; }''', 1)
source = source.replace('        request(output, id, data);', '''        if data == "/_held" { assert(r_timer(id,1,500)); continue; }
        if data == "/_worker" {
            worker_requests += 1; var body:u8[>..]=[];
            format(body,r_application_worker_index(),":",worker_requests);
            reply(output,id,200,0,body); continue;
        }
        if data == "/_stats" { var body:u8[>..]=[]; r_stats(body); reply(output,id,200,0,body); continue; }
        request(output, id, data);''', 1)
assert source != authored and '"/_worker"' in source
try:
    staged.write_text(source)
    run([ROOT / 'scripts/goose', 'build', '--debug', '-o', OUT / 'workers-probe', staged], 'probe-build.log')
    # A linked first-party singleton marker must fail before listener startup.
    provider = OUTPUT / 'framework/worker-provider.c'
    provider.write_text('#include <stdint.h>\nint64_t sqlite_open_memory(void){return 0;}\n')
    rules = OUTPUT / 'framework/application.build'; old_rules = rules.read_text()
    try:
        rules.write_text(old_rules.replace('["transport.c"]', '["transport.c", "worker-provider.c"]'))
        run([ROOT / 'scripts/goose', 'build', '--debug', '-o', OUT / 'provider-probe', staged], 'provider-build.log')
        text = run([OUT / 'provider-probe', str(PORT)], 'provider-rejection.log', cwd=OUTPUT, success=False)
        assert 'DB/auth providers are not supported' in text
    finally:
        rules.write_text(old_rules); provider.unlink()
finally:
    staged.write_text(authored)

process, log = start(OUT / 'workers-probe')
clients = []
try:
    left, right = peer(), peer(); clients += [left, right]
    a = get(left, '/_worker')[2].decode().split(':')
    b = get(right, '/_worker')[2].decode().split(':')
    assert {a[0], b[0]} == {'0', '1'} and a[1] == b[1] == '1', (a, b)
    again = get(left, '/_worker')[2].decode().split(':')
    assert again == [a[0], '2'], again  # Local globals and sticky keep-alive.
    left.request('GET', '/_held')
    assert get(right, '/_worker')[2].decode().split(':') == [b[0], '2']
    response = left.getresponse(); assert response.read().decode() == a[0] + ':held'
    left.request('GET', '/_held'); left.close()  # Cancel the owner's timer.
    time.sleep(.1)
    stats = json.loads(get(right, '/_stats')[2]); assert stats['active_ops'] == 0
    assert stats['slot_capacity'] == 4 and stats['slot_bytes'] == 4 * ctypes.sizeof(ctypes.c_void_p)
    assert stats['input_live'] + stats['input_pool_count'] <= stats['slot_capacity']
    # Port conflict must fail cleanly without disturbing the running group.
    text = run([OUTPUT / 'native', str(PORT)], 'port-conflict.log', cwd=OUTPUT, success=False)
    assert 'Cannot start Gandr worker group' in text
    assert get(right, '/_worker')[0] == 200
    right.request('GET', '/_held')  # Shutdown cancels held work on both loops.
finally:
    stop(process, log)
    for client in clients: client.close()

# Invalid configuration fails without replacing the successful application.
old_native = hashlib.sha256((OUTPUT / 'native').read_bytes()).hexdigest()
configuration(17)
text = run([ROOT / 'scripts/gandr', 'build', APP], 'config-rejection.log', success=False)
assert 'workers must be an integer' in text
assert hashlib.sha256((OUTPUT / 'native').read_bytes()).hexdigest() == old_native
configuration(1)
run([ROOT / 'scripts/gandr', 'build', APP], 'single-worker-build.log')
process, log = start(OUTPUT / 'native')
try:
    client = peer(); assert get(client)[2] == original; client.close()
finally:
    stop(process, log)
configuration(2)
(OUT / 'checks.json').write_text(json.dumps({
    'passed': True, 'workers': 2, 'samePortRoundRobin': True, 'stickyKeepAlive': True,
    'independentGlobals': True, 'siblingProgress': True, 'timerCancellation': True,
    'gzipDeflate': True, 'brotli': bool(decoder), 'providerRejected': True,
    'invalidConfigPreservesNative': True, 'singleWorkerHtmlParity': True,
    'signalShutdown': True,
    'limits': ['single-root resumable native applications; no DB/auth or watch',
               'no throughput, scaling or crash-recovery claim'],
    'sourceSha256': {name: hashlib.sha256((ROOT/name).read_bytes()).hexdigest() for name in [
        'packages/server/transport.c', 'packages/server/native/worker_group.c',
        'packages/server/application.goose', 'packages/server/application_workers.goose',
        'packages/cli/gandr.goose', 'tests/application_workers.py']}
}, indent=2)+'\n')
print('PASS application workers: same-port routing, sticky ownership, codecs, provider gate and shutdown')

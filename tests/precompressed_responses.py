#!/usr/bin/env python3
"""One real filesystem-site build and socket trace for cached representations."""
from pathlib import Path
import gzip
import ctypes
import hashlib
import http.client
import json
import os
import shutil
import socket
import subprocess
import time

ROOT = Path(__file__).resolve().parents[1]
OUT = ROOT / 'build/precompressed-responses'
PROJECT = OUT / 'project'
PORT = json.loads((ROOT / 'config/ports.json').read_text())['tests']['regions']
OUT.mkdir(parents=True, exist_ok=True)
shutil.rmtree(PROJECT, ignore_errors=True)
(PROJECT / 'routes').mkdir(parents=True)
(PROJECT / 'build.goose').write_text('''import std;
import os;
fn main() {
    assert(write_file_atomic("build/gandr/build-selection", "profile=filesystem-site\\nroutes=routes\\nshared=components.gsx\\nprerender=/\\n"));
}
''')
(PROJECT / 'components.gsx').write_text('fn SharedNote() { return <small>Shared</small>; }\n')
prose = 'Résumé — immutable prerendered output reused across requests. ' * 128
source = PROJECT / 'routes/index.gsx'
source.write_text(f'fn Page() {{ signal count = 0; return <article><p>{prose}</p><button onClick={{() => count++}}>{{count}}</button></article>; }}\n')
(PROJECT / 'routes/live.gsx').write_text('fn Page() { signal count = 1093; return <p>Live route ' + ('long ' * 256) + '<button onClick={() => count++}>{count}</button></p>; }\n')
(PROJECT / 'routes/short.gsx').write_text('fn Page() { return <p>Short route</p>; }\n')
(PROJECT / 'routes/stateful.gsx').write_text('fn Page() { signal count = 253; signal high = true; return <p>Another live route <button onClick={() => count++}>{count}</button> {high}</p>; }\n')
(PROJECT / 'public').mkdir()
public_text = b'Filesystem public asset.\n' * 8192
(PROJECT / 'public/large.txt').write_bytes(public_text)
(PROJECT / 'public/empty.txt').write_bytes(b'')
env = {**os.environ, 'GANDR_TEST_RESULTS_DIR': 'build', 'GANDR_COMPILER_MODE': 'process'}


def run(label, *args, cwd=ROOT, success=True):
    with (OUT / f'{label}.log').open('w') as log:
        result = subprocess.run(list(map(str, args)), cwd=cwd, env=env,
                                stdout=log, stderr=subprocess.STDOUT)
    assert (result.returncode == 0) == success, (OUT / f'{label}.log').read_text()


def request(path='/', encoding='identity', tag=None):
    peer = http.client.HTTPConnection('127.0.0.1', PORT, timeout=3)
    headers = {'Accept-Encoding': encoding}
    if tag is not None:
        headers['If-None-Match'] = tag
    try:
        peer.request('GET', path, headers=headers)
        response = peer.getresponse()
        return response.status, dict(response.getheaders()), response.read()
    finally:
        peer.close()


def serve(label, check, extra_env=None):
    with socket.socket() as probe:
        assert probe.connect_ex(('127.0.0.1', PORT)) != 0, f'port {PORT} already in use'
    with (OUT / f'{label}.log').open('w') as log:
        server = subprocess.Popen([str(build / 'native'), str(PORT), '16'], cwd=build,
                                  env={**env, **(extra_env or {})}, stdout=log, stderr=subprocess.STDOUT)
        try:
            for _ in range(100):
                assert server.poll() is None, (OUT / f'{label}.log').read_text()
                try:
                    if request('/health')[0] == 200:
                        break
                except OSError:
                    time.sleep(.02)
            else:
                raise AssertionError('server did not become ready')
            check()
        finally:
            server.terminate()
            server.wait(timeout=5)
            assert server.returncode == 0, (OUT / f'{label}.log').read_text()


run('build', ROOT / 'scripts/gandr', 'build', PROJECT)
build = PROJECT / 'build/gandr'
manifest = json.loads((build / 'prerender/hosting.json').read_text())
assert manifest['precompressed'] == 2
inventory = {row['path']: row for row in manifest['files']}
actual = {path.relative_to(build / 'prerender').as_posix() for path in (build / 'prerender').rglob('*') if path.is_file() and path.name != 'hosting.json'}
assert inventory and set(inventory) == actual
assert all((build / 'prerender' / path).is_file() for path in inventory)
assert all(hashlib.sha256((build / 'prerender' / path).read_bytes()).hexdigest() == row['sha256'] and
           (build / 'prerender' / path).stat().st_size == row['bytes'] for path, row in inventory.items())
entry = next(row for row in manifest['routes'] if row['path'] == '/')
raw_path = build / 'prerender' / entry['file']
gzip_path = build / 'prerender' / entry['gzip']['file']
raw, encoded = raw_path.read_bytes(), gzip_path.read_bytes()
assert gzip.decompress(encoded) == raw
assert hashlib.sha256(raw).hexdigest() == entry['sha256']
assert hashlib.sha256(encoded).hexdigest() == entry['gzip']['sha256']
assert len(encoded) == entry['gzip']['bytes'] < len(raw)
raw_tag, gzip_tag = f'"{entry["sha256"]}"', f'"{entry["gzip"]["sha256"]}"'
assert raw_tag != gzip_tag

# The host must not silently serve a selected route from a manifest that
# declares it server-rendered.  Restore the artifact before the normal trace.
hosting_path = build / 'prerender/hosting.json'
hosting_bytes = hosting_path.read_bytes()
mode_manifest = json.loads(hosting_bytes)
next(row for row in mode_manifest['routes'] if row['path'] == '/')['mode'] = 'server'
hosting_path.write_text(json.dumps(mode_manifest) + '\n')
run('mode-mismatch', build / 'native', PORT, '16', cwd=build, success=False)
assert 'prerender route mode changed' in (OUT / 'mode-mismatch.log').read_text()
hosting_path.write_bytes(hosting_bytes)

wasm_entries = [path for path in inventory if path.endswith('.wasm')]
assert wasm_entries
wasm_path = build / 'prerender' / wasm_entries[0]
wasm_bytes = wasm_path.read_bytes()
wasm_path.unlink()
run('missing-inventory-wasm', build / 'native', PORT, '16', cwd=build, success=False)
assert 'prerender export file changed' in (OUT / 'missing-inventory-wasm.log').read_text()
wasm_path.write_bytes(wasm_bytes)

br_path = build / 'prerender' / entry['br']['file']
br = br_path.read_bytes()
br_tag = '"' + entry['br']['sha256'] + '"'
assert hashlib.sha256(br).hexdigest() == entry['br']['sha256']
assert len(br) == entry['br']['bytes'] < len(raw)
library = ctypes.CDLL('libbrotlidec.so.1')
decode_br = library.BrotliDecoderDecompress
decode_br.argtypes = [ctypes.c_size_t, ctypes.c_void_p, ctypes.POINTER(ctypes.c_size_t), ctypes.c_void_p]
decode_br.restype = ctypes.c_int
buffer = ctypes.create_string_buffer(len(raw)); size = ctypes.c_size_t(len(raw))
assert decode_br(len(br), br, ctypes.byref(size), buffer) == 1 and buffer.raw[:size.value] == raw
run('encoder-blocker-build', shutil.which('cc'), '-shared', '-fPIC',
    '-o', OUT / 'disable-brotli.so', ROOT / 'tests/transport_contexts/disable_brotli.c', '-ldl')


def cached_trace():
    # A live route cannot use Brotli in this process, while cached bytes can.
    assert request('/live', encoding='br, identity;q=0')[0] == 406
    for _ in range(2):
        status, headers, body = request(encoding='gzip, identity;q=0')
        assert status == 200 and body == encoded
        assert headers['Content-Encoding'] == 'gzip' and headers['ETag'] == gzip_tag
        assert headers['Vary'] == 'Accept-Encoding' and headers['Cache-Control'] == 'no-cache'
        assert int(headers['Content-Length']) == len(encoded)
    status, headers, body = request()
    assert status == 200 and body == raw and headers['ETag'] == raw_tag
    assert 'Content-Encoding' not in headers and headers['Vary'] == 'Accept-Encoding'
    for encoding, tag in [('identity', raw_tag), ('gzip, identity;q=0', gzip_tag)]:
        status, headers, body = request(encoding=encoding, tag=f'"unrelated", W/{tag}')
        assert status == 304 and body == b'' and headers['ETag'] == tag
        assert 'Content-Length' not in headers and headers['Vary'] == 'Accept-Encoding'
    assert request(encoding='gzip, identity;q=0', tag=raw_tag)[0] == 200
    assert request(tag='*')[0] == 304
    assert request(encoding='gzip;q=0, identity;q=0')[0] == 406
    assert request(encoding='deflate, identity;q=0')[0] == 406
    for accept in ['br, identity;q=0', 'gzip, br', '*;q=1, identity;q=0']:
        status, headers, body = request(encoding=accept)
        assert status == 200 and headers['Content-Encoding'] == 'br' and body == br
        assert headers['ETag'] == br_tag and int(headers['Content-Length']) == len(br)
    assert request(encoding='br;q=0.1, gzip;q=1, identity;q=0')[2] == encoded
    assert request(encoding='br, identity;q=0', tag=br_tag)[0] == 304
    assert request(encoding='br, identity;q=0', tag=gzip_tag)[0] == 200
    live_long = request('/live')[2]
    short = request('/short')[2]
    stateful = request('/stateful')[2]
    assert b'Live route long' in live_long and b'Short route' in short and live_long != short
    assert b'solid-state' in live_long and b'solid-state' in stateful and b'solid-state' not in short
    assert b'1093' in live_long and b'253' in stateful
    # Alternate different unprerendered documents so a reused workspace cannot
    # leave a suffix from the previous, longer render in the next response.
    assert request('/live')[2] == live_long
    assert request('/stateful')[2] == stateful
    assert request('/short')[2] == short
    assert request('/live')[2] == live_long
    status, headers, body = request('/large.txt')
    assert status == 200 and headers['Content-Type'].startswith('text/plain') and body == public_text
    status, headers, body = request('/empty.txt')
    assert status == 200 and headers['Content-Length'] == '0' and body == b''
    # Cached200/304 and encoded responses also share one persistent connection.
    peer = http.client.HTTPConnection('127.0.0.1', PORT, timeout=3)
    try:
        held = None
        for conditional, expected in [(None, 200), (gzip_tag, 304), (raw_tag, 200)]:
            headers = {'Accept-Encoding': 'gzip, identity;q=0'}
            if conditional:
                headers['If-None-Match'] = conditional
            peer.request('GET', '/', headers=headers)
            response = peer.getresponse(); body = response.read()
            assert response.status == expected and response.getheader('Connection') == 'keep-alive'
            assert body == (encoded if expected == 200 else b'')
            if held is None:
                held = peer.sock
            assert held is not None and peer.sock is held
    finally:
        peer.close()
    # Loaded immutable bytes survive sidecar removal; requests do not read or encode it.
    gzip_path.unlink(); br_path.unlink()
    assert request(encoding='gzip, identity;q=0')[2] == encoded
    assert request(encoding='br, identity;q=0')[2] == br


# Stored representations remain usable without the legacy encoder provider.
provider = build / 'gandr-gzip.so'
disabled = build / 'unused-gzip.so'
provider.rename(disabled)
try:
    serve('cached-server', cached_trace, {'LD_PRELOAD': str(OUT / 'disable-brotli.so')})
finally:
    disabled.rename(provider)
    gzip_path.write_bytes(encoded); br_path.write_bytes(br)

gzip_path.write_bytes(encoded[:-1] + bytes([encoded[-1] ^ 1]))
run('corrupt-sidecar', build / 'native', PORT, '16', cwd=build, success=False)
assert 'prerender gzip changed' in (OUT / 'corrupt-sidecar.log').read_text()
gzip_path.write_bytes(encoded)
# The optional encoder may be absent during export: keep identity/gzip only.
without_br = OUT / 'export-without-brotli'
shutil.rmtree(without_br, ignore_errors=True)
with (OUT / 'optional-encoder.log').open('w') as log:
    subprocess.run([str(build / 'native'), '--export', str(without_br)], cwd=build,
                   env={**env, 'LD_PRELOAD': str(OUT / 'disable-brotli.so')},
                   stdout=log, stderr=subprocess.STDOUT, check=True)
assert all('br' not in row for row in json.loads((without_br / 'hosting.json').read_text())['routes'])
br_path.write_bytes(br[:-1] + bytes([br[-1] ^ 1]))
run('corrupt-brotli', build / 'native', PORT, '16', cwd=build, success=False)
assert 'prerender Brotli changed' in (OUT / 'corrupt-brotli.log').read_text()
br_path.write_bytes(br)

# A source edit must regenerate the representation and invalidate the prior ETag.
source.write_text(source.read_text().replace('immutable', 'revised'))
run('rebuild', ROOT / 'scripts/gandr', 'build', PROJECT)
updated = json.loads((build / 'prerender/hosting.json').read_text())
new_entry = next(row for row in updated['routes'] if row['path'] == '/')
assert new_entry['sha256'] != entry['sha256'] and new_entry['gzip']['sha256'] != entry['gzip']['sha256'] and new_entry['br']['sha256'] != entry['br']['sha256']


def revised_trace():
    status, headers, body = request(encoding='gzip, identity;q=0', tag=gzip_tag)
    assert status == 200 and b'revised' in gzip.decompress(body)
    assert headers['ETag'] == f'"{new_entry["gzip"]["sha256"]}"'
    assert request(encoding='br, identity;q=0', tag=br_tag)[1]['ETag'] == '"' + new_entry['br']['sha256'] + '"'
    status, headers, body = request('/large.txt?download=1', encoding='gzip, identity;q=0')
    assert status == 200 and headers['Content-Encoding'] == 'gzip' and gzip.decompress(body) == public_text


serve('revised-server', revised_trace)
(OUT / 'checks.json').write_text(json.dumps({
    'passed': True, 'buildTimeGzip': True, 'exactStoredBytes': True,
    'buildTimeBrotli': True, 'noLiveBrotliEncoderRequired': True, 'noLiveGzipProviderRequired': True, 'representationETags': True,
    'conditionalGet': True, 'corruptionRejected': True, 'sourceEditInvalidates': True,
    'liveRoutesPreserved': True,
    'sourceSha256': {name: hashlib.sha256((ROOT / name).read_bytes()).hexdigest() for name in [
        'packages/server/site_application.goose', 'packages/server/transport.c',
        'packages/cli/gandr.goose', 'tests/precompressed_responses.py']},
    'limits': ['Selected complete prerendered HTML; identity/gzip/br only',
               'No component memoization, fragment stitching or throughput claim']
}, indent=2) + '\n')
print('PASS precompressed prerender delivery, variant ETags/304, invalidation and provider independence')

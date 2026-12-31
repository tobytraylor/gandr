#!/usr/bin/env python3
"""Focused real-socket proof for bounded incremental native responses."""
from pathlib import Path
import argparse
import ctypes
import gzip
import zlib
import http.client
import json
import os
import signal
import socket
import subprocess
import threading
import time

ROOT = Path(__file__).resolve().parents[1]
OUT = ROOT / 'build/stream-transport'
PORT = json.loads((ROOT / 'config/ports.json').read_text())['tests']['streams']


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument('--sanitize', action='store_true')
    args = parser.parse_args()
    OUT.mkdir(parents=True, exist_ok=True)
    subprocess.run([str(ROOT / 'scripts/goose'), 'build', '--debug', '--shared',
                    '-o', str(OUT / 'gandr-gzip.so'), str(ROOT / 'packages/server/gzip_module.goose')], cwd=ROOT, check=True)
    command = [str(ROOT / 'scripts/goose'), 'build', '--debug']
    binary = OUT / ('server-asan' if args.sanitize else 'server')
    if args.sanitize:
        wrapper = OUT / 'cc-sanitize'
        wrapper.write_text('#!/bin/sh\nexec gcc -fsanitize=address,undefined -fno-omit-frame-pointer "$@"\n')
        wrapper.chmod(0o755)
        command += ['--standalone', '--cc', str(wrapper)]
    command += ['-o', str(binary), 'tests/stream_transport/server.goose']
    subprocess.run(command, cwd=ROOT, check=True)
    env = dict(os.environ, ASAN_OPTIONS='detect_leaks=0:abort_on_error=1')
    log = (OUT / ('asan.log' if args.sanitize else 'native.log')).open('w')
    server = subprocess.Popen([str(binary), str(PORT)], cwd=ROOT, stdout=log, stderr=log, env=env)

    def get(path):
        conn = http.client.HTTPConnection('127.0.0.1', PORT, timeout=3)
        conn.request('GET', path)
        response = conn.getresponse()
        body = response.read()
        conn.close()
        return response.status, body

    def connect(path='/stream', version='HTTP/1.1', receive_buffer=None):
        peer = socket.create_connection(('127.0.0.1', PORT), timeout=3)
        if receive_buffer is not None:
            peer.setsockopt(socket.SOL_SOCKET, socket.SO_RCVBUF, receive_buffer)
        peer.sendall(f'GET {path} {version}\r\nHost: localhost\r\n\r\n'.encode())
        return peer

    def first_chunk(peer):
        wire = peer.makefile('rb')
        assert wire.readline() == b'HTTP/1.1 200 OK\r\n'
        headers = {}
        while (line := wire.readline()) != b'\r\n':
            key, value = line.decode().split(':', 1)
            headers[key.lower()] = value.strip()
        assert headers['transfer-encoding'] == 'chunked'
        size = int(wire.readline(), 16)
        body = wire.read(size)
        assert wire.read(2) == b'\r\n'
        return wire, body

    try:
        for _ in range(100):
            if server.poll() is not None:
                raise AssertionError('server failed: ' + (OUT / ('asan.log' if args.sanitize else 'native.log')).read_text())
            try:
                if get('/plain') == (200, b'ordinary reply'):
                    break
            except OSError:
                time.sleep(.02)
        else:
            raise AssertionError('server did not listen')

        # Protected requests are admitted by Goose after the C pump yields.
        base_headers = {'Content-Type': 'application/octet-stream'}
        cases = [
            ('/_gsx/rpc/test', {'X-GSX-RPC': '1'}, 404),
            ('/_gsx/rpc/test', {}, 403),
            ('/_gsx/rpc/test', {'X-GSX-RPC': '1', 'Content-Type': 'text/plain'}, 415),
            ('/_gsx/rpc/test', {'X-GSX-RPC': '1', 'Origin': 'https://elsewhere.test'}, 403),
            ('/_gandr/auth/test', {'X-Gandr-Auth': '1', 'Origin': f'http://127.0.0.1:{PORT}'}, 404),
            ('/_gandr/auth/test', {'X-Gandr-Auth': '1'}, 403),
        ]
        for path, extra, expected_status in cases:
            connection = http.client.HTTPConnection('127.0.0.1', PORT, timeout=3)
            connection.request('POST', path, body=b'', headers=base_headers | extra)
            response = connection.getresponse(); response.read()
            assert response.status == expected_status, (path, extra, response.status)
            connection.close()

        # Reject bad headers without waiting for a declared body.
        with socket.create_connection(('127.0.0.1', PORT), timeout=3) as peer:
            peer.sendall((f'POST /_gandr/auth/test HTTP/1.1\r\nHost: 127.0.0.1:{PORT}\r\n'
                          'Content-Type: application/octet-stream\r\nContent-Length: 4\r\n'
                          'X-Gandr-Auth: 1\r\nOrigin: https://elsewhere.test\r\n\r\n').encode())
            assert peer.recv(4096).startswith(b'HTTP/1.1 403')
        # Valid policy alone does not publish an incomplete body to the handler.
        with socket.create_connection(('127.0.0.1', PORT), timeout=3) as peer:
            peer.sendall((f'POST /_gandr/auth/test HTTP/1.1\r\nHost: 127.0.0.1:{PORT}\r\n'
                          'Content-Type: application/octet-stream\r\nContent-Length: 4\r\n'
                          f'X-Gandr-Auth: 1\r\nOrigin: http://127.0.0.1:{PORT}\r\n\r\nx').encode())
            peer.settimeout(.05)
            try:
                premature = peer.recv(4096)
                raise AssertionError(('incomplete body dispatched', premature))
            except socket.timeout:
                pass
            peer.settimeout(3); peer.sendall(b'xyz')
            assert peer.recv(4096).startswith(b'HTTP/1.1 404')

        def decoded(encoding, body):
            if encoding == 'gzip':
                return gzip.decompress(body)
            if encoding == 'deflate':
                return zlib.decompress(body)
            brotli = ctypes.CDLL('libbrotlidec.so.1')
            decode = brotli.BrotliDecoderDecompress
            decode.argtypes = [ctypes.c_size_t, ctypes.c_void_p, ctypes.POINTER(ctypes.c_size_t), ctypes.c_void_p]
            decode.restype = ctypes.c_int
            output = ctypes.create_string_buffer(65536); size = ctypes.c_size_t(len(output))
            assert decode(len(body), body, ctypes.byref(size), output) == 1
            return output.raw[:size.value]

        expected = ('<p>Résumé — repeated content for compression.</p>\n' * 128).encode()
        for encoding in ('gzip', 'br', 'deflate'):
            for path, content in (('/compressed', expected), ('/stream', b'<main>Shell is ready</main><p>Late result</p>')):
                connection = http.client.HTTPConnection('127.0.0.1', PORT, timeout=3)
                connection.request('GET', path, headers={'Accept-Encoding': encoding + ', identity;q=0'})
                response = connection.getresponse(); body = response.read()
                assert response.status == 200, (encoding, path, response.status, body)
                assert response.getheader('Content-Encoding') == encoding
                assert response.getheader('Vary') == 'Accept-Encoding'
                assert decoded(encoding, body) == content
                if path == '/compressed':
                    assert int(response.getheader('Content-Length')) == len(body) < len(content)
                else:
                    assert response.getheader('Transfer-Encoding') == 'chunked'
                    assert response.getheader('Content-Length') is None
                connection.close()

        for accept, status, coding in [('br;q=0, gzip;q=0', 200, None),
                                      ('zstd', 200, None),
                                      ('*;q=0', 406, None),
                                      ('gzip;q=2', 400, None),
                                      ('br;q=0.5,gzip;q=1,identity;q=0', 200, 'gzip')]:
            connection = http.client.HTTPConnection('127.0.0.1', PORT, timeout=3)
            connection.request('GET', '/compressed', headers={'Accept-Encoding':accept})
            response = connection.getresponse(); body = response.read()
            assert (response.status, response.getheader('Content-Encoding')) == (status, coding), accept
            if status == 200:
                assert (decoded(coding, body) if coding else body) == expected
            connection.close()

        # Pico parses syntax; Gandr's stricter framing/version policy remains.
        for request in [b'GET /plain HTTP/1.2\r\nHost: localhost\r\n\r\n',
                        b'GET /plain HTTP/1.1\r\nContent-Length: 0\r\nContent-Length: 0\r\n\r\n',
                        b'GET /plain HTTP/1.1\r\nTransfer-Encoding: chunked\r\n\r\n']:
            with socket.create_connection(('127.0.0.1', PORT), timeout=3) as peer:
                peer.sendall(request)
                assert peer.recv(4096).startswith(b'HTTP/1.1 400')

        for encoding in ('gzip', 'br', 'deflate'):
            with socket.create_connection(('127.0.0.1', PORT), timeout=3) as peer:
                peer.sendall(('GET /bulk HTTP/1.1\r\nHost: localhost\r\nAccept-Encoding: ' + encoding + ', identity;q=0\r\n\r\n').encode())
                assert peer.recv(4096).startswith(b'HTTP/1.1 200')
            assert get('/plain') == (200, b'ordinary reply')

        peer = connect()
        with peer, peer.makefile('rb') as wire:
            assert wire.readline() == b'HTTP/1.1 200 OK\r\n'
            headers = {}
            while (line := wire.readline()) != b'\r\n':
                key, value = line.decode().split(':', 1)
                headers[key.lower()] = value.strip()
            assert headers['transfer-encoding'] == 'chunked'
            assert 'content-length' not in headers
            first_size = int(wire.readline(), 16)
            assert wire.read(first_size) == b'<main>Shell is ready</main>'
            assert wire.read(2) == b'\r\n'
            # We have actual shell bytes while its timer/result is still pending.
            _, stats = get('/stats')
            assert json.loads(stats)['active_ops'] >= 1
            late_size = int(wire.readline(), 16)
            assert wire.read(late_size) == b'<p>Late result</p>'
            assert wire.read(2) == b'\r\n'
            assert wire.readline() == b'0\r\n'
            assert wire.readline() == b'\r\n'
            assert wire.read() == b''

        # Disconnect with pending owned work. Cancellation must still run after headers.
        peer = connect()
        assert peer.recv(4096).startswith(b'HTTP/1.1 200')
        peer.close()
        for _ in range(100):
            _, stats = get('/stats')
            state = json.loads(stats)
            if state['active_ops'] == 0 and state['output_bytes'] == 0:
                break
            time.sleep(.02)
        assert state['active_ops'] == 0 and state['output_bytes'] == 0, state

        # A stalled consumer cannot create an unbounded native output queue.
        peer = connect('/bulk')
        time.sleep(.12)
        _, stats = get('/stats')
        assert json.loads(stats)['output_bytes'] <= 17000, stats
        peer.close()

        peer = connect(version='HTTP/1.0')
        with peer:
            assert peer.recv(4096).startswith(b'HTTP/1.1 400')
        assert get('/plain') == (200, b'ordinary reply')

        # Mixed-load functional boundary: park one stream after its shell,
        # continuously drain a second busy producer, and ensure short
        # unrelated requests still complete. This detects a hang/starvation
        # without making a latency or round-robin claim.
        parked = busy = parked_wire = busy_wire = busy_reader = None
        stop_busy = threading.Event()
        busy_started = threading.Event()
        busy_count = 0
        busy_errors = []
        expected_busy = b'x' * 16384

        try:
            parked = connect('/bulk', receive_buffer=1024)
            parked_wire, parked_shell = first_chunk(parked)
            assert parked_shell == b'<main>Shell is ready</main>'
            busy = connect('/bulk')
            busy_wire, busy_shell = first_chunk(busy)
            assert busy_shell == b'<main>Shell is ready</main>'

            def drain_busy():
                nonlocal busy_count
                try:
                    while not stop_busy.is_set():
                        line = busy_wire.readline()
                        if not line:
                            if not stop_busy.is_set():
                                busy_errors.append('busy stream ended before cancellation')
                            return
                        size = int(line, 16)
                        body = busy_wire.read(size)
                        if size != 16384 or body != expected_busy or busy_wire.read(2) != b'\r\n':
                            busy_errors.append('busy stream chunk mismatch')
                            return
                        busy_count += 1
                        busy_started.set()
                except (OSError, ValueError):
                    if not stop_busy.is_set():
                        busy_errors.append('busy stream read failed')

            busy_reader = threading.Thread(target=drain_busy, daemon=True)
            busy_reader.start()
            assert busy_started.wait(3), 'busy producer did not make progress'
            busy_before = busy_count
            for _ in range(8):
                assert busy_reader.is_alive(), 'busy producer stopped during short requests'
                assert get('/plain') == (200, b'ordinary reply')
                _, stats = get('/stats')
                state = json.loads(stats)
                assert state['output_bytes'] <= 2 * 17000 + 4096, state
            assert not busy_errors and busy_count > busy_before
        finally:
            stop_busy.set()
            for peer in (parked, busy):
                if peer is not None:
                    try:
                        peer.shutdown(socket.SHUT_RDWR)
                    except OSError:
                        pass
            for wire in (parked_wire, busy_wire):
                if wire is not None:
                    wire.close()
            for peer in (parked, busy):
                if peer is not None:
                    peer.close()
            if busy_reader is not None and busy_reader.is_alive():
                busy_reader.join(timeout=3)
            assert busy_reader is None or not busy_reader.is_alive()

        # This proves cleanup followed by subsequent admission; it does not
        # claim a particular connection-slot reuse policy.
        for _ in range(100):
            _, stats = get('/stats')
            state = json.loads(stats)
            if state['active_ops'] == 0 and state['output_bytes'] == 0:
                break
            time.sleep(.02)
        assert state['active_ops'] == 0 and state['output_bytes'] == 0, state
        assert get('/plain') == (200, b'ordinary reply')
    finally:
        server.send_signal(signal.SIGTERM)
        code = server.wait(timeout=5)
        log.close()
    assert code == 0, (code, (OUT / ('asan.log' if args.sanitize else 'native.log')).read_text())
    print('PASS native gzip/br/deflate negotiation and round trips; streaming early shell, late chunk, drain, disconnect and bounded admission')


if __name__ == '__main__':
    main()

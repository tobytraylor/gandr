#!/usr/bin/env python3
"""Focused real-socket proof for bounded incremental native responses."""
from pathlib import Path
import argparse
import http.client
import json
import os
import signal
import socket
import subprocess
import time

ROOT = Path(__file__).resolve().parents[1]
OUT = ROOT / 'build/stream-transport'
PORT = json.loads((ROOT / 'config/ports.json').read_text())['tests']['streams']


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument('--sanitize', action='store_true')
    args = parser.parse_args()
    OUT.mkdir(parents=True, exist_ok=True)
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

    def connect(path='/stream', version='HTTP/1.1'):
        peer = socket.create_connection(('127.0.0.1', PORT), timeout=3)
        peer.sendall(f'GET {path} {version}\r\nHost: localhost\r\n\r\n'.encode())
        return peer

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
    finally:
        server.send_signal(signal.SIGTERM)
        code = server.wait(timeout=5)
        log.close()
    assert code == 0, (code, (OUT / ('asan.log' if args.sanitize else 'native.log')).read_text())
    print('PASS streaming transport: early shell, late chunk, drain, disconnect, bounded writes, one-shot coexistence')


if __name__ == '__main__':
    main()

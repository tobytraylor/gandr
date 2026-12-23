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
    print('PASS streaming transport: early shell, late chunk, drain, mixed busy/parked progress, disconnect, bounded writes, subsequent admission')


if __name__ == '__main__':
    main()

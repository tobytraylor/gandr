#!/usr/bin/env python3
"""Integration/load checks: one native reactor, real loopback HTTP fan-out.

Uses only Python's standard library. Not a production capacity benchmark.
"""
import asyncio
import hashlib
import json
import os
import signal
from pathlib import Path
import socket
import subprocess
import sys
import time

ROOT = Path(__file__).resolve().parents[1]
PORTS = json.loads((ROOT/'config/ports.json').read_text())['tests']
REPORT = {'checks': [], 'method': 'Local loopback integration test, one event-loop thread; no CPU isolation.'}

def check(name, ok, **evidence):
    assert ok, (name, evidence)
    REPORT['checks'].append({'name': name, 'passed': True, **evidence})
    print('PASS', name, flush=True)

async def exchange(port, path='/health', raw=None):
    reader, writer = await asyncio.open_connection('127.0.0.1', port)
    try:
        writer.write(raw if raw is not None else f'GET {path} HTTP/1.1\r\nHost: localhost\r\n\r\n'.encode())
        await writer.drain()
        response = await asyncio.wait_for(reader.read(), 6)
        head, body = response.split(b'\r\n\r\n', 1)
        lines = head.decode().split('\r\n')
        status = int(lines[0].split()[1])
        headers = dict(line.lower().split(': ', 1) for line in lines[1:])
        assert int(headers['content-length']) == len(body)
        return status, body
    finally:
        writer.close()
        try:
            await writer.wait_closed()
        except ConnectionError:
            pass

async def stats(port):
    status, body = await exchange(port, '/stats')
    assert status == 200
    return json.loads(body)

async def quiet(port):
    for _ in range(100):
        state = await stats(port)
        if state['active_connections'] == 1 and state['active_ops'] == 0 and state['blocking_inflight'] == 0:
            return state
        await asyncio.sleep(.03)
    raise AssertionError(('did not quiesce', state))

async def latency(port):
    start = time.perf_counter()
    response = await exchange(port)
    assert response == (200, b'ok')
    return (time.perf_counter() - start) * 1000

async def ready(process, port):
    for _ in range(100):
        if process.poll() is not None:
            raise AssertionError(f'reactor exited {process.returncode}')
        try:
            await exchange(port)
            return
        except (OSError, ValueError):
            await asyncio.sleep(.03)
    raise AssertionError('reactor did not start')

async def run():
    port = PORTS['reactor']
    env = dict(os.environ, UV_THREADPOOL_SIZE='4')
    binary = str(Path(sys.argv[1]).resolve()) if len(sys.argv) > 1 else str(ROOT / 'build/reactor')
    stderr_path = ROOT / 'build/reactor-test.stderr'
    with stderr_path.open('w') as errors:
        process = subprocess.Popen([binary, str(port)], cwd=ROOT, stdout=subprocess.DEVNULL, stderr=errors, env=env)
        try:
            await ready(process, port)
            baseline_threads = len(list(Path(f'/proc/{process.pid}/task').iterdir()))
            REPORT['baseline_threads'] = baseline_threads
            check('health', await exchange(port) == (200, b'ok'))
            os.kill(process.pid, signal.SIGPIPE)
            await asyncio.sleep(.01)
            check('broken-pipe signal does not terminate the server',
                  process.poll() is None and await exchange(port) == (200, b'ok'))
            start = time.perf_counter()
            status, body = await exchange(port, '/join')
            elapsed = (time.perf_counter() - start) * 1000
            check('two real HTTP backend requests overlap and join', status == 200 and json.loads(body)['total'] == 42 and 450 < elapsed < 780, elapsed_ms=elapsed)

            # All requests stay live at once; every join opens two backend sockets.
            start = time.perf_counter()
            tasks = [asyncio.create_task(exchange(port, '/join')) for _ in range(1000)]
            await asyncio.sleep(.15)
            during = await stats(port)
            threads = len(list(Path(f'/proc/{process.pid}/task').iterdir()))
            health = [await latency(port) for _ in range(12)]
            responses = await asyncio.gather(*tasks)
            elapsed = (time.perf_counter() - start) * 1000
            check('1000 concurrent joins, 2000 backend HTTP operations', all(status == 200 and json.loads(body)['total'] == 42 for status, body in responses), elapsed_ms=elapsed, during=during)
            check('network fan-out adds no OS threads', threads == baseline_threads, os_threads=threads, baseline_threads=baseline_threads)
            check('health remains responsive during backend waits', max(health) < 200, max_health_ms=max(health))
            state = await quiet(port)
            check('fan-out releases connections and tasks', state['active_ops'] == 0 and state['dropped_events'] == 0, state=state)

            check('backend failure is joined as an error', (await exchange(port, '/join-fail'))[0] == 502)
            check('absolute request deadline returns 504', (await exchange(port, '/join-timeout'))[0] == 504)
            await quiet(port)

            sockets = [await asyncio.open_connection('127.0.0.1', port) for _ in range(80)]
            for reader, writer in sockets:
                writer.write(b'GET /join HTTP/1.1\r\nHost: localhost\r\n\r\n')
                await writer.drain()
            await asyncio.sleep(.1)
            before = await stats(port)
            for reader, writer in sockets:
                writer.transport.abort()
            state = await quiet(port)
            check('disconnect cancels pending backend work', state['cancelled_ops'] > before['cancelled_ops'] and state['active_ops'] == 0, before=before, after=state)

            work = [asyncio.create_task(exchange(port, '/blocking')) for _ in range(40)]
            await asyncio.sleep(.08)
            during = await stats(port)
            health = [await latency(port) for _ in range(10)]
            results = await asyncio.gather(*work)
            statuses = [status for status, _ in results]
            check('bounded blocking pool rejects excess work', statuses.count(200) == 16 and statuses.count(503) == 24 and during['blocking_inflight'] <= 16, successes=statuses.count(200), rejected=statuses.count(503), during=during)
            check('blocking-driver simulation does not block reactor', max(health) < 200, max_health_ms=max(health), os_threads=len(list(Path(f'/proc/{process.pid}/task').iterdir())))
            await quiet(port)

            # Disconnect queued/running blocking tasks; completion must not access dead request storage.
            sockets = [await asyncio.open_connection('127.0.0.1', port) for _ in range(16)]
            for reader, writer in sockets:
                writer.write(b'GET /blocking HTTP/1.1\r\nHost: localhost\r\n\r\n')
                await writer.drain()
            await asyncio.sleep(.05)
            for reader, writer in sockets:
                writer.transport.abort()
            state = await quiet(port)
            check('late blocking completions safely drain after disconnect', state['blocking_inflight'] == 0 and state['active_ops'] == 0)

            for name, raw, expected in [
                ('conflicting lengths', b'GET /health HTTP/1.1\r\nHost: x\r\nContent-Length: 0\r\nContent-Length: 1\r\n\r\n', 400),
                ('unsupported transfer encoding', b'GET /health HTTP/1.1\r\nHost: x\r\nTransfer-Encoding: chunked\r\n\r\n', 400),
                ('oversized headers', b'GET /health HTTP/1.1\r\nX: ' + b'x' * 8200 + b'\r\n\r\n', 431),
                ('unsupported method', b'POST /health HTTP/1.1\r\nHost: x\r\nContent-Length: 0\r\n\r\n', 405),
            ]:
                check(name, (await exchange(port, raw=raw))[0] == expected)

            # A browser may open a speculative socket well before it sends HTTP.
            reader, writer = await asyncio.open_connection('127.0.0.1', port)
            await asyncio.sleep(1.7)
            writer.write(b'GET /health HTTP/1.1\r\nHost:')
            await writer.drain()
            await asyncio.sleep(.9)
            writer.write(b' localhost\r\n\r\n')
            await writer.drain()
            response = await asyncio.wait_for(reader.read(), 2)
            check('idle browser preconnections receive no unsolicited timeout and get a fresh request budget', response.startswith(b'HTTP/1.1 200') and response.endswith(b'ok'))
            writer.close(); await writer.wait_closed()

            before_idle = await stats(port)
            reader, writer = await asyncio.open_connection('127.0.0.1', port)
            response = await asyncio.wait_for(reader.read(), 11)
            after_idle = await stats(port)
            check('unused preconnections expire silently and release admission', response == b'' and
                  after_idle['idle_timeouts'] == before_idle['idle_timeouts'] + 1 and
                  after_idle['timeouts'] == before_idle['timeouts'])
            writer.close(); await writer.wait_closed()

            reader, writer = await asyncio.open_connection('127.0.0.1', port)
            writer.write(b'GET /health HTTP/1.1\r\nHost:')
            await writer.drain()
            check('partial header does not occupy reactor', await latency(port) < 200)
            await asyncio.sleep(.9)
            writer.write(b' still incomplete')
            await writer.drain()
            response = await asyncio.wait_for(reader.read(), 1)
            check('partial request has an absolute deadline that additional bytes do not extend', response.startswith(b'HTTP/1.1 504'))
            writer.close(); await writer.wait_closed()

            reader, writer = await asyncio.open_connection('127.0.0.1', port)
            writer.write(b'GET /large HTTP/1.1\r\nHost: localhost\r\n\r\n')
            await writer.drain()
            await asyncio.sleep(.1)
            check('delayed reader does not block unrelated requests', await latency(port) < 200)
            response = await reader.read()
            check('asynchronous response write retains bytes', response.endswith(b'x' * 60000))
            writer.close(); await writer.wait_closed()

            # Reuse table slots more than once; stale IDs must never hit a new frame.
            for _ in range(9):
                responses = await asyncio.gather(*(exchange(port) for _ in range(1000)))
                assert all(x == (200, b'ok') for x in responses)
            state = await quiet(port)
            check('request IDs survive slot reuse beyond 8192 requests', state['accepted'] > 8192 and state['dropped_events'] == 0, state=state)
            REPORT['final_stats'] = state
        finally:
            if process.poll() is None:
                process.terminate()
            try:
                code = process.wait(timeout=5)
            except subprocess.TimeoutExpired:
                process.kill(); process.wait(); raise
        check('SIGTERM closes the reactor without leaked libuv handles', code == 0, exit_code=code)
    errors = stderr_path.read_text()
    check('no native diagnostics', not errors, stderr=errors)

    # Separate low-capacity process proves that overload is admitted at a fixed limit.
    port = PORTS['reactorOverload']
    with stderr_path.open('a') as errors:
        process = subprocess.Popen([binary, str(port), '8'], cwd=ROOT, stdout=subprocess.DEVNULL, stderr=errors, env=env)
        sockets = []
        try:
            await ready(process, port)
            await quiet(port)
            sockets = [await asyncio.open_connection('127.0.0.1', port) for _ in range(8)]
            for reader, writer in sockets:
                writer.write(b'GET /source/hang HTTP/1.1\r\nHost: x\r\n\r\n'); await writer.drain()
            await asyncio.sleep(.05)
            try:
                await exchange(port)
                rejected = False
            except (ConnectionError, ValueError):
                rejected = True
            sockets[0][1].transport.abort()
            await asyncio.sleep(.05)
            state = await stats(port)
            check('connection admission remains bounded under overload', rejected and state['peak_connections'] == 8 and state['rejected'] >= 1, state=state)
        finally:
            for _, writer in sockets:
                writer.transport.abort()
            process.terminate()
            process.wait(timeout=5)
        check('overloaded server also shuts down cleanly', process.returncode == 0)

    port = PORTS['reactorShutdown']
    with stderr_path.open('a') as errors:
        process = subprocess.Popen([binary, str(port)], cwd=ROOT, stdout=subprocess.DEVNULL, stderr=errors, env=env)
        sockets = []
        try:
            await ready(process, port)
            for path in ['/join'] * 8 + ['/blocking'] * 8:
                reader, writer = await asyncio.open_connection('127.0.0.1', port)
                sockets.append((reader, writer))
                writer.write(f'GET {path} HTTP/1.1\r\nHost: x\r\n\r\n'.encode())
                await writer.drain()
            await asyncio.sleep(.08)
            during = await stats(port)
            check('shutdown scenario includes pending sockets and worker jobs', during['active_ops'] > 0 and during['blocking_inflight'] > 0, during=during)
            process.terminate()
            code = await asyncio.to_thread(process.wait, 5)
            check('shutdown with active tasks safely drains native lifetimes', code == 0, exit_code=code)
        finally:
            for _, writer in sockets:
                writer.transport.abort()
            if process.poll() is None:
                process.kill(); process.wait()
    check('all server processes have no native diagnostics', not stderr_path.read_text())
    REPORT['binary_sha256'] = hashlib.sha256(Path(binary).read_bytes()).hexdigest()
    REPORT['sources_sha256'] = {str(p.relative_to(ROOT)): hashlib.sha256(p.read_bytes()).hexdigest() for p in (ROOT / 'packages/server').glob('*') if p.is_file()}
    name = 'reactor-sanitizer-checks.json' if binary.endswith('-asan') else 'reactor-checks.json'
    (ROOT / 'results' / name).write_text(json.dumps(REPORT, indent=2) + '\n')

if __name__ == '__main__':
    asyncio.run(run())

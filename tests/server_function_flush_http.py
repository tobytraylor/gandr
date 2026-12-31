#!/usr/bin/env python3
"""B002: actual native HTTP and Chromium/Firefox scalar RPC flush proof."""
from pathlib import Path
import hashlib
import json
import os
import socket
import subprocess
import time
import urllib.request

ROOT = Path(__file__).resolve().parents[1]
OUT = Path(os.environ.get('GANDR_RPC_FLUSH_HTTP_OUT', ROOT / 'build/server-function-flush-http')).resolve()
GEN = OUT / 'generated'
PORTS = json.loads((ROOT / 'config/ports.json').read_text())
PORT = int(os.environ.get('GANDR_RPC_FLUSH_HTTP_PORT', PORTS['tests']['site']))
MODEL = 'rpc_flush_http_model'


def run(command, log):
    subprocess.run([str(item) for item in command], cwd=ROOT, check=True,
                   stdout=log, stderr=subprocess.STDOUT)


def main():
    assert OUT.is_relative_to(ROOT / 'build') and OUT != ROOT / 'build', OUT
    assert PORTS['reservedRange']['start'] <= PORT <= PORTS['reservedRange']['end'], PORT
    GEN.mkdir(parents=True, exist_ok=True)
    attempt = time.time_ns()
    build_log = OUT / f'build-{attempt}.log'
    with build_log.open('w') as log:
        run([ROOT / 'scripts/gsxc', ROOT / 'examples/server_functions/FlushComponent.gsx',
             '--async-view', '--functions', ROOT / 'examples/server_functions/Functions.gsx',
             '--server-functions', ROOT / 'examples/server_functions/Server.gsx',
             '--support', ROOT / 'examples/server_functions/capabilities.goose',
             '--support-namespace', 'server_function_model_support', '--async-timeout-ms', '15000',
             '--namespace', MODEL, '--out', GEN], log)
        # Adapt the canonical sample HTTP adapter, keeping model publication generated.
        page = (ROOT / 'examples/server_functions/page.goose').read_text()
        page = page.replace('namespace server_function_page;', 'namespace server_function_flush_http_page;')
        page = page.replace('server_function_model', MODEL)
        page = page.replace('../../packages/runtime/tasks', str(ROOT / 'packages/runtime/tasks'))
        page = page.replace('build/public/server-functions.wasm', str(GEN / 'client.wasm'))
        (GEN / 'server_function_flush_http_page.goose').write_text(page)
        host = (ROOT / 'tests/fixtures/server_function_flush_http_host.goose.in').read_text()
        host = host.replace('__MODEL__', MODEL).replace('__TASKS__', str(ROOT / 'packages/runtime/tasks'))
        host = host.replace('__BROWSER__', str(ROOT / 'packages/browser'))
        host = host.replace('__HTTP_POLICY__', str(ROOT / 'packages/server/native'))
        (GEN / 'runner.goose').write_text(host)
        (GEN / 'runner.build').write_text(
            f'c_sources = ["{ROOT / "packages/server/transport.c"}"];\n'
            'c_libs = ["uv", "pthread", "dl"];\n')
        run([ROOT / 'scripts/goose', 'build', '--debug', '-o', OUT / 'native', GEN / 'runner.goose'], log)
        tool = ROOT / '.tools/goose-to-wasm-v2026.6-10-linux-x64'
        run([tool / 'bin/goosew', GEN / 'client.goose', '--stdlib', tool / 'stdlib-web',
             '-O2', '--wasm-max-pages', '256', '-o', GEN / 'client.wasm'], log)
    (OUT / 'latest-build.json').write_text(json.dumps({'log': build_log.name, 'prepared': True}, indent=2) + '\n')
    if os.environ.get('GANDR_PREPARE_ONLY') == '1':
        print(f'PASS prepared B002 HTTP fixture at {OUT}')
        return
    with socket.socket() as probe:
        assert probe.connect_ex(('127.0.0.1', PORT)) != 0, f'port {PORT} already in use'
    origin = f'http://127.0.0.1:{PORT}'
    native_log = OUT / f'native-{attempt}.log'
    browser_log = OUT / f'browser-{attempt}.log'
    with native_log.open('w') as log:
        server = subprocess.Popen([str(OUT / 'native'), str(PORT)], cwd=ROOT,
                                  stdout=log, stderr=subprocess.STDOUT, start_new_session=True)
        try:
            for _ in range(100):
                assert server.poll() is None, native_log.read_text()
                try:
                    with urllib.request.urlopen(origin + '/health', timeout=1) as response:
                        if response.status == 200:
                            break
                except OSError:
                    time.sleep(.05)
            else:
                raise RuntimeError('HTTP host did not become ready: ' + native_log.read_text())
            with browser_log.open('w') as browser_output:
                subprocess.run(['node', str(ROOT / 'tests/server_function_flush_http.mjs')], cwd=ROOT,
                               env={**os.environ, 'GANDR_RPC_FLUSH_HTTP_OUT': str(OUT),
                                    'GANDR_RPC_FLUSH_HTTP_ORIGIN': origin}, check=True,
                               stdout=browser_output, stderr=subprocess.STDOUT)
        finally:
            if server.poll() is None:
                server.terminate()
                try:
                    server.wait(timeout=10)
                except subprocess.TimeoutExpired:
                    server.kill()
                    server.wait()
            assert server.returncode in (0, -15), (server.returncode, native_log.read_text())
    print(browser_log.read_text(), end='')
    sources = ['examples/server_functions/FlushComponent.gsx', 'examples/server_functions/Functions.gsx',
               'examples/server_functions/Server.gsx', 'examples/server_functions/capabilities.goose',
               'examples/server_functions/page.goose', 'packages/server/transport.c', 'packages/server/native/http_policy.goose',
               'packages/browser/solid-bridge.js', 'packages/browser/task-bridge.js',
               'tests/server_function_flush_http.py', 'tests/server_function_flush_http.mjs',
               'tests/fixtures/server_function_flush_http_host.goose.in']
    report = {'status': 'passed', 'backlog': 'B002', 'origin': origin, 'nativeStopped': True,
              'buildLog': build_log.name, 'nativeLog': native_log.name, 'browserLog': browser_log.name,
              'browserEvidence': 'browser-checks.json',
              'sourceSha256': {p: hashlib.sha256((ROOT / p).read_bytes()).hexdigest() for p in sources},
              'limits': ['Loopback controlled backend and actual browsers', 'No production deployment',
                         'No actions/onSettled, collections or dynamic owner qualification']}
    (OUT / 'qualification.json').write_text(json.dumps(report, indent=2) + '\n')
    print('PASS B002 real HTTP/browser flush proof')


if __name__ == '__main__':
    main()

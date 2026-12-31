#!/usr/bin/env python3
"""Real native event-loop proof for compiler-generated continuation work."""
from pathlib import Path
import argparse
import hashlib
import http.client
import json
import shutil
import socket
import subprocess
import time

ROOT = Path(__file__).resolve().parents[1]
parser = argparse.ArgumentParser()
parser.add_argument('--source-root', type=Path, default=ROOT)
options = parser.parse_args()
SOURCE = options.source_root.resolve()
OUT = ROOT / 'build/async-yield-http'
GEN = OUT / 'generated'
HOST = OUT / 'host'
GEN.mkdir(parents=True, exist_ok=True)
HOST.mkdir(exist_ok=True)
PORT = json.loads((ROOT / 'config/ports.json').read_text())['tests']['tasks']
source_paths = ['examples/async/While.gsx', 'examples/async/server.goose',
                'packages/compiler/async.goose', 'packages/runtime/tasks/async_tasks.goose',
                'packages/server/transport.c']
source_hashes = {name: hashlib.sha256((SOURCE / name).read_bytes()).hexdigest() for name in source_paths}
with (OUT / 'build.log').open('w') as log:
    subprocess.run([str(SOURCE / 'scripts/gsxc'), str(SOURCE / 'examples/async/While.gsx'),
                    '--async', '--async-timeout-ms', '15000', '--support',
                    str(SOURCE / 'examples/async/capabilities.goose'), '--namespace',
                    'compiled_async', '--out', str(GEN)], cwd=SOURCE, check=True,
                   stdout=log, stderr=subprocess.STDOUT)
    adapter = (SOURCE / 'examples/async/server.goose').read_text()
    assert 'import compiled_async;' in adapter
    adapter = adapter.replace('import compiled_async;', 'import compiled_async from "../generated";', 1)
    adapter = adapter.replace('from "../../packages/runtime/tasks"',
                              'from "' + str(SOURCE / 'packages/runtime/tasks') + '"')
    (HOST / 'compiled_async_server.goose').write_text(adapter)
    runner = '''import http_policy from "__HTTP_POLICY__";
import std;
import os;
import compiled_async_server;
import compiled_async from "../generated";
import async_tasks from "TASK_PATH";
namespace app = compiled_async_server;
namespace q = async_tasks;
extern fn r_start(port:i32, capacity:i32, deadline:i64, workers:i32)->i32;
extern fn r_id()->i64;
extern fn r_token()->i32;
extern fn r_status()->i32;
extern fn r_data(out:u8[>..]&);
extern fn r_timer(id:i64, token:i32, delay:i64)->bool;
extern fn r_reply(id:i64, status:i32, body:const u8[:])->bool;
extern fn r_stats(out:u8[>..]&);
extern fn r_finish()->i32;
var turns:i64=0;
var cancelled:i64=0;
fn main() {
    let argv=args(); assert(argv.len==2);
    let port,ok=parse_int(argv[1]); assert(ok && port>=5575 && port<=5599);
    assert(r_start(port as i32,64,15000,1)==0);
    var data:u8[>..]=[];
    loop {
        let kind=http_policy::next(); if kind==0 { break; }
        let id=r_id(); data.clear(); r_data(data);
        if kind==1 {
            if data=="/health" { r_reply(id,200,"ok"); continue; }
            if data=="/probe" { assert(r_timer(id,30000,1)); continue; }
            if data=="/stats" { var stats:u8[>..]=[]; r_stats(stats); r_reply(id,200,stats); continue; }
            if !app::handle(id,port as i32,data) { r_reply(id,404,"missing"); }
        } else if kind==2 {
            if r_token()==30000 {
                var pending:i64=0;
                for i in 16 { if app::requests[i].id!=0 && app::requests[i].model.outcome.status==q::PENDING { pending+=1; } }
                var out:u8[>..]=[];
                format(out,"{\\"pendingPrograms\\":",pending,",\\"continuationTurns\\":",turns,",\\"cancelled\\":",cancelled,"}");
                r_reply(id,200,out);
            } else {
                if r_token()==-2 { turns+=1; }
                app::complete(id,r_token(),r_status(),data);
            }
        } else if kind==3 {
            let slot=id%16;
            if app::requests[slot].id==id && app::requests[slot].model.outcome.status==q::PENDING { cancelled+=1; }
            app::closed(id);
        }
    }
    assert(r_finish()==0);
}
'''.replace('TASK_PATH', str(SOURCE / 'packages/runtime/tasks')).replace('__HTTP_POLICY__', str(SOURCE / 'packages/server/native'))
    (HOST / 'runner.goose').write_text(runner)
    shutil.copy2(SOURCE / 'packages/server/transport.c', HOST / 'transport.c')
    shutil.copytree(SOURCE / "packages/server/native", HOST / "native", dirs_exist_ok=True)
    shutil.copytree(SOURCE / "packages/server/third_party/picohttpparser", HOST / "third_party/picohttpparser", dirs_exist_ok=True)
    (HOST / 'runner.build').write_text('c_sources = ["transport.c"];\nc_libs = ["uv", "pthread", "dl"];\nc_flags_cc = ["-Wall", "-Wextra"];\n')
    subprocess.run([str(SOURCE / 'scripts/goose'), 'build', '--debug', '-o', str(OUT / 'native'),
                    str(HOST / 'runner.goose')], cwd=SOURCE, check=True, stdout=log, stderr=subprocess.STDOUT)


def connect(path):
    connection = http.client.HTTPConnection('127.0.0.1', PORT, timeout=15)
    connection.request('GET', path)
    return connection


def result(connection):
    response = connection.getresponse()
    body = response.read()
    connection.close()
    assert response.status == 200, (response.status, body)
    return body


def get(path):
    return result(connect(path))

# Reject a collision before starting our listener; never stop an unknown listener.
with socket.socket() as availability:
    assert availability.connect_ex(('127.0.0.1', PORT)) != 0, f'Port {PORT} already in use'
connections = []
with (OUT / 'native.log').open('w') as log:
    server = subprocess.Popen([str(OUT / 'native'), str(PORT)], cwd=OUT, stdout=log, stderr=subprocess.STDOUT)
    try:
        for _ in range(100):
            if server.poll() is not None:
                raise AssertionError((OUT / 'native.log').read_text())
            try:
                if get('/health') == b'ok':
                    break
            except OSError:
                time.sleep(.02)
        else:
            raise AssertionError('Native continuation fixture did not listen')
        connections = [connect('/compiled-async/run/1000000'), connect('/compiled-async/run/1000000')]
        probe = json.loads(get('/probe'))
        assert probe['pendingPrograms'] == 2, probe
        assert probe['continuationTurns'] > 0, probe
        for connection in connections:
            completed = json.loads(result(connection))
            assert completed['error'] == 0 and completed['value'] == 1000000, completed
        connections.clear()
        connections.append(connect('/compiled-async/run/1000000'))
        before_cancel = json.loads(get('/probe'))
        assert before_cancel['pendingPrograms'] == 1, before_cancel
        connections.pop().close()
        for _ in range(100):
            after_cancel = json.loads(get('/probe'))
            stats = json.loads(get('/stats'))
            if after_cancel['pendingPrograms'] == 0 and stats['active_ops'] == 0:
                break
            time.sleep(.02)
        else:
            raise AssertionError((after_cancel, stats))
        assert after_cancel['cancelled'] > probe['cancelled'], (probe, after_cancel)
        assert get('/health') == b'ok'
    finally:
        for connection in connections:
            connection.close()
        server.terminate()
        try:
            code = server.wait(timeout=5)
        except subprocess.TimeoutExpired:
            server.kill(); server.wait(); raise
assert code == 0, code
assert all(hashlib.sha256((SOURCE / name).read_bytes()).hexdigest() == expected for name, expected in source_hashes.items())
report = {'sourceRoot': str(SOURCE), 'sourceSha256': source_hashes, 'port': PORT,
          'nativeEventLoop': True, 'simultaneousPendingPrograms': probe['pendingPrograms'],
          'probeTimerProgress': True, 'cooperativeCompletion': True, 'disconnectCleanup': True,
          'fullSuiteRun': False, 'benchmarkTimingClaim': False}
(OUT / 'report.json').write_text(json.dumps(report, indent=2) + '\n')
print('PASS actual native continuation timers: two CPU programs, unrelated timer, completion and disconnect cleanup')

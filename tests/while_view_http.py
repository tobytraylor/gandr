#!/usr/bin/env python3
"""Focused libuv proof for generated async-view CPU continuations."""
from pathlib import Path
import argparse
import hashlib
import http.client
import json
import os
import shutil
import socket
import subprocess
import time

ROOT = Path(__file__).resolve().parents[1]
parser = argparse.ArgumentParser()
parser.add_argument("--source-root", type=Path, default=ROOT)
options = parser.parse_args()
SOURCE = options.source_root.resolve()
OUT = ROOT / "build/while-view-http"
GEN, HOST = OUT / "generated", OUT / "host"
GEN.mkdir(parents=True, exist_ok=True)
HOST.mkdir(exist_ok=True)
PORT = json.loads((ROOT / "config/ports.json").read_text())["tests"]["tasks"]
paths = ["examples/async/WhileView.gsx", "examples/async/WhileViewFunctions.gsx",
         "examples/async/signal-server.goose", "packages/compiler/async.goose",
         "packages/compiler/async_view.goose", "packages/compiler/async_owners.goose",
         "packages/server/transport.c"]
hashes = {p: hashlib.sha256((SOURCE / p).read_bytes()).hexdigest() for p in paths}
component = (SOURCE / paths[0]).read_text()
assert "signal input = 5000;" in component
component = component.replace("signal input = 5000;", "signal input = 1000000;", 1)
test_source = OUT / "Component.gsx"
test_source.write_text(component)
env = dict(os.environ, GANDR_REPO_ROOT=str(SOURCE), GANDR_PROJECT_ROOT=str(SOURCE))
with (OUT / "build.log").open("w") as log:
    subprocess.run([str(SOURCE / "scripts/gsxc"), str(test_source), "--async-view",
                    "--functions", str(SOURCE / paths[1]), "--support",
                    str(SOURCE / "examples/async/capabilities.goose"),
                    "--support-namespace", "async_support",
                    "--async-timeout-ms", "15000", "--namespace", "async_view_yield_model",
                    "--out", str(GEN)], cwd=SOURCE, env=env, check=True,
                   stdout=log, stderr=subprocess.STDOUT)
    adapter = (SOURCE / paths[2]).read_text().replace("async_signal_model", "async_view_yield_model")
    for module in GEN.glob("*.goose"):
        shutil.copy2(module, HOST / module.name)
    adapter = adapter.replace('from "../../packages/runtime/tasks"',
                              'from "' + str(SOURCE / "packages/runtime/tasks") + '"')
    (HOST / "async_signal_server.goose").write_text(adapter)
    runner = '''import http_policy from "__HTTP_POLICY__";
import std;
import os;
import async_signal_server;
import async_view_yield_model;
import async_view_yield_model_owner;
import async_tasks from "__TASKS__";
namespace app=async_signal_server; namespace q=async_tasks;
extern fn r_start(port:i32,capacity:i32,deadline:i64,workers:i32)->i32;
extern fn r_id()->i64;
extern fn r_token()->i32;
extern fn r_status()->i32;
extern fn r_data(out:u8[>..]&);
extern fn r_timer(id:i64,token:i32,delay:i64)->bool;
extern fn r_reply(id:i64,status:i32,body:const u8[:])->bool;
extern fn r_stats(out:u8[>..]&);
extern fn r_finish()->i32;
extern fn r_test_reply_attempts()->i64;
extern fn r_test_peak_continuations()->i64;
extern fn r_test_ops_at_error()->i64;
struct Input { id:i64=0,value:i64=0 }
var inputs:Input[128]; var turns:i64=0; var cancelled:i64=0;
fn main() {
    let argv=args(); assert(argv.len==2); let port,ok=parse_int(argv[1]);
    assert(ok && port>=5575 && port<=5599); assert(r_start(port as i32,64,15000,1)==0);
    var data:u8[>..]=[];
    loop {
        let kind=http_policy::next(); if kind==0 {break;} let id=r_id(); data.clear(); r_data(data);
        if kind==1 {
            if data=="/health" {r_reply(id,200,"ok");continue;}
            if data=="/probe" {assert(r_timer(id,30001,1));continue;}
            if data=="/stats" {var stats:u8[>..]=[];r_stats(stats);r_reply(id,200,stats);continue;}
            if data=="/reply-count" || data=="/max-continuations" {var count:u8[>..]=[];format(count,if data=="/reply-count" {r_test_reply_attempts()} else {r_test_peak_continuations()});r_reply(id,200,count);continue;}
            if data=="/ops-at-error" {var count:u8[>..]=[];format(count,r_test_ops_at_error());r_reply(id,200,count);continue;}
            let prefix="/compiled-async/input/";
            if starts_with(data,prefix) {
                let value,valid=parse_int(data[prefix.len..]); assert(valid);
                let slot=id%128; assert(inputs[slot].id==0);
                inputs[slot]=Input{id:id,value:value};assert(r_timer(id,30000,20));continue;
            }
            if !app::handle(id,port as i32,data) {r_reply(id,404,"missing");}
        } else if kind==2 {
            if r_token()==30001 {
                var pending:i64=0; for i in 16 {if app::frames[i].id!=0 && app::frames[i].state.status==q::PENDING {pending+=1;}}
                var body:u8[>..]=[];format(body,"{\\"pending\\":",pending,",\\"turns\\":",turns,",\\"cancelled\\":",cancelled,"}");r_reply(id,200,body);
            } else if inputs[id%128].id==id && r_token()==30000 {
                var body:u8[>..]=[];format(body,inputs[id%128].value+10);r_reply(id,200,body);
            } else {if r_token() < -1 {turns+=1;}app::complete(id,r_token(),r_status(),data);}
        } else if kind==3 {
            if inputs[id%128].id==id {inputs[id%128]=Input{};}
            let slot=id%16;if app::frames[slot].id==id && app::frames[slot].state.status==q::PENDING {cancelled+=1;}
            app::closed(id);
        }
    }
    assert(r_finish()==0);
}
'''.replace("__TASKS__", str(SOURCE / "packages/runtime/tasks")).replace('__HTTP_POLICY__', str(SOURCE / 'packages/server/native'))
    (HOST / "runner.goose").write_text(runner)
    transport = (SOURCE / "packages/server/transport.c").read_text()
    timer_head = "bool r_timer(int64_t id, int32_t token, int64_t delay_ms) {"
    assert transport.count(timer_head) == 1
    transport = transport.replace(timer_head,
        'static int64_t test_peak_continuations = 0;\n'
        'static int64_t test_continuation_attempts = 0;\n'
        'int64_t r_test_peak_continuations(void) { return test_peak_continuations; }\n' + timer_head +
        '\n    if (token < -1) { test_continuation_attempts++; if (getenv("GANDR_TEST_FAIL_CONTINUATION") || (getenv("GANDR_TEST_FAIL_CONTINUATION_AFTER_ONE") && test_continuation_attempts > 1)) return false; }', 1)
    timer_slot = "    Op *op = new_op(id, token, TIMER);\n    if (!op) return false;"
    assert transport.count(timer_slot) == 1
    transport = transport.replace(timer_slot, timer_slot + '''
    if (token < -1) {
        Conn *c = lookup(id); int64_t active = 0;
        for (int i = 0; i < OPS_PER_CONNECTION; i++)
            if (c->ops[i] && !c->ops[i]->closing && c->ops[i]->token < -1) active++;
        if (active > test_peak_continuations) test_peak_continuations = active;
    }''', 1)
    reply_head = "bool r_reply_type(int64_t id, int32_t status, int32_t mime, Bytes body) {"
    assert transport.count(reply_head) == 1
    transport = transport.replace(reply_head,
        'static int64_t test_reply_attempts = 0;\n'
        'static int64_t test_ops_at_error = -1;\n'
        'int64_t r_test_reply_attempts(void) { return test_reply_attempts; }\n' + reply_head +
        '\n    test_reply_attempts++;\n'
        '    if (status == 503) { Conn *c = lookup(id); test_ops_at_error = 0; if(c) for (int i=0; i<OPS_PER_CONNECTION; i++) if(c->ops[i] && !c->ops[i]->closing) test_ops_at_error++; }', 1)
    transport += '\nint64_t r_test_ops_at_error(void) { return test_ops_at_error; }\n'
    # Fault injection and counters exist only in this copied test transport.
    (HOST / "transport.c").write_text(transport)
    shutil.copytree(SOURCE / "packages/server/native", HOST / "native", dirs_exist_ok=True)
    shutil.copytree(SOURCE / "packages/server/third_party/picohttpparser", HOST / "third_party/picohttpparser", dirs_exist_ok=True)
    (HOST / "runner.build").write_text('c_sources = ["transport.c"];\nc_libs = ["uv", "pthread", "dl"];\nc_flags_cc = ["-Wall", "-Wextra"];\n')
    subprocess.run([str(SOURCE / "scripts/goose"), "build", "--debug", "-o", str(OUT / "native"),
                    str(HOST / "runner.goose")], cwd=SOURCE, env=env, check=True,
                   stdout=log, stderr=subprocess.STDOUT)


def connect(path):
    connection = http.client.HTTPConnection("127.0.0.1", PORT, timeout=20)
    connection.request("GET", path)
    return connection


def result(connection):
    response = connection.getresponse()
    body = response.read()
    connection.close()
    assert response.status == 200, (response.status, body)
    return body


def get(path):
    return result(connect(path))


with socket.socket() as availability:
    assert availability.connect_ex(("127.0.0.1", PORT)) != 0, f"Port {PORT} already in use"
connections = []
with (OUT / "native.log").open("w") as log:
    server = subprocess.Popen([str(OUT / "native"), str(PORT)], cwd=OUT,
                              stdout=log, stderr=subprocess.STDOUT)
    try:
        for _ in range(100):
            assert server.poll() is None, (OUT / "native.log").read_text()
            try:
                if get("/health") == b"ok": break
            except OSError: time.sleep(.02)
        else: raise AssertionError("Native async-view fixture did not listen")
        connections = [connect("/async-signals"), connect("/async-signals")]
        probe = json.loads(get("/probe"))
        assert probe["pending"] == 2 and probe["turns"] > 0, probe
        assert get("/health") == b"ok"
        for connection in connections:
            html = result(connection).decode()
            assert "2000010" in html and "3000011" in html and "5000021" in html, html[:1200]
            assert 'id="solid-state"' in html
        connections.clear()
        assert int(get("/max-continuations")) == 1, "expected one aggregate timer per owner"
        connections.append(connect("/async-signals"))
        before = json.loads(get("/probe")); assert before["pending"] == 1, before
        connections.pop().close()
        for _ in range(100):
            after = json.loads(get("/probe")); stats = json.loads(get("/stats"))
            if after["pending"] == 0 and stats["active_ops"] == 0: break
            time.sleep(.02)
        else: raise AssertionError((after, stats))
        assert after["cancelled"] > probe["cancelled"], (probe, after)
        assert get("/health") == b"ok"
    finally:
        for connection in connections: connection.close()
        server.terminate()
        try: code = server.wait(timeout=5)
        except subprocess.TimeoutExpired: server.kill(); server.wait(); raise
assert code == 0, code
for fault in ["GANDR_TEST_FAIL_CONTINUATION", "GANDR_TEST_FAIL_CONTINUATION_AFTER_ONE"]:
    with (OUT / (fault + ".log")).open("w") as log:
        server = subprocess.Popen([str(OUT / "native"), str(PORT)], cwd=OUT,
                                  env={**os.environ, fault:"1"},
                                  stdout=log, stderr=subprocess.STDOUT)
        try:
            for _ in range(100):
                assert server.poll() is None, (OUT / (fault + ".log")).read_text()
                try:
                    if get("/health") == b"ok": break
                except OSError: time.sleep(.02)
            else: raise AssertionError("Admission-failure fixture did not listen")
            replies = int(get("/reply-count"))
            connection = connect("/async-signals")
            response = connection.getresponse(); body = response.read(); connection.close()
            assert response.status == 503 and b"continuation admission failed" in body, (response.status, body)
            assert int(get("/reply-count")) == replies + 1, "failure must issue exactly one response"
            assert int(get("/ops-at-error")) == 0, "owned operations must be canceled before503"
            assert json.loads(get("/stats"))["active_ops"] == 0
        finally:
            server.terminate()
            try: code = server.wait(timeout=5)
            except subprocess.TimeoutExpired: server.kill(); server.wait(); raise
    assert code == 0, code
assert all(hashlib.sha256((SOURCE / p).read_bytes()).hexdigest() == digest for p, digest in hashes.items())
(OUT / "report.json").write_text(json.dumps({"sourceRoot":str(SOURCE), "sourceSha256":hashes,
    "componentTestCopySha256":hashlib.sha256(test_source.read_bytes()).hexdigest(), "initialInput":1000000,
    "port":PORT, "nativeEventLoop":True, "simultaneousPendingOwners":probe["pending"],
    "timerProgress":True, "completedCoherentHtml":True, "disconnectCleanup":True,
    "oneAggregateTimer":True, "admissionFailureSingle503":True,
    "deadlineCanceledBeforeFailureResponse":True,
    "transportTestCopySha256":hashlib.sha256((HOST / "transport.c").read_bytes()).hexdigest(),
    "fullSiteBuild":False, "benchmarkTimingClaim":False}, indent=2)+"\n")
print("PASS native async-view continuation timers: concurrent owners, coherent SSR, unrelated timer and disconnect cleanup")

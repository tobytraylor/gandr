#!/usr/bin/env python3
"""Standalone async whole-record mutable-local proof (native and executed Wasm)."""
from pathlib import Path
import os, shutil, subprocess, tempfile

ROOT = Path(__file__).resolve().parents[1]
TOOL = ROOT / '.tools/goose-to-wasm-v2026.6-10-linux-x64'
OUT = Path(tempfile.mkdtemp(prefix='async-mutable-record-', dir=ROOT / 'build'))
COMPILER = ROOT / 'scripts/gsxc'
REJECTION_ENV = {**os.environ, 'GANDR_PROJECT_ROOT': str(ROOT), 'GANDR_REPO_ROOT': str(ROOT)}

def compile_source(source, name):
    result = subprocess.run([str(COMPILER), str(source), '--async', '--support', str(ROOT / 'examples/async/capabilities.goose'), '--namespace', name, '--out', str(OUT / f'{name}-generated')], cwd=ROOT, env=REJECTION_ENV if COMPILER == ROOT / 'build/gsxc' else None, text=True, capture_output=True)
    assert result.returncode == 0, result.stdout + result.stderr
    model = OUT / f'{name}.goose'
    shutil.copy2(OUT / f'{name}-generated/{name}.goose', model)
    model.write_text(model.read_text().replace(str(ROOT / 'packages/runtime/tasks'), '../../packages/runtime/tasks'))

def reject(source, needle, name):
    path = OUT / f'{name}.gsx'; path.write_text(source)
    result = subprocess.run([str(COMPILER), str(path), '--async', '--support', str(ROOT / 'examples/async/capabilities.goose'), '--namespace', name, '--out', str(OUT / f'{name}-generated')], cwd=ROOT, env=REJECTION_ENV, text=True, capture_output=True)
    assert result.returncode != 0 and needle in result.stdout + result.stderr, result.stdout + result.stderr

compile_source(ROOT / 'examples/async/MutableRecord.gsx', 'mutable_record')
COMPILER = ROOT / 'build/gsxc'
reject('struct A { x: i64 } struct B { x: i64 } async fn Bad() -> i64 { var a = A { x: 1 }; a = B { x: 2 }; return 0; }\n', 'mutable local assignment type mismatch', 'reject_record_type')
reject('struct A { x: i64 } extern async fn child(id: i64) -> A; async fn Bad(id: i64) -> i64 { var a = A { x: 1 }; a = child(id); return 0; }\n', 'mutable local async assignments require await', 'reject_record_await')
shutil.copy2(ROOT / 'examples/async/capabilities.goose', OUT / 'async_support.goose')

(OUT / 'conformance.goose').write_text(r'''import std;
import mutable_record;
import async_tasks from "../../packages/runtime/tasks";
import async_tasks.async_values;
namespace q = async_tasks;
fn gather(m: mutable_record::Program&, out: q::Work[>..]&) { out.clear(); loop { let item, ok = q::take_work(m.scope); if !ok { break; } if item.kind == q::START { out.push(item); } } }
fn complete(m: mutable_record::Program&, item, value: i64) { var body: u8[>..] = []; format(body, value); assert(mutable_record::complete(m, item.ticket, 200, body)); }
fn main() {
    var work: q::Work[>..] = [];
    var m = mutable_record::begin_function(2, 0); gather(m, work); assert(work.len == 1 && work[0].request.key == 0); complete(m, work[0], 1); gather(m, work); assert(work.len == 1 && work[0].request.key == 1 && m.payloads.count >= 2); complete(m, work[0], 1); assert(m.outcome.status == q::SUCCEEDED); let result = async_values::get_text(m.payloads, m.outcome.value); assert(async_values::view(result) == "Bea π 🪿"); print("Ada π 🪿"); print(result);
    var canceled = mutable_record::begin_function(2, 5); gather(canceled, work); assert(work.len == 1 && work[0].request.key == 5); complete(canceled, work[0], 1); gather(canceled, work); assert(work.len == 1 && work[0].request.key == 6); let late = work[0].ticket; mutable_record::dispose(canceled); let cancel, has_cancel = q::take_work(canceled.scope); assert(has_cancel && (cancel.kind == q::CANCEL || cancel.kind == q::CANCEL_SCOPE)); var body: u8[>..] = []; format(body, 1); assert(!mutable_record::complete(canceled, late, 200, body));
    var retry = mutable_record::begin_function(2, 5); gather(retry, work); complete(retry, work[0], 1); gather(retry, work); complete(retry, work[0], 1); assert(retry.outcome.status == q::SUCCEEDED);
    var cap = mutable_record::begin_function(3, 0); for i in 40 { if cap.outcome.status != q::PENDING { break; } gather(cap, work); if work.len > 0 { complete(cap, work[0], 1); } } assert(cap.outcome.status == q::FAILED && cap.outcome.error.kind == q::CAPACITY && cap.payloads.count <= 64 && cap.payloads.used <= 8192 && cap.outcome.value == 0); gather(cap, work); assert(work.len == 0);
    print("PASS mutable record native/Wasm");
}
''')
native = OUT / 'native'; wasm = OUT / 'conformance.wasm'
subprocess.run([str(ROOT / 'scripts/goose'), 'build', '--debug', '-o', str(native), str(OUT / 'conformance.goose')], cwd=ROOT, check=True)
native_output = subprocess.check_output([str(native)], cwd=ROOT, text=True)
assert native_output.splitlines()[-4:] == ['Bea π 🪿', '2', 'true', 'PASS mutable record native/Wasm'], native_output
(OUT / 'native.txt').write_text(native_output)
subprocess.run([str(TOOL / 'bin/goosew'), str(OUT / 'conformance.goose'), '--stdlib', str(TOOL / 'stdlib-web'), '-O2', '--wasm-max-pages', '256', '-o', str(wasm)], cwd=ROOT, check=True)
subprocess.run(['node', str(ROOT / 'tests/async_mutable_record.mjs')], cwd=ROOT, env={**os.environ, 'GANDR_ASYNC_MUTABLE_RECORD_OUT': str(OUT)}, check=True)
print('PASS mutable record native/Wasm/JavaScript proof')

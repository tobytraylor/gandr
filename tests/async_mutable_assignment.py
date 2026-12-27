#!/usr/bin/env python3
"""Native/Wasm proof for bounded i64/bool mutable `=` reassignment."""
from pathlib import Path
import os, shutil, subprocess, tempfile
ROOT = Path(__file__).resolve().parents[1]
TOOL = ROOT / '.tools/goose-to-wasm-v2026.6-10-linux-x64'
OUT = Path(tempfile.mkdtemp(prefix='async-mutable-assignment-', dir=ROOT / 'build'))
COMPILER = ROOT / 'scripts/gsxc'
REJECTION_ENV = {**os.environ, 'GANDR_PROJECT_ROOT': str(ROOT), 'GANDR_REPO_ROOT': str(ROOT)}
def rejected(source, needle, name):
    path = OUT / (name + '.gsx'); path.write_text(source)
    result = subprocess.run([str(COMPILER), str(path), '--async', '--support', str(ROOT / 'examples/async/capabilities.goose'), '--namespace', name, '--out', str(OUT / (name + '-generated'))], cwd=ROOT, env=REJECTION_ENV, text=True, capture_output=True)
    assert result.returncode != 0 and needle in result.stdout + result.stderr, result.stdout + result.stderr
subprocess.run([str(ROOT / 'scripts/gsxc'), str(ROOT / 'examples/async/MutableAssignment.gsx'), '--async', '--support', str(ROOT / 'examples/async/capabilities.goose'), '--namespace', 'mutable_assignment', '--out', str(OUT / 'generated')], cwd=ROOT, check=True)
COMPILER = ROOT / 'build/gsxc'
rejected('extern async fn fetchNumber(id: i64) -> i64; async fn Bad(id: i64) -> i64 { var value = 0; value = fetchNumber(id); return value; }\n', 'mutable local async assignments require await', 'reject_unawaited_assignment')
rejected('async fn Bad(id: i64) -> i64 { let value = 0; value = 1; return value; }\n', 'only var locals may be reassigned', 'reject_immutable_assignment')
rejected('async fn Bad(id: i64) -> i64 { var value = false; value += 1; return 0; }\n', '+= supports i64 accumulators only', 'reject_bool_plus_assignment')
rejected('async fn Bad(id: i64) -> i64 { var value = 0; value = false; return value; }\n', 'mutable local assignment type mismatch', 'reject_assignment_type_mismatch')
rejected('async fn Bad(id: i64) -> i64 { var value = "old"; value += "new"; return 0; }\n', '+= supports i64 accumulators only', 'reject_text_plus_assignment')
model = OUT / 'mutable_assignment.goose'; shutil.copy2(OUT / 'generated/mutable_assignment.goose', model)
model.write_text(model.read_text().replace(str(ROOT / 'packages/runtime/tasks'), '../../packages/runtime/tasks'))
shutil.copy2(ROOT / 'examples/async/capabilities.goose', OUT / 'async_support.goose')
(OUT / 'conformance.goose').write_text('''import std;
import mutable_assignment;
import async_tasks from "../../packages/runtime/tasks";
namespace q = async_tasks;
fn gather(m: mutable_assignment::Program&, out: q::Work[>..]&) { out.clear(); loop { let item, ok = q::take_work(m.scope); if !ok { break; } if item.kind == q::START { out.push(item); } } }
fn main() {
    var m = mutable_assignment::begin_function(1, 3); var work: q::Work[>..] = []; gather(m, work);
    assert(work.len == 1 && work[0].request.key == 3); var body: u8[>..] = []; format(body, 30);
    assert(mutable_assignment::complete(m, work[0].ticket, 200, body)); gather(m, work);
    assert(work.len == 1 && work[0].request.key == 4); body.clear(); format(body, 40);
    assert(mutable_assignment::complete(m, work[0].ticket, 200, body));
    assert(m.outcome.status == q::SUCCEEDED && m.outcome.value == 70);
    var loop_state = mutable_assignment::begin_function(2, 5); gather(loop_state, work);
    assert(work.len == 1 && work[0].request.key == 5); body.clear(); format(body, 50); assert(mutable_assignment::complete(loop_state, work[0].ticket, 200, body)); gather(loop_state, work);
    assert(work.len == 1 && work[0].request.key == 15); body.clear(); format(body, 150); assert(mutable_assignment::complete(loop_state, work[0].ticket, 200, body)); gather(loop_state, work);
    assert(work.len == 1 && work[0].request.key == 6); body.clear(); format(body, 60); assert(mutable_assignment::complete(loop_state, work[0].ticket, 200, body)); gather(loop_state, work);
    assert(work.len == 1 && work[0].request.key == 16); body.clear(); format(body, 160); assert(mutable_assignment::complete(loop_state, work[0].ticket, 200, body));
    assert(loop_state.outcome.status == q::SUCCEEDED && loop_state.outcome.value == 310);
    var bool_state = mutable_assignment::begin_function(4, 20); gather(bool_state, work); assert(work.len == 1 && work[0].request.key == 20); body.clear(); format(body, 0); assert(mutable_assignment::complete(bool_state, work[0].ticket, 200, body)); assert(bool_state.outcome.status == q::SUCCEEDED && bool_state.outcome.value == 0);
    var plus_state = mutable_assignment::begin_function(5, 12); gather(plus_state, work); assert(work.len == 1 && work[0].request.key == 12); body.clear(); format(body, 120); assert(mutable_assignment::complete(plus_state, work[0].ticket, 200, body)); assert(plus_state.outcome.status == q::SUCCEEDED && plus_state.outcome.value == 120);
    var canceled = mutable_assignment::begin_function(1, 9); gather(canceled, work); assert(work.len == 1); let first_ticket = work[0].ticket; body.clear(); format(body, 90); assert(mutable_assignment::complete(canceled, first_ticket, 200, body)); gather(canceled, work); assert(work.len == 1 && work[0].request.key == 10); let second_ticket = work[0].ticket; mutable_assignment::dispose(canceled); body.clear(); format(body, 100); assert(!mutable_assignment::complete(canceled, second_ticket, 200, body));
    var retry = mutable_assignment::begin_function(1, 9); gather(retry, work); assert(work.len == 1 && work[0].request.key == 9); body.clear(); format(body, 90); assert(mutable_assignment::complete(retry, work[0].ticket, 200, body)); gather(retry, work); assert(work.len == 1 && work[0].request.key == 10); body.clear(); format(body, 100); assert(mutable_assignment::complete(retry, work[0].ticket, 200, body)); assert(retry.outcome.value == 190);
    print("PASS mutable i64/bool assignment native/Wasm");
}
''')
native = OUT / 'native'; wasm = OUT / 'conformance.wasm'
subprocess.run([str(ROOT / 'scripts/goose'), 'build', '--debug', '-o', str(native), str(OUT / 'conformance.goose')], cwd=ROOT, check=True)
native_output = subprocess.check_output([str(native)], cwd=ROOT, text=True); assert 'PASS mutable i64/bool assignment' in native_output
(OUT / 'native.txt').write_text(native_output)
subprocess.run([str(TOOL / 'bin/goosew'), str(OUT / 'conformance.goose'), '--stdlib', str(TOOL / 'stdlib-web'), '-O2', '--wasm-max-pages', '256', '-o', str(wasm)], cwd=ROOT, check=True)
subprocess.run(['node', str(ROOT / 'tests/async_mutable_assignment.mjs')], cwd=ROOT, env={**os.environ, 'GANDR_ASYNC_MUTABLE_ASSIGNMENT_OUT': str(OUT)}, check=True)
print('PASS mutable i64/bool assignment native/Wasm/JavaScript proof')

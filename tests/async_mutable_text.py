#!/usr/bin/env python3
"""Native, executed-Wasm and JavaScript proof for bounded string reassignment."""
from pathlib import Path
import os
import shutil
import subprocess
import tempfile

ROOT = Path(__file__).resolve().parents[1]
TOOL = ROOT / '.tools/goose-to-wasm-v2026.6-10-linux-x64'
OUT = Path(tempfile.mkdtemp(prefix='async-mutable-text-', dir=ROOT / 'build'))

def reject(source, needle, name):
    path = OUT / f'{name}.gsx'
    path.write_text(source)
    result = subprocess.run([str(ROOT / 'scripts/gsxc'), str(path), '--async', '--support', str(ROOT / 'examples/async/capabilities.goose'), '--namespace', name, '--out', str(OUT / f'{name}-generated')], cwd=ROOT, text=True, capture_output=True)
    assert result.returncode != 0 and needle in result.stdout + result.stderr, result.stdout + result.stderr

reject('async fn Bad() -> i64 { var text = "old"; text += "new"; return 0; }\n', '+= supports i64 accumulators only', 'reject_text_plus')
reject('async fn child() -> string { return "new"; } async fn Bad() -> string { var text = "old"; text = child(); return text; }\n', 'mutable local async assignments require await', 'reject_text_unawaited')

subprocess.run([str(ROOT / 'scripts/gsxc'), str(ROOT / 'examples/async/MutableText.gsx'), '--async', '--support', str(ROOT / 'examples/async/capabilities.goose'), '--namespace', 'mutable_text', '--out', str(OUT / 'generated')], cwd=ROOT, check=True)
model = OUT / 'mutable_text.goose'
shutil.copy2(OUT / 'generated/mutable_text.goose', model)
model.write_text(model.read_text().replace(str(ROOT / 'packages/runtime/tasks'), '../../packages/runtime/tasks'))
shutil.copy2(ROOT / 'examples/async/capabilities.goose', OUT / 'async_support.goose')

(OUT / 'conformance.goose').write_text('''import std;
import mutable_text;
import async_tasks from "../../packages/runtime/tasks";
import async_tasks.async_values;
namespace q = async_tasks;
fn gather(m: mutable_text::Program&, out: q::Work[>..]&) { out.clear(); loop { let item, ok = q::take_work(m.scope); if !ok { break; } if item.kind == q::START { out.push(item); } } }
fn complete(m: mutable_text::Program&, item, value: i64) { var body: u8[>..] = []; format(body, value); assert(mutable_text::complete(m, item.ticket, 200, body)); }
fn main() {
    var work: q::Work[>..] = [];
    var m = mutable_text::begin_function(2, 0); gather(m, work); assert(work.len == 1 && work[0].request.key == 0); complete(m, work[0], 1); gather(m, work); assert(work.len == 1 && work[0].request.key == 1); complete(m, work[0], 1); assert(m.outcome.status == q::SUCCEEDED); let result = async_values::get_text(m.payloads, m.outcome.value); assert(async_values::view(result) == "新しい値");
    var canceled = mutable_text::begin_function(2, 5); gather(canceled, work); assert(work.len == 1 && work[0].request.key == 5); complete(canceled, work[0], 1); gather(canceled, work); assert(work.len == 1 && work[0].request.key == 6 && canceled.payloads.count > 1); let late = work[0].ticket; mutable_text::dispose(canceled); var body: u8[>..] = []; format(body, 1); assert(!mutable_text::complete(canceled, late, 200, body));
    var retry = mutable_text::begin_function(2, 5); gather(retry, work); complete(retry, work[0], 1); gather(retry, work); complete(retry, work[0], 1); assert(retry.outcome.status == q::SUCCEEDED); let retry_result = async_values::get_text(retry.payloads, retry.outcome.value); assert(async_values::view(retry_result) == "新しい値");
    var cap = mutable_text::begin_function(3, 0); assert(cap.outcome.status == q::FAILED && cap.outcome.error.kind == q::CAPACITY);
    print("PASS mutable text native/Wasm");
}
''')

native = OUT / 'native'
wasm = OUT / 'conformance.wasm'
subprocess.run([str(ROOT / 'scripts/goose'), 'build', '--debug', '-o', str(native), str(OUT / 'conformance.goose')], cwd=ROOT, check=True)
native_output = subprocess.check_output([str(native)], cwd=ROOT, text=True)
assert native_output.splitlines() == ['古い値', '新しい値', '新しい値', '新しい値', 'PASS mutable text native/Wasm'], native_output
(OUT / 'native.txt').write_text(native_output)
subprocess.run([str(TOOL / 'bin/goosew'), str(OUT / 'conformance.goose'), '--stdlib', str(TOOL / 'stdlib-web'), '-O2', '--wasm-max-pages', '256', '-o', str(wasm)], cwd=ROOT, check=True)
subprocess.run(['node', str(ROOT / 'tests/async_mutable_text.mjs')], cwd=ROOT, env={**os.environ, 'GANDR_ASYNC_MUTABLE_TEXT_OUT': str(OUT)}, check=True)
print('PASS mutable text native/Wasm/JavaScript proof')

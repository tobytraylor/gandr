#!/usr/bin/env python3
"""Native/Wasm proof for return inside saved async loops."""
from pathlib import Path
import os, shutil, subprocess, tempfile
ROOT = Path(__file__).resolve().parents[1]
TOOL = ROOT / '.tools/goose-to-wasm-v2026.6-10-linux-x64'
OUT = Path(tempfile.mkdtemp(prefix='async-loop-return-', dir=ROOT / 'build'))
subprocess.run([str(ROOT / 'scripts/gsxc'), str(ROOT / 'examples/async/SavedLoop.gsx'), '--async', '--support', str(ROOT / 'examples/async/capabilities.goose'), '--namespace', 'saved_loop', '--out', str(OUT / 'generated')], cwd=ROOT, check=True)
model = OUT / 'saved_loop.goose'; shutil.copy2(OUT / 'generated/saved_loop.goose', model)
model.write_text(model.read_text().replace(str(ROOT / 'packages/runtime/tasks'), '../../packages/runtime/tasks'))
shutil.copy2(ROOT / 'examples/async/capabilities.goose', OUT / 'async_support.goose')
(OUT / 'conformance.goose').write_text('''import std;
import saved_loop;
import async_tasks from "../../packages/runtime/tasks";
namespace q = async_tasks;
fn gather(m: saved_loop::Program&, out: q::Work[>..]&) { out.clear(); loop { let item, ok = q::take_work(m.scope); if !ok { break; } if item.kind == q::START { out.push(item); } } }
fn complete_status(m: saved_loop::Program&, work: q::Work[>..]&, status: i32, value: i64) { var body:u8[>..]=[]; format(body,value); assert(saved_loop::complete(m,work[0].ticket,status,body)); }
fn complete(m: saved_loop::Program&, work: q::Work[>..]&, value: i64) { complete_status(m,work,200,value); }
fn main() {
    var work:q::Work[>..]=[];
    var early=saved_loop::begin_function(11,5); gather(early,work); assert(work.len==1 && work[0].request.key==5); complete(early,work,50); gather(early,work); assert(work.len==1 && work[0].request.key==6); complete(early,work,60); assert(early.outcome.status==q::SUCCEEDED && early.outcome.value==60); gather(early,work); assert(work.len==0);
    var empty=saved_loop::begin_function(13,9); gather(empty,work); assert(work.len==0 && empty.outcome.status==q::SUCCEEDED && empty.outcome.value==9);
    var unconditional=saved_loop::begin_function(14,9); gather(unconditional,work); assert(work.len==0 && unconditional.outcome.status==q::SUCCEEDED && unconditional.outcome.value==9);
    var nested=saved_loop::begin_function(15,5); gather(nested,work); assert(work.len==1 && work[0].request.key==5); complete(nested,work,50); gather(nested,work); assert(work.len==1 && work[0].request.key==6); complete(nested,work,60); assert(nested.outcome.status==q::SUCCEEDED && nested.outcome.value==60); gather(nested,work); assert(work.len==0);
    var unused=saved_loop::begin_function(12,5); gather(unused,work); assert(work.len==1 && work[0].request.key==5); complete(unused,work,50); gather(unused,work); assert(work.len==1 && work[0].request.key==6 && unused.outcome.status==q::PENDING); complete(unused,work,60); assert(unused.outcome.status==q::SUCCEEDED && unused.outcome.value==5); gather(unused,work); assert(work.len==0);
    var failed=saved_loop::begin_function(12,5); gather(failed,work); assert(work.len==1); complete(failed,work,50); gather(failed,work); assert(work.len==1); complete_status(failed,work,500,0); assert(failed.outcome.status==q::FAILED); gather(failed,work); assert(work.len==0);
    var canceled=saved_loop::begin_function(12,5); gather(canceled,work); assert(work.len==1); complete(canceled,work,50); gather(canceled,work); assert(work.len==1 && canceled.outcome.status==q::PENDING); let late=work[0].ticket; saved_loop::dispose(canceled); var late_body:u8[>..]=[]; format(late_body,60); assert(!saved_loop::complete(canceled,late,200,late_body));
    var retry=saved_loop::begin_function(12,5); gather(retry,work); assert(work.len==1 && work[0].request.key==5); complete(retry,work,50); gather(retry,work); assert(work.len==1 && work[0].request.key==6); complete(retry,work,60); assert(retry.outcome.status==q::SUCCEEDED && retry.outcome.value==5);
    print("PASS saved async return inside loops native/Wasm");
}
''')
native = OUT / 'native'; wasm = OUT / 'conformance.wasm'
subprocess.run([str(ROOT / 'scripts/goose'), 'build', '--debug', '-o', str(native), str(OUT / 'conformance.goose')], cwd=ROOT, check=True)
native_output = subprocess.check_output([str(native)], cwd=ROOT, text=True); assert 'PASS saved async return inside loops' in native_output
(OUT / 'native.txt').write_text(native_output)
subprocess.run([str(TOOL / 'bin/goosew'), str(OUT / 'conformance.goose'), '--stdlib', str(TOOL / 'stdlib-web'), '-O2', '--wasm-max-pages', '256', '-o', str(wasm)], cwd=ROOT, check=True)
subprocess.run(['node', str(ROOT / 'tests/async_loop_return.mjs')], cwd=ROOT, env={**os.environ, 'GANDR_ASYNC_LOOP_RETURN_OUT': str(OUT)}, check=True)
print('PASS saved async loop return native/Wasm proof')

#!/usr/bin/env python3
"""Standalone Program yielded-guard proof: paused frames do not run twice."""
from pathlib import Path
import subprocess

ROOT = Path(__file__).resolve().parents[1]
OUT = ROOT / "build/async-yield-guard"
OUT.mkdir(parents=True, exist_ok=True)
subprocess.run([
    str(ROOT / "scripts/gsxc"), str(ROOT / "examples/async/While.gsx"),
    "--async", "--support", str(ROOT / "examples/async/capabilities.goose"),
    "--namespace", "yield_guard", "--out", str(OUT / "generated")
], cwd=ROOT, check=True)
(OUT / "yield_guard").mkdir(exist_ok=True)
(OUT / "yield_guard/yield_guard.goose").write_text((OUT / "generated/yield_guard.goose").read_text())
(OUT / "probe.goose").write_text('''import std;
import yield_guard from "./yield_guard";
import async_tasks from "../../packages/runtime/tasks";
namespace q=async_tasks;
fn main(){
    var m=yield_guard::begin(5000);
    assert(!yield_guard::continue_work(m));
    let first,has=q::take_work(m.scope);
    assert(has && first.kind==q::CONTINUE && m.yielded);
    var paused:u8[>..]=to_bytes(m.frames[0].values);
    yield_guard::service(m); assert(to_bytes(m.frames[0].values)==paused);
    yield_guard::advance(m,m.scope.now+10); var advanced:u8[>..]=to_bytes(m.frames[0].values);
    assert(advanced.len==paused.len); for i in advanced.len { assert(advanced[i]==paused[i]); }
    yield_guard::service(m); assert(to_bytes(m.frames[0].values)==paused);
    let none,empty=q::take_work(m.scope);
    assert(yield_guard::continue_work(m));
    let second,has_second=q::take_work(m.scope); assert(has_second && second.kind==q::CONTINUE);
    yield_guard::dispose(m); assert(m.outcome.status==q::CANCELLED);
    var cancelled=yield_guard::begin(5000); let cw,ch=q::take_work(cancelled.scope); assert(ch);
    yield_guard::dispose(cancelled); assert(!yield_guard::continue_work(cancelled));
    print("PASS yielded Program guard freezes frames until drained CONTINUE and preserves cancellation");
}
''')
subprocess.run([
    str(ROOT / "scripts/goose"), "build", "--debug", "--stdlib",
    str(ROOT / ".tools/goose-v2026.6-linux-x64/stdlib"), "-o", str(OUT / "probe"),
    str(OUT / "probe.goose")
], cwd=ROOT, check=True)
output = subprocess.check_output([str(OUT / "probe")], cwd=ROOT, text=True)
assert "PASS yielded Program guard" in output
(OUT / "native.txt").write_text(output)
tool = ROOT / ".tools/goose-to-wasm-v2026.6-10-linux-x64"
subprocess.run([
    str(tool / "bin/goosew"), str(OUT / "probe.goose"), "--stdlib", str(tool / "stdlib-web"),
    "-O2", "--wasm-max-pages", "256", "-o", str(OUT / "probe.wasm")
], cwd=ROOT, check=True)
# A separate concurrent source supplies a real START completion while the CPU
# child is paused; this is deliberately standalone `--async`, not async-view.
parallel = OUT / "ParallelYield.gsx"
parallel.write_text("""extern async fn fetchNumber(id: i64) -> i64;
async fn App(id: i64) -> i64 { let value = fetchNumber(id); let count = cpu(id); return value + count; }
async fn cpu(id: i64) -> i64 { var index = 0; while index < id { index += 1; } return index; }
""")
parallel_out = OUT / "parallel-generated"
subprocess.run([str(ROOT / "scripts/gsxc"), str(parallel), "--async", "--support", str(ROOT / "examples/async/capabilities.goose"), "--namespace", "yield_parallel", "--out", str(parallel_out)], cwd=ROOT, check=True)
(OUT / "yield_parallel").mkdir(exist_ok=True)
(OUT / "yield_parallel/yield_parallel.goose").write_text((parallel_out / "yield_parallel.goose").read_text())
(OUT / "yield_parallel/async_support.goose").write_text((ROOT / "examples/async/capabilities.goose").read_text())
(OUT / "parallel_probe.goose").write_text('''import std;
import yield_parallel from "./yield_parallel";
import async_tasks from "../../packages/runtime/tasks";
namespace q=async_tasks;
fn main(){var m=yield_parallel::begin(5000);let start,ok=q::take_work(m.scope);assert(ok&&start.kind==q::START);var paused:u8[>..]=to_bytes(m.frames[1].values);var body:u8[>..]=[];format(body,17);assert(yield_parallel::complete(m,start.ticket,200,body));assert(to_bytes(m.frames[1].values)==paused);yield_parallel::service(m);assert(to_bytes(m.frames[1].values)==paused);loop{let w,has=q::take_work(m.scope);if !has{break;}if w.kind==q::CONTINUE{assert(yield_parallel::continue_work(m));}}assert(m.outcome.status==q::SUCCEEDED&&m.outcome.value==5017);print("PASS external completion cannot bypass paused CPU child");}
''')
subprocess.run([str(ROOT / "scripts/goose"), "build", "--debug", "--stdlib", str(ROOT / ".tools/goose-v2026.6-linux-x64/stdlib"), "-o", str(OUT / "parallel_probe"), str(OUT / "parallel_probe.goose")], cwd=ROOT, check=True)
parallel_output = subprocess.check_output([str(OUT / "parallel_probe")], cwd=ROOT, text=True)
assert "PASS external completion cannot bypass paused CPU child" in parallel_output
(OUT / "parallel_native.txt").write_text(parallel_output)
subprocess.run([str(tool / "bin/goosew"), str(OUT / "parallel_probe.goose"), "--stdlib", str(tool / "stdlib-web"), "-O2", "--wasm-max-pages", "256", "-o", str(OUT / "parallel_probe.wasm")], cwd=ROOT, check=True)
subprocess.run(["node", str(ROOT / "tests/async_yield_guard.mjs")], cwd=ROOT, check=True)
print(output, end="")
print(parallel_output, end="")

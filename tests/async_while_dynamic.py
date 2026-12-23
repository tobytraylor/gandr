"""Dynamic async while condition must reevaluate its temporary await slot."""
from pathlib import Path
import subprocess

ROOT = Path(__file__).resolve().parents[1]
OUT = ROOT / "build/async-while-dynamic"
TOOL = ROOT / ".tools/goose-to-wasm-v2026.6-10-linux-x64"

subprocess.run([str(ROOT / "scripts/gsxc"), str(ROOT / "examples/async/WhileDynamicCondition.gsx"),
                "--async", "--async-timeout-ms", "60000", "--support", str(ROOT / "examples/async/capabilities.goose"),
                "--namespace", "async_while_dynamic", "--out", str(OUT)], cwd=ROOT, check=True)
(OUT / "async_while_dynamic").mkdir(exist_ok=True)
(OUT / "async_while_dynamic/async_while_dynamic.goose").write_text((OUT / "async_while_dynamic.goose").read_text())
(OUT / "async_while_dynamic/async_support.goose").write_text((OUT / "async_support.goose").read_text())
(OUT / "probe.goose").write_text('''import std;
import async_while_dynamic from "./async_while_dynamic";
import async_tasks from "../../packages/runtime/tasks";
namespace q=async_tasks;
fn main(){
    var m=async_while_dynamic::begin(1); var starts:i64=0; var continuations:i64=0;
    loop { let work,ok=q::take_work(m.scope); if !ok { break; }
        if work.kind==q::START { starts+=1; let answer=if starts==1 { "1" } else { "0" }; assert(async_while_dynamic::complete(m,work.ticket,200,answer)); }
        else if work.kind==q::CONTINUE { continuations+=1; assert(async_while_dynamic::continue_work(m)); }
    }
    assert(starts==2 && m.outcome.status==q::SUCCEEDED && m.outcome.value==42);
    print("PASS dynamic async while condition reset and reevaluation");
}
''')
native = OUT / "probe"
subprocess.run([str(ROOT / "scripts/goose"), "build", "--debug", "--stdlib", str(ROOT / ".tools/goose-v2026.6-linux-x64/stdlib"), "-o", str(native), str(OUT / "probe.goose")], cwd=ROOT, check=True)
subprocess.run([str(native)], cwd=ROOT, check=True)
wasm = OUT / "probe.wasm"
subprocess.run([str(TOOL / "bin/goosew"), str(OUT / "probe.goose"), "--stdlib", str(TOOL / "stdlib-web"), "-O2", "--wasm-max-pages", "256", "-o", str(wasm)], cwd=ROOT, check=True)
subprocess.run(["node", str(ROOT / "tests/async_while_dynamic.mjs")], cwd=ROOT, env={**__import__('os').environ, "ASYNC_WHILE_DYNAMIC_WASM": str(wasm)}, check=True)
print("PASS dynamic async while native and Wasm proof")

"""Bounded standalone async while proof: native and executed Wasm continuation turns."""
from pathlib import Path
import subprocess
ROOT = Path(__file__).resolve().parents[1]
TOOL = ROOT / ".tools/goose-to-wasm-v2026.6-10-linux-x64"
OUT = ROOT / "build/async-while"
tool = ROOT / ".tools/goose-to-wasm-v2026.6-10-linux-x64"
OUT.mkdir(parents=True, exist_ok=True)
subprocess.run([str(ROOT / "scripts/gsxc"), str(ROOT / "examples/async/While.gsx"), "--async", "--async-timeout-ms", "60000", "--support", str(ROOT / "examples/async/capabilities.goose"), "--namespace", "async_while", "--out", str(OUT)], cwd=ROOT, check=True)
(OUT / "async_while").mkdir(exist_ok=True)
(OUT / "async_while/async_while.goose").write_text((OUT / "async_while.goose").read_text())
(OUT / "probe.goose").write_text('''import std;\nimport async_while from "./async_while";\nimport async_tasks from "../../packages/runtime/tasks";\nnamespace q=async_tasks;\nfn main(){var m=async_while::begin(5000);assert(m.outcome.status==q::PENDING);var turns:i64=0;loop{let w,ok=q::take_work(m.scope);if !ok{break;}if w.kind==q::CONTINUE{turns+=1;async_while::continue_work(m);}}assert(m.outcome.status==q::SUCCEEDED&&m.outcome.value==5000&&turns>0);print("PASS async while native continuation");}\n''')
subprocess.run([str(ROOT / "scripts/goose"), "build", "--debug", "--stdlib", str(ROOT / ".tools/goose-v2026.6-linux-x64/stdlib"), "-o", str(OUT / "probe"), str(OUT / "probe.goose")], cwd=ROOT, check=True)
subprocess.run([str(OUT / "probe")], cwd=ROOT, check=True)
capacity_probe = OUT / "capacity_probe.goose"
capacity_probe.write_text('''import std;\nimport async_while from "./async_while";\nimport async_tasks from "../../packages/runtime/tasks";\nnamespace q=async_tasks;\nfn main(){var m=async_while::begin(5000);let wake,ok=q::take_work(m.scope);assert(ok&&wake.kind==q::CONTINUE);for i in 64 {assert(q::enqueue(m.scope,q::Work{kind:q::START}));}async_while::continue_work(m);assert(!m.scope.active&&m.outcome.status==q::FAILED&&m.outcome.error.kind==q::CAPACITY);let cancel,has=q::take_work(m.scope);assert(has&&cancel.kind==q::CANCEL_SCOPE);print("PASS continuation queue admission fails closed");}\n''')
subprocess.run([str(ROOT / "scripts/goose"), "build", "--debug", "--stdlib", str(ROOT / ".tools/goose-v2026.6-linux-x64/stdlib"), "-o", str(OUT / "capacity_probe"), str(capacity_probe)], cwd=ROOT, check=True)
capacity_output = subprocess.check_output([str(OUT / "capacity_probe")], cwd=ROOT, text=True)
assert "PASS continuation queue admission fails closed" in capacity_output
subprocess.run([str(TOOL / "bin/goosew"), str(capacity_probe), "--stdlib", str(TOOL / "stdlib-web"), "-O2", "--wasm-max-pages", "256", "-o", str(OUT / "capacity_probe.wasm")], cwd=ROOT, check=True)
subprocess.run(["node", str(ROOT / "tests/async_while_capacity.mjs")], cwd=ROOT, check=True)
subprocess.run([str(tool / "bin/goosew"), str(OUT / "client.goose"), "--stdlib", str(tool / "stdlib-web"), "-O2", "--wasm-max-pages", "256", "-o", str(OUT / "client.wasm")], cwd=ROOT, check=True)
subprocess.run(["node", str(ROOT / "tests/async_while.mjs")], cwd=ROOT, check=True)
subprocess.run(["node", str(ROOT / "tests/async_while_stale.mjs")], cwd=ROOT, check=True)
advanced = ROOT / "build/async-while-advanced"
advanced.mkdir(parents=True, exist_ok=True)
subprocess.run([str(ROOT / "scripts/gsxc"), str(ROOT / "examples/async/WhileAdvanced.gsx"), "--async", "--async-timeout-ms", "60000", "--support", str(ROOT / "examples/async/capabilities.goose"), "--namespace", "async_while_advanced", "--out", str(advanced)], cwd=ROOT, check=True)
(advanced / "async_while_advanced").mkdir(exist_ok=True)
(advanced / "async_while_advanced/async_while_advanced.goose").write_text((advanced / "async_while_advanced.goose").read_text())
(advanced / "async_while_advanced/async_support.goose").write_text((advanced / "async_support.goose").read_text())
(advanced / "probe.goose").write_text('''import std;\nimport async_while_advanced from "./async_while_advanced";\nimport async_tasks from "../../packages/runtime/tasks";\nnamespace q=async_tasks;\nfn main(){var m=async_while_advanced::begin(3);var seen:i64=0;loop{let w,ok=q::take_work(m.scope);if !ok{break;}if w.kind==q::START{var body:u8[>..]=[];format(body,w.request.key);assert(async_while_advanced::complete(m,w.ticket,200,body));seen+=1;}else if w.kind==q::CONTINUE{async_while_advanced::continue_work(m);}}assert(seen==3&&m.outcome.status==q::SUCCEEDED&&m.outcome.value==12);print("PASS async while nested control flow and awaited locals");}\n''')
subprocess.run([str(ROOT / "scripts/goose"), "build", "--debug", "--stdlib", str(ROOT / ".tools/goose-v2026.6-linux-x64/stdlib"), "-o", str(advanced / "probe"), str(advanced / "probe.goose")], cwd=ROOT, check=True)
subprocess.run([str(advanced / "probe")], cwd=ROOT, check=True)
subprocess.run([str(TOOL / "bin/goosew"), str(advanced / "client.goose"), "--stdlib", str(TOOL / "stdlib-web"), "-O2", "--wasm-max-pages", "256", "-o", str(advanced / "client.wasm")], cwd=ROOT, check=True)
subprocess.run(["node", str(ROOT / "tests/async_while_advanced.mjs")], cwd=ROOT, check=True)
subprocess.run(["python3", str(ROOT / "tests/async_while_dynamic.py")], cwd=ROOT, check=True)
print("PASS async while native/Wasm later-turn proof")

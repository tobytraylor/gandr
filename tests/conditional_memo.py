#!/usr/bin/env python3
"""Focused native/Wasm proof for selected-branch memo dependencies."""
from pathlib import Path
import json
import subprocess

ROOT = Path(__file__).resolve().parents[1]
COMPILER = ROOT / "scripts/gsxc"
OUT = ROOT / "build/conditional-memo"
SOURCE = ROOT / "examples/reactivity/ConditionalMemo.gsx"
OUT.mkdir(parents=True, exist_ok=True)
subprocess.run([str(COMPILER), str(SOURCE), "--out", str(OUT)], check=True)
manifest = json.loads((OUT / "manifest.json").read_text())
assert manifest["fields"][-1]["deps"] == 7

# Test-only instrumentation distinguishes skipped evaluation from evaluation
# whose equal result merely suppresses the published dirty bit.
model_path = OUT / "solid_model.goose"
model = model_path.read_text()
model = model.replace(
    "fn settle(s: State&, var dirty: u64) -> u64 {",
    "var memo_evaluations: i64 = 0;\n"
    "fn memo_evaluation_count() -> i64 { return memo_evaluations; }\n"
    "fn settle(s: State&, var dirty: u64) -> u64 {",
)
model = model.replace(
    "        let next: i64 = (if (s.v0 != 0) { s.v1 } else { s.v2 });",
    "        memo_evaluations += 1;\n"
    "        let next: i64 = (if (s.v0 != 0) { s.v1 } else { s.v2 });",
)
model_path.write_text(model)
client_path = OUT / "client.goose"
client_path.write_text(client_path.read_text().replace(
    "fn main() {}",
    "export fn memo_evaluation_count() -> i64 { return solid_model::memo_evaluation_count(); }\n"
    "fn main() {}",
))

fixture = OUT / "fixture.goose"
fixture.write_text("""import std;
import os;
import solid_model;
fn main() {
    let argv = args();
    var s = solid_model::initial();
    if argv.len > 2 {
        for i in 2..argv.len {
            let event, ok = parse_int(argv[i]); assert(ok);
            solid_model::apply(s, event as i32);
        }
    }
    if argv.len > 1 {
        var image: solid_model::State[1] = [s];
        assert(write_file(argv[1], to_bytes(image)));
    }
    print(solid_model::memo_evaluation_count());
}
""")
binary = OUT / "fixture"
subprocess.run([str(ROOT / "scripts/goose"), "build", "--debug", "-o", str(binary), str(fixture)], cwd=ROOT, check=True)
initial = OUT / "state.bin"
assert subprocess.check_output([str(binary), str(initial)], cwd=ROOT, text=True).strip() == "0"
assert subprocess.check_output([str(binary), str(OUT / "inactive.bin"), "1"], cwd=ROOT, text=True).strip() == "0"
assert subprocess.check_output([str(binary), str(OUT / "active.bin"), "0"], cwd=ROOT, text=True).strip() == "1"
print("PASS native counter proves inactive branch skips memo evaluation")

tool = ROOT / ".tools/goose-to-wasm-v2026.6-10-linux-x64"
subprocess.run([
    str(tool / "bin/goosew"), str(OUT / "client.goose"),
    "--stdlib", str(tool / "stdlib-web"), "-O2", "-o", str(OUT / "app.wasm")
], cwd=ROOT, check=True)
subprocess.run(["node", str(ROOT / "tests/conditional_memo.mjs")], cwd=ROOT, check=True)
print("PASS conditional memo client compiles to Wasm and skips inactive evaluation")

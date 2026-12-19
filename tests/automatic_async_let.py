#!/usr/bin/env python3
"""Native/Wasm proof that pure intermediate derivations do not block siblings."""
from pathlib import Path
import subprocess

ROOT = Path(__file__).resolve().parents[1]
OUT = ROOT / "build" / "automatic-async-let"
GEN = OUT / "generated"
COMPILE = OUT / "compile"
OUT.mkdir(parents=True, exist_ok=True)
source = OUT / "Requests.gsx"
source.write_text('''extern async fn fetchNumber(id: i64) -> i64;
async fn loadPair(id: i64) -> i64 {
    let first = fetchNumber(id);
    let formatted = first * 2;
    let second = fetchNumber(id + 1);
    return formatted + second;
}
async fn App(id: i64) -> i64 { return loadPair(id); }
''')
subprocess.run([str(ROOT / "scripts/gsxc"), str(source), "--async", "--support",
                str(ROOT / "examples/async/capabilities.goose"), "--namespace", "automatic_let",
                "--out", str(GEN)], cwd=ROOT, check=True)
(COMPILE / "model").mkdir(parents=True, exist_ok=True)
(COMPILE / "support").mkdir(parents=True, exist_ok=True)
model = (GEN / "automatic_let.goose").read_text().replace(
    "import async_support;", 'import async_support from "../support";')
(COMPILE / "model/automatic_let.goose").write_text(model)
(COMPILE / "support/async_support.goose").write_text(
    (ROOT / "examples/async/capabilities.goose").read_text())
fixture = OUT / "fixture.goose"
fixture.write_text('''import std;
import os;
import automatic_let from "./compile/model";
import async_tasks from "../../packages/runtime/tasks";
import async_tasks.async_frames;
import async_support from "./compile/support";
namespace q = async_tasks;
namespace f = async_frames;
fn drain<P>(m: P&, tokens: q::Token[8]&, count: i64&, trace: u8[>..]&) {
    loop { let work, ok = q::take_work(m.scope); if !ok { break; }
        if work.kind == q::START { tokens[count] = work.ticket; count++; format(trace, work.request.key, ","); }
    }
}
fn main() {
    var m = automatic_let::begin(10); var tokens: q::Token[8] = [q::Token{};8]; var count: i64 = 0; var trace: u8[>..] = [];
    drain(m, tokens, count, trace); assert(count == 2); assert(trace == "10,11,");
    assert(automatic_let::complete(m, tokens[0], 200, "3"));
    assert(automatic_let::complete(m, tokens[1], 200, "4"));
    assert(m.outcome.status == q::SUCCEEDED && m.outcome.value == 10);
    assert(write_file("build/automatic-async-let/trace.txt", trace));
    print(m.outcome.value);
}
''')
native = OUT / "fixture"
subprocess.run([str(ROOT / "scripts/goose"), "build", "--debug", "-o", str(native), str(fixture)], cwd=ROOT, check=True)
assert subprocess.check_output([str(native)], cwd=ROOT, text=True).strip() == "10"
tool = ROOT / ".tools/goose-to-wasm-v2026.6-10-linux-x64"
subprocess.run([str(tool / "bin/goosew"), str(fixture), "--stdlib", str(tool / "stdlib-web"), "-O2", "-o", str(OUT / "fixture.wasm")], cwd=ROOT, check=True)
print("PASS automatic pure intermediate keeps both async starts before first completion; native result 10 and Wasm built")

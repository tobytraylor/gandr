#!/usr/bin/env python3
"""Build the B286 imported flat-record result proof."""
from pathlib import Path
import os
import subprocess

ROOT = Path(__file__).resolve().parents[1]
OUT = ROOT / "build/imported-record"
TOOL = ROOT / ".tools/goose-to-wasm-v2026.6-10-linux-x64"
OUT.mkdir(parents=True, exist_ok=True)
source = ROOT / "examples/modules/record-result/App.gsx"
subprocess.run([str(ROOT / "scripts/gsxc"), str(source), "--namespace", "imported_record_model", "--out", str(OUT)], cwd=ROOT, check=True)
package = os.path.relpath(source.parent / "helpers", OUT)
(OUT / "conformance.goose").write_text(f'''import std;
import metrics from "{package}";
import imported_record_model;
namespace model = imported_record_model;
fn main() {{
    var state = model::initial(); assert(model::valid(state)); assert(state.v1.total==2 && state.v1.positive==1);
    var html:u8[>..]=[]; model::html(html,state); assert(find(html,">2<")>=0 && find(html,">true<")>=0); print("initial:"); print(html); print("\\n");
    assert(model::apply(state,0)!=0); assert(state.v1.total==3 && state.v1.positive==1); html.clear(); model::html(html,state); assert(find(html,">3<")>=0 && find(html,">true<")>=0); print("updated:"); print(html); print("\\n");
    assert(model::apply(state,1)!=0); assert(state.v1.total==0 && state.v1.positive==0); html.clear(); model::html(html,state); assert(find(html,">0<")>=0 && find(html,">false<")>=0); print("zero:"); print(html); print("\\n");
}}
''')
native = subprocess.run([str(ROOT / "scripts/goose"), "build", "--debug", "-o", str(OUT / "conformance"), str(OUT / "conformance.goose")], cwd=ROOT, check=True, capture_output=True, text=True)
run = subprocess.run([str(OUT / "conformance")], cwd=ROOT, check=True, capture_output=True, text=True)
(OUT / "native.stdout").write_text(run.stdout)
subprocess.run([str(TOOL / "bin/goosew"), str(OUT / "conformance.goose"), "--stdlib", str(TOOL / "stdlib-web"), "-O2", "--wasm-max-pages", "256", "-o", str(OUT / "conformance.wasm")], cwd=ROOT, check=True)
subprocess.run([str(TOOL / "bin/goosew"), str(OUT / "client.goose"), "--stdlib", str(TOOL / "stdlib-web"), "-O2", "--wasm-max-pages", "256", "-o", str(OUT / "client.wasm")], cwd=ROOT, check=True)
subprocess.run(["node", str(ROOT / "tests/imported_record.mjs")], cwd=ROOT, check=True)

# Isolated call-count proof: the helper is deliberately noisy here, while the
# canonical teaching example remains clean. Rendering does not invoke the
# derived helper; only initial computation and two changed source values do.
CALL_OUT = ROOT / "build/imported-record-calls"
CALL_OUT.mkdir(parents=True, exist_ok=True)
call_root = CALL_OUT / "project"; (call_root / "helpers").mkdir(parents=True, exist_ok=True)
(call_root / "App.gsx").write_text(source.read_text())
(call_root / "helpers/metrics.goose").write_text('''namespace metrics;
struct Summary { total: i64, positive: bool }
fn summarize(value: i64) -> Summary { print("foreign-call\\n"); return Summary { total: value, positive: value > 0 }; }
''')
call_model = CALL_OUT
subprocess.run([str(ROOT / "scripts/gsxc"), str(call_root / "App.gsx"), "--namespace", "imported_record_calls_model", "--out", str(call_model)], cwd=ROOT, check=True)
call_package = "./" + os.path.relpath(call_root / "helpers", CALL_OUT)
(CALL_OUT / "conformance.goose").write_text(f'''import std;
import metrics from "{call_package}";
import imported_record_calls_model;
namespace model = imported_record_calls_model;
fn main() {{ var state=model::initial(); var html:u8[>..]=[]; model::html(html,state); print("render\\n"); model::html(html,state); assert(model::apply(state,0)!=0); html.clear(); model::html(html,state); assert(model::apply(state,1)!=0); html.clear(); model::html(html,state); assert(model::apply(state,1)==0); html.clear(); model::html(html,state); }}
''')
subprocess.run([str(ROOT / "scripts/goose"), "build", "--debug", "-o", str(CALL_OUT / "conformance"), str(CALL_OUT / "conformance.goose")], cwd=ROOT, check=True)
call_native = subprocess.run([str(CALL_OUT / "conformance")], cwd=ROOT, check=True, capture_output=True, text=True)
(CALL_OUT / "native.stdout").write_text(call_native.stdout)
subprocess.run([str(TOOL / "bin/goosew"), str(CALL_OUT / "conformance.goose"), "--stdlib", str(TOOL / "stdlib-web"), "-O2", "--wasm-max-pages", "256", "-o", str(CALL_OUT / "conformance.wasm")], cwd=ROOT, check=True)
subprocess.run(["node", str(ROOT / "tests/imported_record_calls.mjs")], cwd=ROOT, check=True)
print("PASS imported flat-record Goose package result native/Wasm build")
subprocess.run(["python3", str(ROOT / "tests/imported_record.py")], cwd=ROOT, check=True)

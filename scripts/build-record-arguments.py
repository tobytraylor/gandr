#!/usr/bin/env python3
"""Build and run the B293 imported flat-record argument proof."""
from pathlib import Path
import os
import subprocess

ROOT = Path(__file__).resolve().parents[1]
OUT = ROOT / "build/record-arguments"
TOOL = ROOT / ".tools/goose-to-wasm-v2026.6-10-linux-x64"
OUT.mkdir(parents=True, exist_ok=True)
source = ROOT / "examples/modules/record-args/App.gsx"
subprocess.run([str(ROOT / "scripts/gsxc"), str(source), "--namespace", "record_arguments_model", "--out", str(OUT)], cwd=ROOT, check=True)
generated = (OUT / "record_arguments_model.goose").read_text()
assert generated.count("summaries::summarize(") == 1, "record helper must be called exactly once by its adapter"
assert generated.count("summaries::make(") == 1, "record-producing helper must be called exactly once by its adapter"
package = os.path.relpath(source.parent / "helpers", OUT)
(OUT / "conformance.goose").write_text(f'''import std;
import summaries from "{package}";
import record_arguments_model;
namespace model = record_arguments_model;
fn main() {{
    var state = model::initial(); assert(model::valid(state));
    assert(state.v1.total == 2 && state.v2.total == 3 && state.v2.positive == 1 && state.v3 == 3);
    var html:u8[>..]=[]; model::html(html,state); print("initial:"); print(html); print("\\n");
    assert(model::apply(state,0)!=0); assert(state.v2.total == 4 && state.v3 == 4);
    html.clear(); model::html(html,state); print("increment:"); print(html); print("\\n");
    assert(model::apply(state,1)!=0); assert(state.v2.total == 1 && state.v3 == 1 && state.v1.positive == 0 && state.v2.positive == 0);
    html.clear(); model::html(html,state); print("zero:"); print(html); print("\\n");
    assert(model::apply(state,1)==0); html.clear(); model::html(html,state); print("repeat:"); print(html); print("\\n");
}}
''')
native = subprocess.run([str(ROOT / "scripts/goose"), "build", "--debug", "-o", str(OUT / "conformance"), str(OUT / "conformance.goose")], cwd=ROOT, check=True, capture_output=True, text=True)
run = subprocess.run([str(OUT / "conformance")], cwd=ROOT, check=True, capture_output=True, text=True)
(OUT / "native.stdout").write_text(run.stdout)
subprocess.run([str(TOOL / "bin/goosew"), str(OUT / "conformance.goose"), "--stdlib", str(TOOL / "stdlib-web"), "-O2", "--wasm-max-pages", "256", "-o", str(OUT / "conformance.wasm")], cwd=ROOT, check=True)
subprocess.run([str(TOOL / "bin/goosew"), str(OUT / "client.goose"), "--stdlib", str(TOOL / "stdlib-web"), "-O2", "--wasm-max-pages", "256", "-o", str(OUT / "client.wasm")], cwd=ROOT, check=True)
(OUT / "snapshot.goose").write_text('''import std; import os; import record_arguments_model; import summaries from "__PACKAGE__";
namespace model = record_arguments_model;
fn main() { var state=model::initial(); var html:u8[>..]=[]; model::html(html,state); let argv=args(); assert(argv.len>2); var image:model::State[1]=[state]; assert(write_file(argv[1],bytes_of(image))); assert(write_file(argv[2],html)); }
'''.replace("__PACKAGE__", package))
subprocess.run([str(ROOT / "scripts/goose"), "build", "--debug", "-o", str(OUT / "snapshot"), str(OUT / "snapshot.goose")], cwd=ROOT, check=True)
subprocess.run([str(OUT / "snapshot"), str(OUT / "initial-state.bin"), str(OUT / "initial.html")], cwd=ROOT, check=True)
subprocess.run(["node", str(ROOT / "tests/imported_record_arguments.mjs")], cwd=ROOT, check=True)

# Build-only noisy copy proves actual call behavior without polluting the
# public source example or its output.
CALL = ROOT / "build/record-arguments-calls"
CALL_ROOT = CALL / "project"
(CALL_ROOT / "helpers").mkdir(parents=True, exist_ok=True)
import shutil
shutil.copy2(source, CALL_ROOT / "App.gsx")
noisy = (source.parent / "helpers/summaries.goose").read_text().replace(
    'fn total(value: Summary) -> i64 {\n',
    'fn total(value: Summary) -> i64 {\n    print("total-call\\n");\n')
(CALL_ROOT / "helpers/summaries.goose").write_text(noisy)
subprocess.run([str(ROOT / "scripts/gsxc"), str(CALL_ROOT / "App.gsx"), "--namespace", "record_arguments_calls_model", "--out", str(CALL)], cwd=ROOT, check=True)
call_package = "./" + os.path.relpath(CALL_ROOT / "helpers", CALL)
(CALL / "conformance.goose").write_text(f'''import std;
import summaries from "{call_package}";
import record_arguments_calls_model;
namespace model = record_arguments_calls_model;
fn main() {{ var state=model::initial(); var html:u8[>..]=[]; model::html(html,state);
assert(model::apply(state,0)!=0); html.clear(); model::html(html,state);
assert(model::apply(state,1)!=0); html.clear(); model::html(html,state);
assert(model::apply(state,1)==0); html.clear(); model::html(html,state); }}
''')
subprocess.run([str(ROOT / "scripts/goose"), "build", "--debug", "-o", str(CALL / "conformance"), str(CALL / "conformance.goose")], cwd=ROOT, check=True)
call_run = subprocess.run([str(CALL / "conformance")], cwd=ROOT, check=True, capture_output=True, text=True)
(CALL / "native.stdout").write_text(call_run.stdout)
assert call_run.stdout.count("total-call") == 3
subprocess.run([str(TOOL / "bin/goosew"), str(CALL / "conformance.goose"), "--stdlib", str(TOOL / "stdlib-web"), "-O2", "--wasm-max-pages", "256", "-o", str(CALL / "conformance.wasm")], cwd=ROOT, check=True)
subprocess.run(["node", str(ROOT / "tests/imported_record_arguments_calls.mjs")], cwd=ROOT, check=True)
print("PASS imported flat-record helper arguments native/Wasm proof")

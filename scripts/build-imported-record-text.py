"""Build the bounded Goose u8[..N] imported-record result proof."""
from pathlib import Path
import os
import shutil
import subprocess

ROOT = Path(__file__).resolve().parents[1]
OUT = ROOT / "build/imported-record-text"
TOOL = ROOT / ".tools/goose-to-wasm-v2026.6-10-linux-x64"
OUT.mkdir(parents=True, exist_ok=True)
source = ROOT / "examples/modules/record-text/App.gsx"
subprocess.run([str(ROOT / "scripts/gsxc"), str(source), "--namespace", "imported_record_text_model", "--out", str(OUT)], cwd=ROOT, check=True)
package = os.path.relpath(source.parent / "helpers", OUT)
(OUT / "conformance.goose").write_text(f'''import std;
import people from "{package}";
import imported_record_text_model;
fn main() {{
    var state=imported_record_text_model::initial(); assert(imported_record_text_model::valid(state));
    var html:u8[>..]=[]; imported_record_text_model::html(html,state); assert(find(html,"Gandr")>=0 && find(html,">2<")>=0); print("initial:",html,"\\n");
    assert(imported_record_text_model::apply(state,0)!=0); html.clear(); imported_record_text_model::html(html,state); assert(find(html,"Ada1")>=0 && find(html,">3<")>=0); print("updated:",html,"\\n");
}}
''')
(OUT / "state.goose").write_text(f'''import std;
import people from "{package}";
import imported_record_text_model;
fn main() {{ let state=imported_record_text_model::initial(); assert(imported_record_text_model::valid(state)); let image:imported_record_text_model::State[1]=[state]; print(bytes_of(image)); }}
''')
(OUT / "updated-state.goose").write_text(f'''import std;
import people from "{package}";
import imported_record_text_model;
fn main() {{ var state=imported_record_text_model::initial(); assert(imported_record_text_model::apply(state,0)!=0); assert(imported_record_text_model::valid(state)); let image:imported_record_text_model::State[1]=[state]; print(bytes_of(image)); }}
''')
subprocess.run([str(ROOT / "scripts/goose"), "build", "--debug", "-o", str(OUT / "conformance"), str(OUT / "conformance.goose")], cwd=ROOT, check=True)
native = subprocess.run([str(OUT / "conformance")], cwd=ROOT, check=True, capture_output=True, text=True)
(OUT / "native.stdout").write_text(native.stdout)
subprocess.run([str(ROOT / "scripts/goose"), "build", "--debug", "-o", str(OUT / "state"), str(OUT / "state.goose")], cwd=ROOT, check=True)
state = subprocess.run([str(OUT / "state")], cwd=ROOT, check=True, capture_output=True)
# Goose print appends its normal line terminator; remove only that framing byte
# from the otherwise raw state image.
assert state.stdout.endswith(b"\n")
(OUT / "ready.bin").write_bytes(state.stdout[:-1])
subprocess.run([str(ROOT / "scripts/goose"), "build", "--debug", "-o", str(OUT / "updated-state"), str(OUT / "updated-state.goose")], cwd=ROOT, check=True)
updated = subprocess.run([str(OUT / "updated-state")], cwd=ROOT, check=True, capture_output=True)
assert updated.stdout.endswith(b"\n")
(OUT / "updated.bin").write_bytes(updated.stdout[:-1])
subprocess.run([str(TOOL / "bin/goosew"), str(OUT / "conformance.goose"), "--stdlib", str(TOOL / "stdlib-web"), "-O2", "--wasm-max-pages", "256", "-o", str(OUT / "conformance.wasm")], cwd=ROOT, check=True)
subprocess.run([str(TOOL / "bin/goosew"), str(OUT / "client.goose"), "--stdlib", str(TOOL / "stdlib-web"), "-O2", "--wasm-max-pages", "256", "-o", str(OUT / "client.wasm")], cwd=ROOT, check=True)
print(native.stdout, end="")
print("PASS imported bounded text record native/Wasm artifacts")

public = ROOT / "build/public/imported-record-text.wasm"
public.parent.mkdir(parents=True, exist_ok=True)
shutil.copyfile(OUT / "client.wasm", public)
page = (ROOT / "examples/text/page.goose.in").read_text().replace("__MODEL__", "imported_record_text_model").replace("__SLUG__", "imported-record-text").replace("Gandr text example", "Gandr imported record text example")
(OUT / "imported_record_text_model_page.goose").write_text(page)

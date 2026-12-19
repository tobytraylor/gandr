#!/usr/bin/env python3
"""Build the source-backed nested-record draft example and its native proof."""
from pathlib import Path
import shutil
import subprocess

ROOT = Path(__file__).resolve().parents[1]
OUT = ROOT / "build/nested-draft"
OUT.mkdir(parents=True, exist_ok=True)
(OUT / "model").mkdir(parents=True, exist_ok=True)
(ROOT / "build/public").mkdir(parents=True, exist_ok=True)

subprocess.run([
    str(ROOT / "scripts/gsxc"), str(ROOT / "examples/records/NestedDraft.gsx"),
    "--root", "App", "--namespace", "nested_draft_model", "--out", str(OUT / "model"),
], cwd=ROOT, check=True)
for generated in (OUT / "model").iterdir():
    if generated.is_file():
        shutil.copy2(generated, OUT / generated.name)

page = (ROOT / "examples/text/page.goose.in").read_text()
page = page.replace("__MODEL__", "nested_draft_model").replace("__SLUG__", "nested-draft").replace("Gandr text example", "Gandr nested draft example")
(OUT / "nested_draft_model_page.goose").write_text(page)

(OUT / "conformance.goose").write_text('''import std;
import os;
import nested_draft_model;
fn main() {
    var state = nested_draft_model::initial();
    var html: u8[>..] = [];
    nested_draft_model::html(html, state);
    assert(find(html, "Denver") >= 0);
    assert(find(html, "false") >= 0);
    assert(find(html, "data-gs-text=\\\"2\\\">0</span>") >= 0);
    assert(write_file("build/nested-draft/initial.html", html));
    var initial: nested_draft_model::State[1] = [state];
    assert(write_file("build/nested-draft/initial.bin", bytes_of(initial)));
    assert(nested_draft_model::apply(state, 0) != 0);
    html.clear(); nested_draft_model::html(html, state);
    assert(find(html, "Boulder") >= 0);
    assert(find(html, "true") >= 0);
    assert(find(html, "data-gs-text=\\\"2\\\">1</span>") >= 0);
    assert(write_file("build/nested-draft/update-1.html", html));
    assert(nested_draft_model::apply(state, 0) != 0);
    html.clear(); nested_draft_model::html(html, state);
    assert(find(html, "Boulder") >= 0);
    assert(find(html, "data-gs-text=\\\"2\\\">2</span>") >= 0);
    assert(write_file("build/nested-draft/update-2.html", html));
    print("PASS nested draft update Denver→Boulder and visits 0→1→2");
}
''')

native = OUT / "conformance"
subprocess.run([str(ROOT / "scripts/goose"), "build", "--debug", "-o", str(native), str(OUT / "conformance.goose")], cwd=ROOT, check=True)
native_output = subprocess.check_output([str(native)], cwd=ROOT, text=True)
(OUT / "native-output.txt").write_text(native_output)
print(native_output, end="")

tool = ROOT / ".tools/goose-to-wasm-v2026.6-10-linux-x64"
subprocess.run([
    str(tool / "bin/goosew"), str(OUT / "model/client.goose"), "--stdlib", str(tool / "stdlib-web"),
    "-O2", "--wasm-max-pages", "256", "-o", str(ROOT / "build/public/nested-draft.wasm"),
], cwd=ROOT, check=True)
shutil.copy2(ROOT / "build/public/nested-draft.wasm", OUT / "client.wasm")

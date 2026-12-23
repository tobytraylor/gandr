#!/usr/bin/env python3
"""Native/Wasm regression for nested owned-text conditional dependency masks."""
from pathlib import Path
import json
import subprocess

ROOT = Path(__file__).resolve().parents[1]
OUT = ROOT / "build/b345-conditional-string-mask"
SOURCE = ROOT / "tests/fixtures/conditional-string-mask/App.gsx"
OUT.mkdir(parents=True, exist_ok=True)
env = {**__import__("os").environ, "GANDR_REPO_ROOT": str(ROOT), "GANDR_PROJECT_ROOT": str(ROOT)}

subprocess.run([str(ROOT / "scripts/gsxc"), str(SOURCE), "--root", "App",
                "--namespace", "conditional_string_mask_model", "--out", str(OUT / "generated")],
               cwd=ROOT, env=env, check=True)
manifest = json.loads((OUT / "generated/manifest.json").read_text())
assert manifest["fields"][-1]["deps"] == 31
model = OUT / "generated/conditional_string_mask_model.goose"
text = model.read_text()
assert "dirty & ((1 as u64) | (if" in text
assert " as u64" in text
assert subprocess.run([str(ROOT / "scripts/goose"), "check", "--stdlib",
                       str(ROOT / ".tools/goose-v2026.6-linux-x64/stdlib"), str(model)],
                      cwd=ROOT, env=env).returncode == 0

# Build a tiny native harness around the generated model. The event IDs are
# emitted in source order; verify inactive edits do not alter the selected
# result, then switch branches and verify the newly active value does.
fixture = OUT / "generated/fixture.goose"
fixture.write_text("""import std;
import os;
import conditional_string_mask_model;
fn main() {
    let argv = args();
    var s = conditional_string_mask_model::initial();
    var dirty: u64 = 0;
    for i in 2..argv.len {
        let event, ok = parse_int(argv[i]); assert(ok);
        dirty = conditional_string_mask_model::apply(s, event as i32);
    }
    if argv.len > 1 { print(dirty); }
}
""")
binary = OUT / "fixture"
subprocess.run([str(ROOT / "scripts/goose"), "build", "--debug", "-o", str(binary), str(fixture)],
               cwd=ROOT, env=env, check=True)
def output(*events):
    return subprocess.check_output([str(binary), "-", *map(str, events)], cwd=ROOT, env=env, text=True).strip()
assert output() == "0"
assert output(1) == "8"         # middle is inactive while inner is true
assert output(3) == "34"        # switching inner publishes the selected middle branch
assert output(3, 1) == "40"     # middle changes selected output
assert output(4, 2) == "48"     # outer switch makes right active
print("PASS native nested owned-text dependency mask")

tool = ROOT / ".tools/goose-to-wasm-v2026.6-10-linux-x64"
client = OUT / "generated/client.goose"
# Add a test-only seed export to isolate this dependency-mask regression from
# snapshot/resumption transport. The actual generated model constructs its
# initial owned text in the Wasm runtime; events and flush use the generated
# client implementation unchanged.
client.write_text(client.read_text().replace(
    "fn main() {}",
    "export fn test_seed() { image[0] = conditional_string_mask_model::initial(); resumed = true; }\nfn main() {}",
))
wasm = OUT / "app.wasm"
subprocess.run([str(tool / "bin/goosew"), str(client), "--stdlib", str(tool / "stdlib-web"),
                "-O2", "-o", str(wasm)], cwd=ROOT, env=env, check=True)
assert wasm.stat().st_size > 0
subprocess.run(["node", str(ROOT / "tests/conditional_string_mask.mjs")], cwd=ROOT, env=env, check=True)
print("PASS Wasm nested owned-text dependency mask compiles and updates")

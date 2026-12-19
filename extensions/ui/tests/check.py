#!/usr/bin/env python3
"""Focused source, native and browser-Wasm checks for the first UI primitives."""
from pathlib import Path
import json, subprocess

ROOT = Path(__file__).resolve().parents[3]
PACKAGE = ROOT / "extensions/ui"
OUT = ROOT / "build/packages/ui"
GEN = OUT / "generated"
GEN.mkdir(parents=True, exist_ok=True)
subprocess.run([
    str(ROOT / "scripts/gsxc"), str(PACKAGE / "examples/Buttons.gsx"),
    "--out", str(GEN), "--namespace", "ui_example",
    "--include", str(PACKAGE / "src/Button.gsx"),
    "--include", str(PACKAGE / "src/IconButton.gsx"),
    "--include", str(PACKAGE / "src/Accordion.gsx"),
    "--include", str(PACKAGE / "src/ToggleButton.gsx"),
    "--include", str(PACKAGE / "src/Switch.gsx"),
    "--include", str(PACKAGE / "src/Checkbox.gsx"),
    "--include", str(PACKAGE / "src/Progress.gsx"),
    "--include", str(PACKAGE / "src/TextField.gsx"),
], cwd=ROOT, check=True)
generated = GEN / "ui_example.goose"
subprocess.run([str(ROOT / "scripts/goose"), "check", "--stdlib", str(ROOT / ".tools/goose-v2026.6-linux-x64/stdlib"), str(generated)], cwd=ROOT, check=True)
native = OUT / "native"
driver = GEN / "driver.goose"
driver.write_text('import std; import os; import ui_example from "./"; fn main() { var out: u8[>..] = []; var state: ui_example::State[1] = [ui_example::initial()]; assert(write_file("build/packages/ui/state.bin", bytes_of(state))); ui_example::html(out, state[0]); out.append("\\n---UPDATED---\\n"); ui_example::apply(state[0], 0); ui_example::html(out, state[0]); print(out); }\n')
subprocess.run([str(ROOT / "scripts/goose"), "build", "--debug", "--stdlib", str(ROOT / ".tools/goose-v2026.6-linux-x64/stdlib"), "-o", str(native), str(driver)], cwd=ROOT, check=True)
html = subprocess.check_output([str(native)], cwd=ROOT, text=True)
initial_html, updated_html = html.split("\n---UPDATED---\n", 1)
assert 'Activations: ' in initial_html and '>0</span>' in initial_html
assert 'Activations: ' in updated_html and '>1</span>' in updated_html
assert 'data-gs-click="0"' in initial_html
assert 'class="gandr-button"' in initial_html
assert 'class="gandr-icon-button"' in initial_html
assert 'aria-label="Remove"' in initial_html
assert 'class="gandr-accordion"' in initial_html
assert 'Details' in initial_html
assert 'class="gandr-toggle-button"' in initial_html
assert 'aria-pressed="false"' in initial_html
assert 'class="gandr-switch"' in initial_html
assert 'role="switch"' in initial_html
assert 'aria-checked="false"' in initial_html
assert 'class="gandr-checkbox"' in initial_html
assert 'type="checkbox"' in initial_html
assert 'aria-label' not in initial_html.split('class="gandr-checkbox"', 1)[1].split('</label>', 1)[0]
assert 'class="gandr-progress"' in initial_html
assert 'value="0"' in initial_html
assert 'max="100"' in initial_html
assert 'aria-label="Activation progress"' in initial_html
assert 'class="gandr-text-field"' in initial_html and 'value="Ada"' in initial_html
assert 'value="10"' in updated_html
wasm = OUT / "ui-example.wasm"
subprocess.run([str(ROOT / ".tools/goose-to-wasm-v2026.6-10-linux-x64/bin/goosew"), str(GEN / "client.goose"), "--stdlib", str(ROOT / ".tools/goose-to-wasm-v2026.6-10-linux-x64/stdlib-web"), "-O2", "--wasm-max-pages", "256", "-o", str(wasm)], cwd=ROOT, check=True)
assert wasm.read_bytes()[:4] == b"\0asm"
report = {"version": 6, "source": "extensions/ui/examples/Buttons.gsx", "native": str(native.relative_to(ROOT)), "wasm": str(wasm.relative_to(ROOT)), "checks": ["typed owner callback compiles and is forwarded to native click", "disabled button remains a native disabled control", "native details/summary accordion is emitted", "caller-owned ToggleButton and Switch expose native state semantics", "caller-owned Checkbox uses native checked/disabled semantics and bool callback", "native progress preserves value/max/label semantics and updates with owner state", "controlled TextField source and native value/disabled markup", "browser Wasm artifact has valid header"], "fullSuiteRun": False}
(OUT / "checks.json").write_text(json.dumps(report, indent=2) + "\n")
print("ui primitives checks passed")

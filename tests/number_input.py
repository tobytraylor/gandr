#!/usr/bin/env python3
from pathlib import Path
import json, subprocess

ROOT = Path(__file__).resolve().parents[1]
OUT = ROOT / "build/b012-number-input"
OUT.mkdir(parents=True, exist_ok=True)
SUPPORT = ROOT / "examples/async/capabilities.goose"
TOOL = ROOT / ".tools/goose-to-wasm-v2026.6-10-linux-x64"
SOURCE = ROOT / "examples/forms/NumberInput.gsx"
ASYNC = ROOT / "examples/forms/NumberInputAsync.gsx"
FUNCTIONS = ROOT / "examples/forms/number_input_functions.gsx"

subprocess.run([str(ROOT / "scripts/gsxc"), str(SOURCE), "--out", str(OUT / "static"), "--namespace", "number_input"], cwd=ROOT, check=True)
subprocess.run([str(ROOT / "scripts/gsxc"), str(ASYNC), "--async-view", "--functions", str(FUNCTIONS), "--support", str(SUPPORT), "--support-namespace", "async_support", "--out", str(OUT / "async"), "--namespace", "number_input_async"], cwd=ROOT, check=True)
async_probe = OUT / "async" / "native_probe.goose"
async_probe.write_text(f'''import std;
import os;
import async_tasks from "{ROOT / "packages/runtime/tasks"}";
import number_input_async;
import number_input_async_owner;
namespace q=async_tasks;
fn main() {{
    var m=number_input_async_owner::begin(); let work,ok=number_input_async_owner::take_work(m);
    assert(ok && work.kind==q::START); assert(number_input_async_owner::complete(m,work.ticket,200,"0"));
    assert(m.status==q::SUCCEEDED && m.has_view); var html:u8[>..]=[]; number_input_async::html(html,m.published);
    var image:number_input_async::State[1]=[m.published]; assert(write_file("{OUT}/async/initial.bin",to_bytes(image))); assert(write_file("{OUT}/async/initial.html",html));
}}
''')
subprocess.run([str(ROOT / "scripts/goose"), "build", "--debug", "-o", str(OUT / "async" / "native_probe"), str(async_probe)], cwd=ROOT, check=True)
subprocess.run([str(OUT / "async" / "native_probe")], cwd=ROOT, check=True)
subprocess.run([str(TOOL / "bin/goosew"), str(OUT / "async" / "client.goose"), "--stdlib", str(TOOL / "stdlib-web"), "-O2", "--wasm-max-pages", "256", "-o", str(OUT / "async" / "client.wasm")], cwd=ROOT, check=True)
manifest = json.loads((OUT / "static" / "manifest.json").read_text())
assert any(item.get("kind") == "text" for item in manifest["bindings"])
fixture = OUT / "static" / "fixture.goose"
fixture.write_text(f'''import std;
import os;
import number_input;
fn main() {{
    var s=number_input::initial(); var image:number_input::State[1]=[s];
    assert(number_input::valid(s)); assert(write_file("{OUT}/static/initial.bin",to_bytes(image)));
    var html:u8[>..]=[]; number_input::html(html,s); assert(write_file("{OUT}/static/initial.html",html));
}}
''')
subprocess.run([str(ROOT / "scripts/goose"), "build", "--debug", "-o", str(OUT / "static" / "fixture"), str(fixture)], cwd=ROOT, check=True)
subprocess.run([str(OUT / "static" / "fixture")], cwd=ROOT, check=True)
subprocess.run([str(TOOL / "bin/goosew"), str(OUT / "static" / "client.goose"), "--stdlib", str(TOOL / "stdlib-web"), "-O2", "--wasm-max-pages", "256", "-o", str(OUT / "static" / "client.wasm")], cwd=ROOT, check=True)

# Reject against an already-built target; source files live outside that target.
negative_dir = OUT.parent / "b012-number-input-negative"
negative_dir.mkdir(exist_ok=True)
base = SOURCE.read_text()
file_control = base.replace('type="number"', 'type="file"')
for constraint in ['min="0"', 'max="100"', 'step="0.01"']:
    file_control = file_control.replace(constraint, '')
negative = {
    "integer-value": (base.replace('value={amount}', 'value={submissions}'), "text control value requires string"),
    "value-as-number": (base.replace('event.currentTarget.value', 'event.currentTarget.valueAsNumber'), "text input event targets only expose value"),
    "files": (file_control, "onInput requires a static text/search/email/password/number input or textarea outside keyed rows and collections"),
    "dynamic-constraint": (base.replace('min="0"', 'min={amount}'), "number input min, max and step require static string literals"),
}
def snapshot_tree():
    target = OUT / "static"
    return {str(p.relative_to(target)): p.read_bytes() for p in target.rglob("*") if p.is_file()}
for name, (text, expected) in negative.items():
    path = negative_dir / f"{name}.gsx"
    path.write_text(text)
    before = snapshot_tree()
    result = subprocess.run([str(ROOT / "scripts/gsxc"), str(path), "--diagnostics", "json", "--out", str(OUT / "static"), "--namespace", "number_input"], cwd=ROOT, text=True, capture_output=True)
    assert result.returncode == 1 and not result.stderr, (name, result.stdout, result.stderr)
    diagnostic = json.loads(result.stdout)
    assert diagnostic["message"] == expected, (name, diagnostic)
    assert diagnostic["location"]["file"] == str(path) and diagnostic["location"]["line"] > 0, (name, diagnostic)
    assert snapshot_tree() == before, name

(OUT / "qualification.json").write_text(json.dumps({"staticNative": True, "staticWasmBuilt": True, "asyncViewCompiled": True, "asyncNativeSSR": True, "asyncWasmBuilt": True, "nativeSSR": True, "browserRun": False, "scope": "native prep and guards only; browser proofs are separate", "negativeSourceLocated": sorted(negative), "fullSuiteRun": False}, indent=2) + "\n")
print("PASS controlled number input static/async compilation, native SSR and rejection cases")

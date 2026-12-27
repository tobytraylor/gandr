#!/usr/bin/env python3
"""Typed strings/enums keep ordinary signal ownership and nominal checks."""
from html.parser import HTMLParser
from pathlib import Path
import hashlib
import json
import os
import re
import shutil
import subprocess

ROOT = Path(__file__).resolve().parents[1]
OUT = ROOT / "build/typed-signals"
OUT.mkdir(parents=True, exist_ok=True)
GEN = OUT / "generated"
SOURCE = ROOT / "examples/reactivity/TypedSignals.gsx"
ENV = dict(os.environ, GANDR_PROJECT_ROOT=str(ROOT), GANDR_REPO_ROOT=str(ROOT))



class Texts(HTMLParser):
    def __init__(self, path):
        super().__init__()
        self.current = None
        self.texts = {}
        self.feed(path.read_text())

    def handle_starttag(self, tag, attrs):
        self.current = dict(attrs).get("data-gs-text")
        if self.current is not None:
            self.texts[self.current] = ""

    def handle_endtag(self, tag):
        self.current = None

    def handle_data(self, data):
        if self.current is not None:
            self.texts[self.current] += data


def positive(source, out, expected_initial, expected_changed, launcher=False):
    out.mkdir(parents=True, exist_ok=True)
    generated = out / "generated"
    command = ROOT / ("scripts/gsxc" if launcher else "build/gsxc")
    subprocess.run([str(command), str(source), "--namespace", "typed_signals", "--out", str(generated)],
                   cwd=ROOT, env=ENV, check=True)
    manifest = json.loads((generated / "manifest.json").read_text())
    assert len(manifest["events"]) == 1
    event = manifest["events"][0]["id"]
    helper_import = re.search(r'^import typed_signal_helpers from "[^\"]+";',
                              (generated / "typed_signals.goose").read_text(), re.M).group()
    fixture = generated / "native.goose"
    fixture.write_text('import std; import os; import typed_signals;\n' + helper_import +
        'fn main(){ let a=args(); var s=typed_signals::initial(); assert(typed_signals::valid(s)); '
        'var html:u8[>..]=[]; typed_signals::html(html,s); assert(write_file(a[1],html)); '
        'assert(write_file(a[2],to_bytes([s]))); '
        f'assert(typed_signals::apply(s,{event})!=0 && typed_signals::valid(s)); '
        'html.clear(); typed_signals::html(html,s); assert(write_file(a[3],html)); '
        'print("PASS typed component bindings native"); }\n')
    subprocess.run([str(ROOT / "scripts/goose"), "build", "--debug", "-o", str(out / "native"), str(fixture)], cwd=ROOT, check=True)
    native = subprocess.run([str(out / "native"), str(out / "initial.html"), str(out / "initial.bin"), str(out / "changed.html")],
                            cwd=ROOT, text=True, capture_output=True)
    (out / "native.log").write_text(native.stdout + native.stderr)
    assert native.returncode == 0, native.stdout + native.stderr
    initial = Texts(out / "initial.html").texts
    changed = Texts(out / "changed.html").texts
    assert list(initial.values()) == expected_initial, initial
    assert list(changed.values()) == expected_changed, changed
    (out / "plan.json").write_text(json.dumps({"event": event, "initial": initial, "changed": changed}, indent=2) + "\n")
    tool = ROOT / ".tools/goose-to-wasm-v2026.6-10-linux-x64"
    subprocess.run([str(tool / "bin/goosew"), str(generated / "client.goose"), "--stdlib", str(tool / "stdlib-web"),
                    "-O2", "-o", str(out / "client.wasm")], cwd=ROOT, check=True)
    subprocess.run(["node", str(ROOT / "tests/typed_signals.mjs")], cwd=ROOT,
                   env=dict(os.environ, GANDR_TYPED_SIGNAL_OUT=str(out)), check=True)
    return generated


positive(SOURCE, OUT, ["π", "warm", "true"], ["updated 🪿", "cold", "false"], launcher=True)
LET_SOURCE = SOURCE.parent / "TypedBindings.gsx"
LET_OUT = OUT / "let-bindings"
positive(LET_SOURCE, LET_OUT, ["1", "1", "snapshot π", "true", "true"],
         ["1", "2", "snapshot π", "true", "true"])

cases = OUT / "cases"
cases.mkdir(exist_ok=True)
shutil.copytree(SOURCE.parent / "typed_signal_helpers", cases / "typed_signal_helpers", dirs_exist_ok=True)
let_generated = LET_OUT / "generated"
let_before = {str(p.relative_to(let_generated)): p.read_bytes() for p in let_generated.rglob("*") if p.is_file()}
for name, old, new, message in [
    ("let-type", 'let label: string = "snapshot π"', 'let label: bool = "snapshot π"', "let initializer requires bool, received string"),
    ("let-enum", "let mode: typed_signal_helpers::Mode", "let mode: typed_signal_helpers::OtherMode", "let initializer requires typed_signal_helpers::OtherMode, received typed_signal_helpers::Mode"),
    ("let-record", "let profile: typed_signal_helpers::Profile", "let profile: typed_signal_helpers::OtherProfile", "let initializer requires typed_signal_helpers::OtherProfile, received typed_signal_helpers::Profile"),
    ("let-tracked", "untrack(count)", "count", "reactive let initializer requires signal"),
    ("let-write", "count = 2", "seed = 2", "seed is not a writable signal"),
]:
    text = LET_SOURCE.read_text()
    assert old in text
    path = cases / f"{name}.gsx"
    path.write_bytes(text.replace(old, new).replace("\n", "\r\n").encode())
    rejected = subprocess.run([str(ROOT / "build/gsxc"), str(path), "--namespace", "typed_signals", "--out", str(let_generated), "--diagnostics", "json"],
                              cwd=ROOT, env=ENV, text=True, capture_output=True)
    assert rejected.returncode == 1 and not rejected.stderr, rejected.stdout + rejected.stderr
    record = json.loads(rejected.stdout)
    assert message in record["message"] and record["location"]["file"] == str(path), record
    assert record["excerpt"], record
    assert {str(p.relative_to(let_generated)): p.read_bytes() for p in let_generated.rglob("*") if p.is_file()} == let_before

before = {str(p.relative_to(GEN)): hashlib.sha256(p.read_bytes()).hexdigest()
          for p in GEN.rglob("*") if p.is_file()}
for name, old, new, message in [
    ("string", 'signal label: string = "π"', "signal label: string = 42", "signal initializer requires string, received i64"),
    ("enum", "signal mode: typed_signal_helpers::Mode", "signal mode: typed_signal_helpers::OtherMode", "signal initializer requires typed_signal_helpers::OtherMode, received typed_signal_helpers::Mode"),
    ("record", "signal profile: typed_signal_helpers::Profile", "signal profile: typed_signal_helpers::OtherProfile", "signal initializer requires typed_signal_helpers::OtherProfile, received typed_signal_helpers::Profile"),
    ("integer", 'signal label: string = "π"', "signal label: i64 = true", "signal initializer requires i64, received bool"),
]:
    text = SOURCE.read_text()
    assert old in text
    path = cases / f"{name}.gsx"
    path.write_bytes(text.replace(old, new).replace("\n", "\r\n").encode())
    rejected = subprocess.run([str(ROOT / "build/gsxc"), str(path), "--namespace", "typed_signals", "--out", str(GEN), "--diagnostics", "json"],
                              cwd=ROOT, env=ENV, text=True, capture_output=True)
    assert rejected.returncode == 1 and not rejected.stderr, rejected.stdout + rejected.stderr
    record = json.loads(rejected.stdout)
    assert record["message"] == message and record["location"]["file"] == str(path), record
    assert record["excerpt"] and record["location"]["columnUnit"] == "unicode-codepoint", record
    assert {str(p.relative_to(GEN)): hashlib.sha256(p.read_bytes()).hexdigest()
            for p in GEN.rglob("*") if p.is_file()} == before

async_source = OUT / "async-source"
async_source.mkdir(exist_ok=True)
for name in ("ScalarEnumView.gsx", "ScalarEnumFunctions.gsx", "enum_modes.goose"):
    shutil.copy2(ROOT / "examples/async_records" / name, async_source / name)
path = async_source / "ScalarEnumView.gsx"
path.write_text(path.read_text().replace("signal mode=", "signal mode: enum_modes::OtherMode ="))
rejected = subprocess.run([str(ROOT / "build/gsxc"), str(path), "--async-view", "--functions", str(async_source / "ScalarEnumFunctions.gsx"),
                           "--support", str(ROOT / "examples/async/capabilities.goose"), "--namespace", "typed_signals", "--out", str(GEN), "--diagnostics", "json"],
                          cwd=ROOT, env=ENV, text=True, capture_output=True)
assert rejected.returncode == 1 and not rejected.stderr, rejected.stdout + rejected.stderr
record = json.loads(rejected.stdout)
assert record["message"].endswith("expects enum_modes::OtherMode, received enum_modes::Mode"), record
assert record["location"]["file"] == str(path) and record["excerpt"], record
assert {str(p.relative_to(GEN)): hashlib.sha256(p.read_bytes()).hexdigest()
        for p in GEN.rglob("*") if p.is_file()} == before
# The private async-view path uses the same nominal lookup without widening
# its admitted values. Reuse the existing foreign-record source/context.
foreign = OUT / "foreign-view"
foreign.mkdir(exist_ok=True)
for name in ("ForeignEnumView.gsx", "ForeignEnumViewFunctions.gsx", "enum_record_bridge.goose"):
    shutil.copy2(ROOT / "examples/async_imports" / name, foreign / name)
foreign_source = foreign / "ForeignEnumView.gsx"
foreign_source.write_text(foreign_source.read_text().replace("signal profile =", "signal profile: enum_record_bridge::Wrapper ="))
foreign_generated = foreign / "generated"
foreign_command = [str(ROOT / "build/gsxc"), str(foreign_source), "--async-view", "--functions",
                   str(foreign / "ForeignEnumViewFunctions.gsx"), "--support", str(ROOT / "examples/async/capabilities.goose"),
                   "--namespace", "typed_foreign_view", "--out", str(foreign_generated), "--diagnostics", "json"]
accepted = subprocess.run(foreign_command, cwd=ROOT, env=ENV, text=True, capture_output=True)
assert accepted.returncode == 0, accepted.stdout + accepted.stderr
foreign_before = {str(p.relative_to(foreign_generated)): p.read_bytes() for p in foreign_generated.rglob("*") if p.is_file()}
foreign_source.write_text(foreign_source.read_text().replace("signal profile: enum_record_bridge::Wrapper", "signal profile: enum_record_bridge::Profile"))
rejected = subprocess.run(foreign_command, cwd=ROOT, env=ENV, text=True, capture_output=True)
assert rejected.returncode == 1 and not rejected.stderr, rejected.stdout + rejected.stderr
record = json.loads(rejected.stdout)
assert record["message"].endswith("expects enum_record_bridge::Profile, received enum_record_bridge::Wrapper"), record
assert record["location"]["file"] == str(foreign_source) and record["excerpt"], record
assert {str(p.relative_to(foreign_generated)): p.read_bytes() for p in foreign_generated.rglob("*") if p.is_file()} == foreign_before
print("PASS typed string/enum/nominal-record source, native/O2 client updates and annotation guards")

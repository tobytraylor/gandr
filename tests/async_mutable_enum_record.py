#!/usr/bin/env python3
"""B009 existing enum-record leaf semantics on native and executed O2 Wasm."""
from pathlib import Path
import hashlib
import json
import os
import re
import subprocess

ROOT = Path(__file__).resolve().parents[1]
OUT = Path(os.environ.get("GANDR_ASYNC_MUTABLE_ENUM_RECORD_OUT", ROOT / "build/async-mutable-enum-record")).resolve()
SOURCE = ROOT / "examples/async_records/MutableEnumRecord.gsx"
ENUM = SOURCE.with_name("enum_modes.goose")
SUPPORT = ROOT / "examples/async/capabilities.goose"
WASM = ROOT / ".tools/goose-to-wasm-v2026.6-10-linux-x64"


def run(command, log):
    result = subprocess.run(list(map(str, command)), cwd=ROOT, text=True, capture_output=True,
                            env={**os.environ, "GANDR_ASYNC_MUTABLE_ENUM_RECORD_OUT": str(OUT)})
    (OUT / log).write_text(result.stdout + result.stderr)
    assert result.returncode == 0, (command, log, result.stdout, result.stderr)
    return result.stdout


def snapshot(folder):
    return {str(p.relative_to(folder)): p.read_bytes() for p in folder.rglob("*") if p.is_file()}


def compiler(source, generated):
    return [ROOT / "scripts/gsxc", source, "--async", "--support", SUPPORT,
            "--namespace", "mutable_enum_record_model", "--out", generated]


def only(pattern, text):
    matches = set(re.findall(pattern, text))
    assert len(matches) == 1, (pattern, matches)
    return matches.pop()


OUT.mkdir(parents=True, exist_ok=True)
authored = {str(p): p.read_bytes() for p in [SOURCE, ENUM, SUPPORT]}
generated = OUT / "generated"
run(compiler(SOURCE, generated), "compile.log")
manifest = json.loads((generated / "manifest.json").read_text())
code = (generated / "mutable_enum_record_model.goose").read_text()
# Format 1 has no function table. Cross-check source declaration order against
# the generated dispatcher, then exercise each ID with an independent result.
names = re.findall(r"(?m)^async fn ([A-Za-z_][A-Za-z0-9_]*)\s*\(", SOURCE.read_text())
ids = {name: index + 1 for index, name in enumerate(names)}
for name in ["Flat", "Nested", "Loop", "Echo", "App"]:
    assert f"if function=={ids[name]} " in code
assert any(d["path"] == str(ENUM) and d["sha256"] == hashlib.sha256(ENUM.read_bytes()).hexdigest()
           for d in manifest["dependencies"])
child_type = only(r"valid_record_handle\(m\.payloads,handle,(\d+),2\)", code)
profile_type = only(r"valid_record_handle\(m\.payloads,handle,(\d+),3\)", code)
root_slot = only(r"let __mut_\w+_h0=av::member\(m\.payloads,m\.frames\[slot\]\.values\[(\d+)\]," + profile_type + r",1\)", code)
fixture = (ROOT / "tests/fixtures/async_mutable_enum_record.goose.in").read_text()
replacements = {"ENUM_PACKAGE": only(r'import enum_modes from "([^"]+)";', code), "TASKS": str(ROOT / "packages/runtime/tasks"), "ROOT_SLOT": root_slot,
                "CHILD_TYPE": child_type, "PROFILE_TYPE": profile_type,
                **{name.upper(): str(ids[name]) for name in ["Flat", "Nested", "Loop", "Echo", "App"]}}
for key, value in replacements.items():
    fixture = fixture.replace("__" + key + "__", value)
assert not re.search(r"__[A-Z_]+__", fixture)
# The fixture lives beside the exact compiler output; no copied or rewritten
# model imports are needed, including for the nominal enum package identity.
probe = generated / "conformance.goose"
probe.write_text(fixture)
native = OUT / "conformance"
run([ROOT / "scripts/goose", "build", "--debug", "-o", native, probe], "native-build.log")
stdout = run([native], "native.txt")
assert stdout.splitlines() == ["PASS capacity rollback", "PASS nested capacity rollback", "PASS mutable enum record leaves"]
run([WASM / "bin/goosew", probe, "--stdlib", WASM / "stdlib-web", "-O2",
     "--wasm-max-pages", "256", "-o", OUT / "conformance.wasm"], "wasm-build.log")
run(["node", ROOT / "tests/async_mutable_enum_record.mjs"], "wasm-run.log")
negative_dir = OUT / "negative"
negative_dir.mkdir(exist_ok=True)
negative = negative_dir / "Bad.gsx"
text = SOURCE.read_text().replace('from "./enum_modes"', 'from "' + os.path.relpath(ENUM.parent, negative_dir) + '"')
assert text.count("profile.mode = enum_modes::Mode.warm;") >= 1
negative.write_text(text.replace("profile.mode = enum_modes::Mode.warm;", "profile.mode = enum_modes::OtherMode.warm;", 1))
before = snapshot(generated)
negative_before = snapshot(negative_dir)
result = subprocess.run(list(map(str, compiler(negative, generated) + ["--diagnostics", "json"])),
                        cwd=ROOT, text=True, capture_output=True)
(OUT / "negative.log").write_text(result.stdout + result.stderr)
assert result.returncode != 0 and "assignment type mismatch" in result.stdout
diagnostic = json.loads(result.stdout)
assert diagnostic["location"]["file"] == str(negative) and diagnostic["location"]["line"] > 0
assert diagnostic["excerpt"]["text"]
assert snapshot(generated) == before and snapshot(negative_dir) == negative_before
assert {str(p): p.read_bytes() for p in [SOURCE, ENUM, SUPPORT]} == authored
print("PASS mutable enum record native/O2 Wasm proof and nominal rejection")

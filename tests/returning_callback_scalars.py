#!/usr/bin/env python3
"""Native-image and generated-Wasm proof for scalar returning callbacks."""
from pathlib import Path
import base64, json, os, subprocess
import re

ROOT = Path(__file__).resolve().parents[1]
OUT = ROOT / "build/returning-callback-scalars"; GEN = OUT / "generated"
OUT.mkdir(parents=True, exist_ok=True)
env = {**os.environ, "GANDR_REPO_ROOT": str(ROOT), "GANDR_PROJECT_ROOT": str(ROOT)}
source = ROOT / "examples/components/ReturningCallbackScalars.gsx"
subprocess.run([str(ROOT / "scripts/gsxc"), str(source), "--namespace", "returning_scalars", "--out", str(GEN)], cwd=ROOT, env=env, check=True)
manifest = json.loads((GEN / "manifest.json").read_text())
assert len(manifest["events"]) == 3
fixture = GEN / "fixture.goose"
fixture.write_text('import std; import os; import base64; import returning_scalars;\nfn main() { var s=returning_scalars::initial(); let argv=args(); for i in argv.len { if i>0 { let id,ok=parse_int(argv[i]); assert(ok); returning_scalars::apply(s,id as i32); } } var image:returning_scalars::State[1]=[s]; var out:u8[>..]=[]; base64::encode(out,to_bytes(image)); out.push(124); var html:u8[>..]=[]; returning_scalars::html(html,s); out.append(html); print(out); }\n')
binary = OUT / "fixture"
subprocess.run([str(ROOT / "scripts/goose"), "build", "--debug", "-o", str(binary), str(fixture)], cwd=ROOT, env=env, check=True)
def native(*events):
    encoded, markup = subprocess.check_output([str(binary), *map(str, events)], cwd=ROOT, env=env, text=True).strip().split("|", 1)
    return encoded, markup
image, markup = native()
assert base64.b64decode(image), "native fixture produced an empty State image"
def paragraphs(markup):
    return re.findall(r'<p[^>]*><span[^>]*>(.*?)</span></p>', markup)
assert paragraphs(markup) == ["false", "Bea π 🪿", "true", "Bea π 🪿", "Bea π 🪿", "3", "true"]
assert paragraphs(native(0)[1]) == ["true", "Bea π 🪿", "true", "off", "Bea π 🪿", "3", "false"]
assert paragraphs(native(1)[1]) == ["false", "Ada 🪿", "true", "Ada 🪿", "Ada 🪿", "3", "true"]
assert paragraphs(native(2)[1]) == ["false", "Bea π 🪿", "false", "Bea π 🪿", "Bea π 🪿", "0", "true"]
(OUT / "initial.b64").write_text(image)
event_ids = {"toggle": next(e["id"] for e in manifest["events"] if "false" in e["instructions"][0]["code"]), "rename": next(e["id"] for e in manifest["events"] if "Ada" in e["instructions"][0]["code"]), "zero": next(e["id"] for e in manifest["events"] if e["instructions"][0]["code"] == "0")}
string_ids = [b["id"] for b in manifest["bindings"] if b["code"] == "s.v2"]
binding_ids = {"bool": next(b["id"] for b in manifest["bindings"] if "(!((s.v0 != 0)))" in b["code"]), "string": string_ids[0], "echo": string_ids[1], "mixed_bool": next(b["id"] for b in manifest["bindings"] if "> (0)" in b["code"]), "mixed_string": next(b["id"] for b in manifest["bindings"] if "av::text(\"off\")" in b["code"]), "zero_int": next(b["id"] for b in manifest["bindings"] if b["code"] == "s.v1"), "zero_bool": next(b["id"] for b in manifest["bindings"] if b["code"] == "(s.v0 != 0)")}
(OUT / "events.json").write_text(json.dumps({**event_ids, **binding_ids}))
tool = ROOT / ".tools/goose-to-wasm-v2026.6-10-linux-x64"
subprocess.run([str(tool / "bin/goosew"), str(GEN / "client.goose"), "--stdlib", str(tool / "stdlib-web"), "-O2", "-o", str(OUT / "app.wasm")], cwd=ROOT, env=env, check=True)
subprocess.run(["node", str(ROOT / "tests/returning_callback_scalars.mjs")], cwd=ROOT, env=env, check=True)
# Nominal signature mismatches and unsupported async-view composition remain
# diagnostics, not silently widened callback values.
mismatch = source.read_text().replace("fn BoolFormatter<format: fn(bool) -> bool>", "fn BoolFormatter<format: fn(string) -> string>")
bad = OUT / "nominal-mismatch.gsx"; bad.write_text(mismatch)
failed = subprocess.run([str(ROOT / "scripts/gsxc"), str(bad), "--out", str(OUT / "nominal-mismatch-out")], cwd=ROOT, env=env, text=True, capture_output=True)
assert failed.returncode != 0 and "callback" in failed.stderr.lower(), failed.stderr
failed = subprocess.run([str(ROOT / "scripts/gsxc"), str(source), "--async-view", "--out", str(OUT / "async-out")], cwd=ROOT, env=env, text=True, capture_output=True)
assert failed.returncode != 0 and "callback" in failed.stderr.lower(), failed.stderr
record = source.read_text().replace("fn BoolFormatter<format: fn(bool) -> bool>", "fn BoolFormatter<format: fn(Profile) -> bool>")
record = "struct Profile { id: i64 }\n" + record
bad = OUT / "record-input.gsx"; bad.write_text(record)
failed = subprocess.run([str(ROOT / "scripts/gsxc"), str(bad), "--out", str(OUT / "record-input-out")], cwd=ROOT, env=env, text=True, capture_output=True)
assert failed.returncode != 0 and "callback signature does not match" in failed.stderr.lower(), failed.stderr
print("PASS native image and generated Wasm bool/string/zero-argument callback proof")

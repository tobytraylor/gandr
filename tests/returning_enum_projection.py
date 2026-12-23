#!/usr/bin/env python3
"""Native and actual Wasm proof for nominal enum returning projections."""
from pathlib import Path
import base64
import json
import os
import re
import subprocess

ROOT = Path(__file__).resolve().parents[1]
OUT = ROOT / "build/returning-enum-projection"
GEN = OUT / "generated"
OUT.mkdir(parents=True, exist_ok=True)
env = {**os.environ, "GANDR_REPO_ROOT": str(ROOT), "GANDR_PROJECT_ROOT": str(ROOT)}
source = ROOT / "examples/components/ReturningEnumProjection.gsx"
subprocess.run([str(ROOT / "scripts/gsxc"), str(source), "--namespace", "returning_enum_projection", "--out", str(GEN)], cwd=ROOT, env=env, check=True)
manifest = json.loads((GEN / "manifest.json").read_text())
assert any(field.get("type") == "messages::Locale" for field in manifest.get("fields", [])) or "messages::Locale" in json.dumps(manifest)

fixture = GEN / "fixture.goose"
fixture.write_text("""import std; import os; import base64; import messages from "../../../examples/server_enums"; import returning_enum_projection;
fn main() { var s=returning_enum_projection::initial(); let argv=args(); for i in argv.len { if i>0 { let id,ok=parse_int(argv[i]); assert(ok); returning_enum_projection::apply(s,id as i32); } } var image:returning_enum_projection::State[1]=[s]; var out:u8[>..]=[]; base64::encode(out,to_bytes(image)); out.push(124); var html:u8[>..]=[]; returning_enum_projection::html(html,s); out.append(html); print(out); }
""")
binary = OUT / "fixture"
subprocess.run([str(ROOT / "scripts/goose"), "build", "--debug", "-o", str(binary), str(fixture)], cwd=ROOT, env=env, check=True)

def native(*events):
    encoded, markup = subprocess.check_output([str(binary), *map(str, events)], cwd=ROOT, env=env, text=True).strip().split("|", 1)
    return base64.b64decode(encoded), markup

def paragraph(markup):
    match = re.search(r"<p(?:\s[^>]*)?>(.*?)</p>", markup, re.S)
    assert match, markup
    return re.sub(r"<[^>]+>", "", match.group(1)).strip()

initial, markup = native()
assert paragraph(markup) == "10", markup
es, markup = native(0)
assert paragraph(markup) == "12", markup
en, markup = native(1)
assert paragraph(markup) == "10", markup
offset, markup = native(2)
assert paragraph(markup) == "11", markup
assert initial != es and initial != offset
(OUT / "initial.bin").write_bytes(initial)
(OUT / "events.json").write_text(json.dumps({"spanish": 0, "english": 1, "offset": 2}) + "\n")

tool = ROOT / ".tools/goose-to-wasm-v2026.6-10-linux-x64"
subprocess.run([str(tool / "bin/goosew"), str(GEN / "client.goose"), "--stdlib", str(tool / "stdlib-web"), "-O2", "-o", str(OUT / "app.wasm")], cwd=ROOT, env=env, check=True)
subprocess.run(["node", str(ROOT / "tests/returning_enum_projection.mjs")], cwd=ROOT, env=env, check=True)

bad_root = OUT / "nominal-mismatch"
bad_root.mkdir(exist_ok=True)
bad_source = bad_root / "source"
bad_source.mkdir(exist_ok=True)
(bad_source / "messages.goose").write_text((ROOT / "examples/server_enums/messages.goose").read_text())
bad = bad_root / "Bad.gsx"
bad.write_text(source.read_text().replace('import messages from "../server_enums/messages";', 'import messages from "./source";\nimport other from "./other";').replace("fn score(value: messages::Locale)", "fn score(value: other::Locale)").replace("value == messages::Locale.es", "value == other::Locale.es"))
other_dir = bad_root / "other"
other_dir.mkdir(exist_ok=True)
(other_dir / "other.goose").write_text("namespace other; enum Locale { en, fr, es }\n")
failed = subprocess.run([str(ROOT / "scripts/gsxc"), str(bad), "--namespace", "bad_returning_enum", "--out", str(OUT / "bad")], cwd=ROOT, env=env, text=True, capture_output=True)
assert failed.returncode != 0 and "callback signature does not match" in (failed.stdout + failed.stderr).lower(), failed.stdout + failed.stderr
print("PASS native and executed Wasm imported-enum returning projection")

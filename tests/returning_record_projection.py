#!/usr/bin/env python3
"""Native and executed-Wasm proof for record-input scalar projections."""
from pathlib import Path
import base64, html, json, os, re, subprocess, tempfile

ROOT = Path(__file__).resolve().parents[1]
OUT = ROOT / "build/returning-record-projection"
GEN = OUT / "generated"
OUT.mkdir(parents=True, exist_ok=True)
env = {**os.environ, "GANDR_REPO_ROOT": str(ROOT), "GANDR_PROJECT_ROOT": str(ROOT)}
source = ROOT / "examples/components/ReturningRecordProjection.gsx"
subprocess.run([str(ROOT / "scripts/gsxc"), str(source), "--namespace", "returning_record_projection", "--out", str(GEN)], cwd=ROOT, env=env, check=True)
manifest = json.loads((GEN / "manifest.json").read_text())
assert manifest["events"], "record projection must produce event bindings"
fixture = GEN / "fixture.goose"
fixture.write_text('import std; import os; import base64; import returning_record_projection;\nfn main() { var s=returning_record_projection::initial(); let argv=args(); for i in argv.len { if i>0 { let id,ok=parse_int(argv[i]); assert(ok); returning_record_projection::apply(s,id as i32); } } var image:returning_record_projection::State[1]=[s]; var out:u8[>..]=[]; base64::encode(out,to_bytes(image)); out.push(124); var html:u8[>..]=[]; returning_record_projection::html(html,s); out.append(html); print(out); }\n')
binary = OUT / "fixture"
subprocess.run([str(ROOT / "scripts/goose"), "build", "--debug", "-o", str(binary), str(fixture)], cwd=ROOT, env=env, check=True)
def native(*events):
    encoded, markup = subprocess.check_output([str(binary), *map(str, events)], cwd=ROOT, env=env, text=True).strip().split("|", 1)
    return base64.b64decode(encoded), markup
def paragraphs(markup):
    return [html.unescape(re.sub(r"<[^>]+>", "", value)).strip() for value in re.findall(r"<p(?:\s[^>]*)?>(.*?)</p>", markup, re.S)]
initial, markup = native()
assert paragraphs(markup) == ["minor", "Ada", "3"], markup
promoted, markup = native(0)
assert paragraphs(markup) == ["adult", "Bea π 🪿", "11"], markup
lowered, markup = native(1)
assert paragraphs(markup) == ["adult", "Ada", "3"], markup
assert promoted != initial and lowered != initial
(OUT / "initial.bin").write_bytes(initial)
(OUT / "events.json").write_text(json.dumps({"promote": 0, "lowerThreshold": 1}) + "\n")
tool = ROOT / ".tools/goose-to-wasm-v2026.6-10-linux-x64"
subprocess.run([str(tool / "bin/goosew"), str(GEN / "client.goose"), "--stdlib", str(tool / "stdlib-web"), "-O2", "-o", str(OUT / "app.wasm")], cwd=ROOT, env=env, check=True)
subprocess.run(["node", str(ROOT / "tests/returning_record_projection.mjs")], cwd=ROOT, env=env, check=True)

bad = OUT / "nominal-mismatch.gsx"
bad.write_text(source.read_text().replace("struct Profile { identity: Identity, age: i64 }", "struct Other { identity: Identity, age: i64 }\nstruct Profile { identity: Identity, age: i64 }").replace("fn isAdult(value: Profile)", "fn isAdult(value: Other)"))
failed = subprocess.run([str(ROOT / "scripts/gsxc"), str(bad), "--namespace", "bad_returning_record", "--out", str(OUT / "bad")], cwd=ROOT, env=env, text=True, capture_output=True)
assert failed.returncode != 0 and "callback signature does not match" in failed.stderr.lower(), failed.stderr
print("PASS native and executed Wasm record-input scalar returning projection")

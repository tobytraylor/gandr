#!/usr/bin/env python3
"""Default-profile record fields may contain imported fieldless enums."""
from pathlib import Path
import json, os, subprocess, tempfile

ROOT = Path(__file__).resolve().parents[1]; COMPILER = ROOT / "scripts/gsxc"; env = {**os.environ, "GANDR_REPO_ROOT": str(ROOT), "GANDR_PROJECT_ROOT": str(ROOT)}
with tempfile.TemporaryDirectory(prefix="gandr-record-enum-") as raw:
    tree = Path(raw); source = ROOT / "examples/server_enums/RecordProfile.gsx"
    out = tree / "out"; result = subprocess.run([str(COMPILER), str(source), "--namespace", "record_enum_model", "--out", str(out)], cwd=ROOT, env=env, text=True, capture_output=True); assert result.returncode == 0, result.stderr
    manifest = json.loads((out / "manifest.json").read_text()); assert manifest["fields"][0]["type"] == "Record_Profile"
    generated = (out / "record_enum_model.goose").read_text(); assert "messages::Locale.en" in generated and "messages::Locale.es" in generated
    fixture = out / "fixture.goose"; fixture.write_text("""import std;
import os;
import messages from "__MESSAGES__";
import record_enum_model;
fn main() {
    let a=args(); var s=record_enum_model::initial(); assert(record_enum_model::valid(s));
    var h:u8[>..]=[]; record_enum_model::html(h,s); assert(find(h,"2")>=0);
    let initial:record_enum_model::State[1]=[s]; let before_state:record_enum_model::State[1]=[s]; assert(write_file(a[2],to_bytes(initial)));
    assert(record_enum_model::apply(s,0)!=0); h.clear(); record_enum_model::html(h,s); assert(find(h,"3")>=0); assert(write_file(a[1],h));
    var changed=record_enum_model::initial(); changed.v0.locale=messages::Locale.es; assert(changed.v0.locale==messages::Locale.es);
    let after_state:record_enum_model::State[1]=[changed]; let before=to_bytes(before_state); let after=to_bytes(after_state);
    var offset:i64=-1; for i in before.len { if before[i]!=after[i] { offset=i; break; } } assert(offset>=0);
    var corrupt:u8[>..]=[]; corrupt.append(before); corrupt[offset]=99; var framed:u8[>..]=[]; var n=corrupt.len; while n>=128 { framed.push(((n&127)|128) as u8); n>>=7; } framed.push(n as u8); framed.append(corrupt);
    let decoded,ok=from_bytes<record_enum_model::State[>..]>(framed); assert(!ok);
}
""".replace("__MESSAGES__", (ROOT / "examples/server_enums").as_posix()))
    binary = out / "fixture"; subprocess.run([str(ROOT / "scripts/goose"), "build", "--debug", "-o", str(binary), str(fixture)], cwd=ROOT, env=env, check=True)
    html = out / "html"; state = out / "state.bin"; subprocess.run([str(binary), str(html), str(state)], cwd=ROOT, env=env, check=True); assert ">3</span>" in html.read_text()
    wasm = out / "client.wasm"; wasm_tool = ROOT / ".tools/goose-to-wasm-v2026.6-10-linux-x64/bin/goosew"; wasm_stdlib = ROOT / ".tools/goose-to-wasm-v2026.6-10-linux-x64/stdlib-web"
    subprocess.run([str(wasm_tool), str(out / "client.goose"), "--stdlib", str(wasm_stdlib), "-O2", "-o", str(wasm)], cwd=ROOT, env=env, check=True)
    subprocess.run(["node", str(ROOT / "tests/record_imported_enum.mjs"), str(out)], cwd=ROOT, env=env, check=True)
    messages = tree / "messages"; messages.mkdir(); (messages / "messages.goose").write_bytes((ROOT / "examples/server_enums/messages.goose").read_bytes())
    other = tree / "other"; other.mkdir(); (other / "other.goose").write_text("namespace other; enum Locale { en, es }\n")
    bad = tree / "bad.gsx"; bad.write_text('import messages from "./messages"; import other from "./other"; struct Profile { locale: messages::Locale } fn App(){ signal p=Profile { locale: other::Locale.en }; return <p>{p.locale}</p>; }\n')
    rejected = subprocess.run([str(COMPILER), str(bad), "--namespace", "bad_enum_model", "--out", str(tree / "bad-out")], cwd=ROOT, env=env, text=True, capture_output=True)
    assert rejected.returncode != 0
    assert "record field initializer type mismatch" in rejected.stderr or "expects messages::Locale" in rejected.stderr, rejected.stderr
print("PASS imported enum record field compiles, renders and validates")

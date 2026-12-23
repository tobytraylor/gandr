#!/usr/bin/env python3
"""Default imported record proof with an enum field and bounded UTF-8 text."""

from pathlib import Path
import json, os, subprocess, tempfile


ROOT = Path(__file__).resolve().parents[1]
COMPILER = ROOT / "scripts/gsxc"
WASM_TOOL = ROOT / ".tools/goose-to-wasm-v2026.6-10-linux-x64"


def main():
    with tempfile.TemporaryDirectory(prefix="gandr-enum-record-", dir=ROOT / "build") as raw:
        tree = Path(raw)
        out = tree / "out"
        result = subprocess.run([
            str(COMPILER), str(ROOT / "examples/async_imports/EnumRecord.gsx"),
            "--namespace", "enum_record_model", "--out", str(out),
        ], cwd=ROOT, text=True, capture_output=True)
        assert result.returncode == 0, result.stdout + result.stderr
        manifest = json.loads((out / "manifest.json").read_text())
        assert manifest["fields"][1]["type"] == "Record_ImportedRecord_0"
        generated = (out / "enum_record_model.goose").read_text()
        assert "enum_record_helpers::Mode.warm" in generated

        fixture = out / "fixture.goose"
        fixture.write_text(f'''import std;
import os;
import enum_record_helpers from "{(ROOT / "examples/async_imports").as_posix()}";
import enum_record_model;
fn main() {{
    let a=args(); let state=enum_record_model::initial();
    var html:u8[>..]=[]; enum_record_model::html(html,state);
    assert(find(html,"warm")>=0 && find(html,"π 1")>=0);
    let initial:enum_record_model::State[1]=[state];
    assert(write_file(a[1],to_bytes(initial)));
    let before:enum_record_model::State[1]=[state];
    var changed=state; assert(enum_record_model::apply(changed,0)!=0);
    html.clear(); enum_record_model::html(html,changed);
    assert(find(html,"cold")>=0 && find(html,"π -1")>=0);
    assert(write_file(a[2],html));
    var enum_changed=state; enum_changed.v2.mode=enum_record_helpers::Mode.cold;
    html.clear(); enum_record_model::html(html,enum_changed);
    assert(find(html,"cold")>=0 && find(html,"π 1")>=0);
    let after:enum_record_model::State[1]=[enum_changed];
    var before_bytes:u8[>..]=to_bytes(before); var after_bytes:u8[>..]=to_bytes(after);
    var offset:i64=-1; for i in before_bytes.len {{ if before_bytes[i]!=after_bytes[i] {{ offset=i; break; }} }} assert(offset>=0);
    var corrupt:u8[>..]=[]; corrupt.append(before_bytes); corrupt[offset]=99;
    var framed:u8[>..]=[]; var n=corrupt.len; while n>=128 {{ framed.push(((n&127)|128) as u8); n>>=7; }} framed.push(n as u8); framed.append(corrupt);
    let decoded,ok=from_bytes<enum_record_model::State[>..]>(framed); assert(!ok);
    assert(write_file(a[3],framed));
    print("PASS imported enum record native");
}}
''')
        binary = out / "fixture"
        subprocess.run([str(ROOT / "scripts/goose"), "build", "--debug", "-o", str(binary), str(fixture)], cwd=ROOT, check=True)
        state_path = out / "state.bin"; html_path = out / "html"; bad_state_path = out / "bad-state.bin"
        native = subprocess.run([str(binary), str(state_path), str(html_path), str(bad_state_path)], cwd=ROOT, text=True, capture_output=True)
        assert native.returncode == 0, native.stdout + native.stderr
        assert "PASS imported enum record native" in native.stdout

        # Compile and execute the generated browser module against the pinned
        # Wasm tool; the runner also feeds the malformed enum frame.
        client = out / "client.goose"
        assert client.exists(), "compiler did not emit enum record browser client"
        subprocess.run([
            str(WASM_TOOL / "bin/goosew"), str(client), "--stdlib", str(WASM_TOOL / "stdlib-web"),
            "-O2", "-o", str(out / "client.wasm"),
        ], cwd=ROOT, check=True)
        subprocess.run(["node", str(ROOT / "tests/imported_enum_record.mjs"), str(out)], cwd=ROOT, check=True)

        (tree / "enum_record_helpers.goose").write_bytes((ROOT / "examples/async_imports/enum_record_helpers.goose").read_bytes())
        other = tree / "other"; other.mkdir()
        (other / "other.goose").write_text('''namespace other;
enum Mode { cold, warm }
struct Profile { mode: Mode, count: i64, label: u8[..16] }
fn bump(value: Profile) -> Profile { return value; }
''')
        mismatch = tree / "mismatch.gsx"
        mismatch.write_text('''import enum_record_helpers from "./enum_record_helpers";
import other from "./other";
fn App() {
    let profile = enum_record_helpers::makeProfile(1);
    let wrong = other::bump(profile);
    return <p>{wrong.count}</p>;
}
''')
        rejected = subprocess.run([str(COMPILER), str(mismatch), "--namespace", "enum_record_mismatch", "--out", str(tree / "mismatch-out")], cwd=ROOT, text=True, capture_output=True)
        assert rejected.returncode != 0
        assert "imported helper argument type does not match its declaration" in (rejected.stdout + rejected.stderr).lower(), rejected.stderr

        async_bad = tree / "async_bad.gsx"
        async_bad.write_text('''import enum_record_helpers from "./enum_record_helpers";
extern async fn fetchNumber(id:i64)->i64;
async fn App(id:i64)->enum_record_helpers::Profile {
    let value=await fetchNumber(id);
    return enum_record_helpers::makeProfile(value);
}
''')
        async_component = tree / "AsyncComponent.gsx"
        async_component.write_text("fn App(){ signal value=1; return <p>{value}</p>; }\n")
        async_rejected = subprocess.run([str(COMPILER), str(async_component), "--async-view", "--functions", str(async_bad), "--support", str(ROOT / "examples/async/capabilities.goose"), "--namespace", "enum_record_async_bad", "--out", str(tree / "async-bad-out")], cwd=ROOT, text=True, capture_output=True)
        assert async_rejected.returncode != 0
        assert "imported enum record fields are unsupported in async-view" in (async_rejected.stdout + async_rejected.stderr).lower(), async_rejected.stderr
    print("PASS imported enum record native and Wasm generation")


if __name__ == "__main__":
    main()

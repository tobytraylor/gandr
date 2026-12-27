#!/usr/bin/env python3
"""Focused parser/lowering checks for the bounded B011 callback profile."""
from pathlib import Path
import json
import os
import shutil
import subprocess
import tempfile

ROOT = Path(__file__).resolve().parents[1]
GSXC = ROOT / "scripts" / "gsxc"
FIXTURE = ROOT / "examples" / "reactivity" / "examples" / "Callbacks.gsx"
ENV = os.environ | {"GANDR_PROJECT_ROOT": str(ROOT), "GANDR_REPO_ROOT": str(ROOT)}


def reactive_counter():
    """The teaching counter forwards live props down and owner authority up."""
    out = ROOT / "build/reactive-counter"
    generated = out / "generated"
    subprocess.run([str(GSXC), str(ROOT / "examples/components/ReactiveCounter.gsx"),
                    "--out", str(generated), "--namespace", "reactive_counter"],
                   cwd=ROOT, env=ENV, check=True)
    manifest = json.loads((generated / "manifest.json").read_text())
    fields = {field["name"]: field for field in manifest["fields"]}
    assert set(fields) == {"x", "doubled"}
    assert fields["x"]["kind"] == "signal" and fields["doubled"]["kind"] == "memo"
    assert len(manifest["events"]) == 1
    event = manifest["events"][0]["id"]
    x, doubled = fields["x"]["field"], fields["doubled"]["field"]
    probe = out / "conformance.goose"
    probe.write_text(f'''import std;
import reactive_counter from "./generated";
namespace counter=reactive_counter;
fn main() {{
    var s=counter::initial(); var writes=counter::Writes{{}};
    assert(counter::valid(s) && s.{x}==0 && s.{doubled}==0);
    counter::stage(s,writes,{event},counter::commit);
    counter::stage(s,writes,{event},counter::commit);
    assert(s.{x}==0 && s.{doubled}==0);
    counter::commit(s,writes);
    assert(counter::valid(s) && s.{x}==2 && s.{doubled}==4);
    assert(counter::apply(s,{event})!=0 && s.{x}==3 && s.{doubled}==6);
    var html:u8[>..]=[]; counter::html(html,s);
    assert(find(html,"x = ")>=0 && find(html,"x * 2 = ")>=0);
    assert(find(html,">3</span>")>=0 && find(html,">6</span>")>=0);
    print("PASS reactive counter: forwarded callback, live props and child derivation 0/0 -> 2/4 -> 3/6");
}}
''')
    native = out / "conformance"
    subprocess.run([str(ROOT / "scripts/goose"), "build", "--debug", "-o", str(native), str(probe)],
                   cwd=ROOT, check=True)
    stdout = subprocess.check_output([str(native)], cwd=ROOT)
    (out / "native.txt").write_bytes(stdout)
    tool = ROOT / ".tools/goose-to-wasm-v2026.6-10-linux-x64"
    wasm = out / "conformance.wasm"
    subprocess.run([str(tool / "bin/goosew"), str(probe), "--stdlib", str(tool / "stdlib-web"),
                    "-O2", "-o", str(wasm)], cwd=ROOT, check=True)
    subprocess.run(["node", "tests/wasm_stdout_parity.mjs", str(wasm), str(out / "native.txt")],
                   cwd=ROOT, check=True)
    print(stdout.decode(), end="")


def compile_source(source: str, extra=()):
    with tempfile.TemporaryDirectory(prefix="gandr-callback-") as temp:
        path = Path(temp) / "input.gsx"
        out = Path(temp) / "out"
        path.write_text(source, encoding="utf-8")
        result = subprocess.run([str(GSXC), str(path), *extra, "--out", str(out)], text=True,
                                capture_output=True, cwd=ROOT, env=ENV)
        artifacts = {}
        if result.returncode == 0:
            artifacts["model"] = (out / "solid_model.goose").read_text(encoding="utf-8")
            artifacts["manifest"] = json.loads((out / "manifest.json").read_text(encoding="utf-8"))
        return result, artifacts


def main():
    global GSXC
    reactive_counter()
    # The runtime control prepared this exact compiler; the six neighboring
    # compile-only rows do not need another launcher freshness pass each.
    GSXC = ROOT / "build/gsxc"
    result, artifacts = compile_source(FIXTURE.read_text(encoding="utf-8"))
    assert result.returncode == 0, result.stderr
    model = artifacts["model"]
    assert "callback_next0" in model
    assert "q.p0 = callback_next0" in model
    manifest = artifacts["manifest"]
    assert len(manifest["events"]) == 1

    forwarded = FIXTURE.read_text(encoding="utf-8").replace(
        "fn App() {", "fn Wrapper<onBirthday: fn(i64)>(user: User) { return (<UserRow user={user} onBirthday={onBirthday} />); }\n\nfn App() {")
    forwarded = forwarded.replace("<UserRow user={user} onBirthday={birthday} />", "<Wrapper user={user} onBirthday={birthday} />")
    result, artifacts = compile_source(forwarded)
    assert result.returncode == 0, result.stderr
    assert "callback_next0" in artifacts["model"]

    repeated = FIXTURE.read_text(encoding="utf-8").replace(
        "fn birthday(id: i64) { count += id; }", "fn birthday(id: i64) { count += id; count += id; }")
    result, artifacts = compile_source(repeated)
    assert result.returncode == 0, result.stderr
    assert "callback_next0_0" in artifacts["model"] and "callback_next0_1" in artifacts["model"]

    wrong_type = FIXTURE.read_text(encoding="utf-8").replace(
        "onBirthday={birthday}", "onBirthday={count}")
    result, _ = compile_source(wrong_type)
    assert result.returncode != 0 and "callback" in result.stderr.lower()

    missing = FIXTURE.read_text(encoding="utf-8").replace(
        "onBirthday={birthday}", "onBirthday={missing}")
    result, _ = compile_source(missing)
    assert result.returncode != 0 and "callback" in result.stderr.lower()
    result, _ = compile_source(FIXTURE.read_text(encoding="utf-8"), ("--collections", "--support", str(ROOT / "examples/reactivity/fixture.goose")))
    assert result.returncode != 0 and "callback" in result.stderr.lower()
    print("component callback checks passed")


if __name__ == "__main__":
    main()

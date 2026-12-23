#!/usr/bin/env python3
"""Bounded imported fieldless enum effect trigger native/Wasm proof."""
from pathlib import Path
import os, subprocess, tempfile

ROOT = Path(__file__).resolve().parents[1]
env = {**os.environ, "GANDR_REPO_ROOT": str(ROOT), "GANDR_PROJECT_ROOT": str(ROOT)}
with tempfile.TemporaryDirectory(prefix="gandr-enum-effect-") as raw:
    tree = Path(raw); source = ROOT / "examples/server_enums/EnumEffect.gsx"; out = tree / "out"
    result = subprocess.run([str(ROOT / "scripts/gsxc"), str(source), "--namespace", "enum_effect_model", "--out", str(out)], cwd=ROOT, env=env, text=True, capture_output=True)
    assert result.returncode == 0, result.stdout + result.stderr
    fixture = out / "fixture.goose"
    fixture.write_text('''import std;
import os;
import enum_effect_model;
import messages from "__MESSAGES__";
fn main() {
    let a=args(); var s=enum_effect_model::initial(); assert(enum_effect_model::valid(s));
    var h:u8[>..]=[]; enum_effect_model::html(h,s); assert(find(h,"Locale.en")>=0); assert(write_file(a[1],h)); let before:enum_effect_model::State[1]=[s]; assert(write_file(a[2],to_bytes(before)));
    assert(enum_effect_model::apply(s,0)!=0); h.clear(); enum_effect_model::html(h,s); assert(find(h,"Locale.es")>=0); let after:enum_effect_model::State[1]=[s]; assert(write_file(a[3],to_bytes(after))); print("PASS enum effect native SSR remains inert");
}
'''.replace("__MESSAGES__", (ROOT / "examples/server_enums").as_posix()))
    native = out / "native"; subprocess.run([str(ROOT / "scripts/goose"), "build", "--debug", "-o", str(native), str(fixture)], cwd=ROOT, env=env, check=True)
    native_out = subprocess.check_output([str(native), str(out / "before.html"), str(out / "before.bin"), str(out / "after.bin")], cwd=ROOT, env=env, text=True)
    assert "PASS enum effect native SSR remains inert" in native_out and "effect locale=" not in native_out
    wasm = out / "client.wasm"; tool = ROOT / ".tools/goose-to-wasm-v2026.6-10-linux-x64/bin/goosew"; stdlib = ROOT / ".tools/goose-to-wasm-v2026.6-10-linux-x64/stdlib-web"
    subprocess.run([str(tool), str(out / "client.goose"), "--stdlib", str(stdlib), "-O2", "-o", str(wasm)], cwd=ROOT, env=env, check=True)
    subprocess.run(["node", str(ROOT / "tests/enum_effect.mjs"), str(out)], cwd=ROOT, env=env, check=True)
# Enum support must not make locally declared record names leak unqualified
# into a generated client that imports its model as a separate package.
with tempfile.TemporaryDirectory(prefix="gandr-effect-record-regression-") as raw:
    for name, source in [("flat", "examples/reactivity/RecordEffect.gsx"),
                         ("nested", "examples/reactivity/NestedRecordEffect.gsx")]:
        out = Path(raw) / name
        subprocess.run([str(ROOT / "scripts/gsxc"), str(ROOT / source),
                        "--namespace", "effect_record_" + name, "--out", str(out)],
                       cwd=ROOT, env=env, check=True)
        subprocess.run([str(tool), str(out / "client.goose"), "--stdlib", str(stdlib),
                        "-O2", "-o", str(out / "client.wasm")],
                       cwd=ROOT, env=env, check=True)
print("PASS imported enum effect native/Wasm and flat/nested record client regression")

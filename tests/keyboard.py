#!/usr/bin/env python3
"""Focused B231 compiler/native/Wasm checks for onKeyDown/event.key."""
from pathlib import Path
import json
import subprocess
import tempfile

ROOT = Path(__file__).resolve().parents[1]
OUT = ROOT / "build/keyboard-check"
OUT.mkdir(parents=True, exist_ok=True)
subprocess.run([str(ROOT / "scripts/gsxc"), str(ROOT / "examples/reactivity/Keyboard.gsx"),
                "--out", str(OUT), "--namespace", "keyboard_model"], cwd=ROOT, check=True)
manifest = json.loads((OUT / "manifest.json").read_text())
assert manifest["profile"] == "text-input-v1"
assert any(event["instructions"][0]["code"] == "__gs_event_text" for event in manifest["events"])
client = (OUT / "client.goose").read_text()
model = (OUT / "keyboard_model.goose").read_text()
assert "event_text" in client and "data-gs-keydown" in model
assert "fn main() {}" in client
(OUT / "client.goose").write_text(client.replace(
    "fn main() {}",
    "extern fn host_test_state_frame(bytes:const u8[:]);\nexport fn test_capture_state(){var frame=to_bytes(image);host_test_state_frame(frame);}\nfn main() {}",
))

tool = ROOT / ".tools/goose-to-wasm-v2026.6-10-linux-x64"
subprocess.run([str(tool / "bin/goosew"), str(OUT / "client.goose"), "--stdlib",
                str(tool / "stdlib-web"), "-O2", "--wasm-max-pages", "256",
                "-o", str(OUT / "app.wasm")], cwd=ROOT, check=True)
assert (OUT / "app.wasm").read_bytes()[:4] == b"\0asm"

# Execute the existing generic staged native API; no event-zero helper is added.
harness = OUT / "fixture.goose"
harness.write_text('import std; import os; import keyboard_model;\n'
    'fn main(){let a=args();var s:keyboard_model::State[1]=[keyboard_model::initial()];var q=keyboard_model::Writes{};'
    'for i in a.len {if i<3{continue;}if a[i]=="reset"{keyboard_model::stage(s[0],q,1,keyboard_model::commit);}'
    'else{keyboard_model::stage(s[0],q,0,0,-1,a[i],true,keyboard_model::commit);}keyboard_model::commit(s[0],q);}'
    'assert(keyboard_model::valid(s[0]));var h:u8[>..]=[];keyboard_model::html(h,s[0]);'
    'assert(write_file(a[1],to_bytes(s)));assert(write_file(a[2],h));}\n')
subprocess.run([str(ROOT / "scripts/goose"), "build", "--debug", "-o", str(OUT / "fixture"), str(harness)], cwd=ROOT, check=True)
for label,keys in [("initial",[]),("enter",["Enter"]),("unicode",["Enter","é"]),("reset",["Enter","é","reset"])]:
    subprocess.run([str(OUT/"fixture"),str(OUT/(label+".bin")),str(OUT/(label+".html")),*keys],cwd=ROOT,check=True)
assert '>Enter<' in (OUT/'enter.html').read_text()
assert '>é<' in (OUT/'unicode.html').read_text()
assert (OUT/'reset.bin').read_bytes()==(OUT/'initial.bin').read_bytes()
subprocess.run(['node',str(ROOT/'tests/keyboard.mjs')],cwd=ROOT,check=True)

# Strict member/profile diagnostics remain explicit and do not accept key on
# an ordinary text-input event or the experimental collection profile.
with tempfile.TemporaryDirectory(prefix="gandr-keyboard-") as directory:
    root = Path(directory)
    wrong = root / "wrong.gsx"
    wrong.write_text('fn App() { signal value = ""; return (<input onInput={(event) => value = event.key} />); }\n')
    result = subprocess.run([str(ROOT / "scripts/gsxc"), str(wrong), "--out", str(root / "wrong-out")],
                            capture_output=True, text=True)
    assert result.returncode == 1 and "text input event values only expose currentTarget.value" in result.stderr
    checkbox = root / "checkbox.gsx"
    checkbox.write_text('fn App() { signal value = ""; return (<input type="checkbox" onKeyDown={(event) => value = event.key} />); }\n')
    result = subprocess.run([str(ROOT / "scripts/gsxc"), str(checkbox), "--out", str(root / "checkbox-out")],
                            capture_output=True, text=True)
    assert result.returncode == 1 and "onKeyDown requires a text/search/email/password/number input or textarea" in result.stderr

    for member in ["code","currentTarget.key"]:
        wrong.write_text('fn App() { signal value = ""; return (<input onKeyDown={(event) => value = event.'+member+'} />); }\n')
        result=subprocess.run([str(ROOT/'scripts/gsxc'),str(wrong),'--out',str(root/'wrong-key')],capture_output=True,text=True)
        assert result.returncode==1 and 'keyboard event values only expose key' in result.stderr,result.stderr
print("B231 keyboard native/Wasm and diagnostics checks passed")

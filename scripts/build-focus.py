#!/usr/bin/env python3
"""Build the bounded synchronous focus/blur DOM-event proof."""
from pathlib import Path
import shutil
import subprocess
from example_profile import capture, finish, build_test_fixtures

ROOT = Path(__file__).resolve().parents[1]
OUT = ROOT / "build/focus-events"
MODEL = OUT / "model"
TOOL = ROOT / ".tools/goose-to-wasm-v2026.6-10-linux-x64"

def build():
    before, plan = capture(ROOT, "focus-events")
    OUT.mkdir(parents=True, exist_ok=True)
    subprocess.run([str(ROOT / "scripts/gsxc"), str(ROOT / "examples/forms/Focus.gsx"), "--namespace", "focus_events", "--out", str(MODEL)], cwd=ROOT, check=True)
    for name in ("focus_events.goose", "client.goose", "manifest.json"):
        shutil.copyfile(MODEL / name, OUT / name)
    subprocess.run([str(TOOL / "bin/goosew"), str(MODEL / "client.goose"), "--stdlib", str(TOOL / "stdlib-web"), "-O2", "--wasm-max-pages", "256", "-o", str(OUT / "focus.wasm")], cwd=ROOT, check=True)
    public = ROOT / "build/public"
    public.mkdir(parents=True, exist_ok=True)
    shutil.copyfile(OUT / "focus.wasm", public / "focus-events.wasm")
    page = (ROOT / "examples/text/page.goose.in").read_text().replace("__MODEL__", "focus_events").replace("__SLUG__", "focus-events").replace("Gandr text example", "Gandr focus and blur example")
    (OUT / "focus_events_page.goose").write_text(page)
    fixture = OUT / "fixture.goose"
    fixture.write_text('''import std; import os; import base64; import focus_events;
fn main() { var s=focus_events::initial(); let argv=args(); for i in argv.len { if i>0 { let event,ok=parse_int(argv[i]); assert(ok); focus_events::apply(s,event as i32); } } var out:u8[>..]=[]; focus_events::html(out,s); print(out); print("\\nSTATE|"); var image:focus_events::State[1]=[s]; var encoded:u8[>..]=[]; base64::encode(encoded,to_bytes(image)); print(encoded); print("\\nREAD|"); out=[]; format(out,focus_events::read(s,0)); print(out); print(","); out=[]; format(out,focus_events::read(s,1)); print(out); print("\\n"); }
''')
    if build_test_fixtures():
        subprocess.run([str(ROOT / "scripts/goose"), "build", "--debug", "--stdlib", str(ROOT / ".tools/goose-v2026.6-linux-x64/stdlib"), "-o", str(OUT / "fixture"), str(fixture)], cwd=ROOT, check=True)
    finish(ROOT, "focus-events", before, plan)
    return OUT

if __name__ == "__main__": build()

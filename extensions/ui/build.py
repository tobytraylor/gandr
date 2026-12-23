#!/usr/bin/env python3
"""Build the source-backed Gandr UI package preview.

Python only orchestrates Goose/GSX tools.  The generated page server remains
ordinary Goose so it can be included by the native reactor or inspected on its
own.  This deliberately uses the bounded ``--include`` composition supported
by gsxc; it is not a general package import resolver.
"""
from pathlib import Path
import hashlib
import json
import shutil
import subprocess

ROOT = Path(__file__).resolve().parents[2]
PACKAGE = ROOT / "extensions/ui"
OUT = ROOT / "build/packages/ui"
GENERATED = OUT / "generated"
PUBLIC = ROOT / "build/public"
OUT.mkdir(parents=True, exist_ok=True)
GENERATED.mkdir(parents=True, exist_ok=True)
PUBLIC.mkdir(parents=True, exist_ok=True)

source = PACKAGE / "examples/Buttons.gsx"
inputs = [source, PACKAGE / "src/Button.gsx", PACKAGE / "src/IconButton.gsx",
          PACKAGE / "src/Accordion.gsx", PACKAGE / "src/ToggleButton.gsx",
          PACKAGE / "src/Switch.gsx", PACKAGE / "src/Checkbox.gsx", PACKAGE / "styles/ui.css",
          PACKAGE / "src/Progress.gsx",
          PACKAGE / "src/TextField.gsx",
          ROOT / "packages/browser/solid-bridge.js"]
inputs += [PACKAGE / "README.md", ROOT / "docs/extensions/ui/guide.md"]
subprocess.run([
    str(ROOT / "scripts/gsxc"), str(source), "--out", str(GENERATED),
    "--namespace", "ui_example",
    "--include", str(PACKAGE / "src/Button.gsx"),
    "--include", str(PACKAGE / "src/IconButton.gsx"),
    "--include", str(PACKAGE / "src/Accordion.gsx"),
    "--include", str(PACKAGE / "src/ToggleButton.gsx"),
    "--include", str(PACKAGE / "src/Switch.gsx"),
    "--include", str(PACKAGE / "src/Checkbox.gsx"),
    "--include", str(PACKAGE / "src/Progress.gsx"),
    "--include", str(PACKAGE / "src/TextField.gsx"),
], cwd=ROOT, check=True)

tool = ROOT / ".tools/goose-to-wasm-v2026.6-10-linux-x64"
wasm = PUBLIC / "ui-primitives.wasm"
subprocess.run([
    str(tool / "bin/goosew"), str(GENERATED / "client.goose"),
    "--stdlib", str(tool / "stdlib-web"), "-O2", "--wasm-max-pages", "256",
    "-o", str(wasm),
], cwd=ROOT, check=True)
shutil.copy2(wasm, OUT / wasm.name)
shutil.copy2(PACKAGE / "styles/ui.css", OUT / "ui-primitives.css")
shutil.copy2(PACKAGE / "styles/ui.css", PUBLIC / "ui-primitives.css")

page = r'''namespace ui_example_page;
import std;
import os;
import base64;
import ui_example from "./generated";

extern fn r_reply_type(id:i64,status:i32,mime:i32,body:const u8[:]) -> bool;
var wasm:u8[>..]=[];
var bridge:u8[>..]=[];
var css:u8[>..]=[];

fn load_assets() {
    assert(read_file("build/public/ui-primitives.wasm", wasm));
    assert(read_file("packages/browser/solid-bridge.js", bridge));
    assert(read_file("build/public/ui-primitives.css", css));
}

fn handle(id:i64,path:const u8[:]) -> bool {
    if path == "/ui-primitives.wasm" { r_reply_type(id,200,3,wasm); return true; }
    if path == "/ui-primitives.css" { r_reply_type(id,200,4,css); return true; }
    if path == "/solid-bridge.js" { r_reply_type(id,200,2,bridge); return true; }
    if path != "/ui-primitives" { return false; }
    var state:ui_example::State[1]=[ui_example::initial()];
    assert(ui_example::valid(state[0]));
    var out:u8[>..]=[];
    out.append("<!doctype html><html lang=\"en\"><head><meta charset=\"utf-8\"><meta name=\"viewport\" content=\"width=device-width,initial-scale=1\"><title>Gandr UI primitives</title><link rel=\"stylesheet\" href=\"/ui-primitives.css\"></head><body><main><h1>Gandr UI primitives</h1><div id=\"solid-view\">");
    ui_example::html(out,state[0]);
    out.append("</div></main><script id=\"solid-state\" type=\"application/octet-stream\" data-wasm=\"/ui-primitives.wasm\">");
    base64::encode(out,to_bytes(state));
    out.append("</script><script type=\"module\" src=\"/solid-bridge.js\"></script></body></html>");
    r_reply_type(id,200,1,out); return true;
}
'''
(OUT / "ui_example_page.goose").write_text(page)
subprocess.run([
    str(ROOT / "scripts/goose"), "check", "--stdlib",
    str(ROOT / ".tools/goose-v2026.6-linux-x64/stdlib"),
    str(OUT / "ui_example_page.goose"),
], cwd=ROOT, check=True)

def digest(path: Path) -> str:
    return hashlib.sha256(path.read_bytes()).hexdigest()

manifest = {
    "version": 1,
    "name": "gandr-ui",
    "source": {str(path.relative_to(ROOT)): digest(path) for path in inputs},
    "outputs": {str(path.relative_to(ROOT)): digest(path) for path in
                [GENERATED / "ui_example.goose", GENERATED / "client.goose",
                 wasm, PUBLIC / "ui-primitives.css", OUT / "ui-primitives.css", OUT / "ui_example_page.goose"]},
    "routes": {"page": "/ui-primitives", "wasm": "/ui-primitives.wasm",
               "css": "/ui-primitives.css", "bridge": "/solid-bridge.js"},
    "documentCodeSource": {
        "example": "extensions/ui/examples/Buttons.gsx",
        "components": ["extensions/ui/src/Button.gsx", "extensions/ui/src/IconButton.gsx", "extensions/ui/src/Accordion.gsx", "extensions/ui/src/ToggleButton.gsx", "extensions/ui/src/Switch.gsx", "extensions/ui/src/Checkbox.gsx", "extensions/ui/src/Progress.gsx", "extensions/ui/src/TextField.gsx"],
        "stylesheet": "extensions/ui/styles/ui.css",
    },
    "coverage": ["native SSR source module", "Wasm artifact", "typed callback source", "native details disclosure"],
}
(OUT / "build-manifest.json").write_text(json.dumps(manifest, indent=2) + "\n")
print(OUT)

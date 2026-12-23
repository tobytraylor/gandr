#!/usr/bin/env python3
"""Native owner-image proof for the imported-helper async-view fixture.

The profile compiler is run by tests/async_imports.py.  This small companion
consumes that output so it can be rerun without rebuilding the browser client.
"""
from pathlib import Path
import os
import subprocess

ROOT = Path(__file__).resolve().parents[1]
OUT = Path(os.environ.get("GANDR_ASYNC_IMPORTS_VIEW_OUT",
                          ROOT / "build/async-imports-view"))
SOURCE = Path(os.environ.get("GANDR_ASYNC_IMPORTS_VIEW_SOURCE",
                            ROOT / "build/async-imports-view-source"))

def run(*args, check=True, **kwargs):
    return subprocess.run([str(value) for value in args], cwd=ROOT,
                          text=True, capture_output=True, check=check, **kwargs)


model_file = next(OUT.glob("*_model.goose"), None)
owner_file = next(OUT.glob("*_owner.goose"), None)
assert model_file and owner_file, sorted(path.name for path in OUT.glob("*.goose"))
model = model_file.stem
owner = owner_file.stem
state = OUT / "state.bin"
probe = OUT / "native-view-conformance.goose"
probe.write_text(f'''import std;
import os;
import async_tasks from "{ROOT / "packages/runtime/tasks"}";
import helpers from "{SOURCE}";
import {model};
import {owner};
namespace q=async_tasks;
fn main() {{
    var m={owner}::begin();
    let work,ok={owner}::take_work(m);
    assert(ok && work.kind==q::START);
    assert({owner}::complete(m,work.ticket,200,"17"));
    assert(m.status==q::SUCCEEDED && m.published.v1==37);
    let image:{model}::State[1]=[m.published];
    assert(write_file("{state}",to_bytes(image)));
    print("PASS imported-helper async-view native owner image");
}}
''')
binary = OUT / "native-view-conformance"
build = run(ROOT / "scripts/goose", "build", "--debug", "-o", binary,
            probe, check=False)
assert build.returncode == 0, build.stdout + build.stderr
result = subprocess.run([str(binary)], cwd=ROOT, text=True, capture_output=True)
assert result.returncode == 0, result.stdout + result.stderr
assert "PASS imported-helper async-view native owner image" in result.stdout
print("PASS imported-helper async-view native owner image")

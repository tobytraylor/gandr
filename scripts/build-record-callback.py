#!/usr/bin/env python3
"""Build and execute the flat-record callback proof."""
from pathlib import Path
import subprocess

root=Path(__file__).resolve().parents[1]
out=root/'build/record-callback'
tool=root/'.tools/goose-to-wasm-v2026.6-10-linux-x64'
subprocess.run([str(root/'scripts/gsxc'),'examples/components/RecordCallback.gsx','--namespace','record_callback','--out',str(out)],cwd=root,check=True)
(out/'conformance.goose').write_text('''import std;
import record_callback;
namespace model = record_callback;
fn main() {
    var state = model::initial(); assert(model::valid(state));
    var writes = model::Writes{};
    assert(model::stage(state, writes, 0, 0, -1, [], false, model::commit) == 1);
    assert(model::commit(state, writes) == 1);
    assert(state.v0.age == 38 && model::view(state.v0.name) == "Bea");
    print("PASS flat-record callback copies the parent-owned record by value");
}
''')
subprocess.run([str(root/'scripts/goose'),'build','--debug','-o',str(out/'conformance'),str(out/'conformance.goose')],cwd=root,check=True)
subprocess.run([str(tool/'bin/goosew'),str(out/'conformance.goose'),'--stdlib',str(tool/'stdlib-web'),'-O2','--wasm-max-pages','256','-o',str(out/'conformance.wasm')],cwd=root,check=True)
subprocess.run([str(out/'conformance')],cwd=root,check=True)
subprocess.run(['node','tests/record_callback.mjs'],cwd=root,check=True)
subprocess.run(['python3','tests/record_callback.py'],cwd=root,check=True)

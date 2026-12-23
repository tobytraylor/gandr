#!/usr/bin/env python3
"""Exercise nested-leaf token 63 and the conservative overflow fallback."""
from pathlib import Path
import base64, json, os, subprocess

ROOT = Path(__file__).resolve().parents[1]; OUT = ROOT / "build/nested-leaf-overflow"; GEN = OUT / "generated"
OUT.mkdir(parents=True, exist_ok=True); env = {**os.environ, "GANDR_REPO_ROOT": str(ROOT), "GANDR_PROJECT_ROOT": str(ROOT)}
names = [f"field_{i}" for i in range(65)]
fields = ", ".join(f"{name}: i64" for name in names)
zero = ", ".join(f"{name}: 0" for name in names)
bit63 = ", ".join(f"{name}: {1 if name == 'field_63' else 0}" for name in names)
bit64 = ", ".join(f"{name}: {1 if name == 'field_64' else 0}" for name in names)
markup = "\n".join(f"            <p>{{value.{name}}}</p>" for name in names)
source_text = f'''struct Wide {{ {fields} }}
fn App() {{
    signal value = Wide {{ {zero} }};
    return (<main>
        <button onClick={{() => value = Wide {{ {bit63} }}}}>Bit63</button>
        <button onClick={{() => value = Wide {{ {bit64} }}}}>Overflow</button>
{markup}
    </main>);
}}
'''
source = OUT / "NestedLeafOverflow.gsx"; source.write_text(source_text)
subprocess.run([str(ROOT / "scripts/gsxc"), str(source), "--namespace", "nested_leaf_overflow", "--out", str(GEN)], cwd=ROOT, env=env, check=True)
model = (GEN / "nested_leaf_overflow.goose").read_text(); assert "9223372036854775808" in model, "bit63 token was not emitted as u64"
assert '"leaf_deps":0' not in (GEN / "manifest.json").read_text(), "manifest should retain leaf metadata for bounded paths"
manifest = json.loads((GEN / "manifest.json").read_text()); assert len(manifest["bindings"]) == 65
fixture = GEN / "fixture.goose"; fixture.write_text('import std; import os; import base64; import nested_leaf_overflow;\nfn main() { var s=nested_leaf_overflow::initial(); var image:nested_leaf_overflow::State[1]=[s]; var out:u8[>..]=[]; base64::encode(out,to_bytes(image)); print(out); }\n')
binary = OUT / "fixture"; subprocess.run([str(ROOT / "scripts/goose"), "build", "--debug", "-o", str(binary), str(fixture)], cwd=ROOT, env=env, check=True)
image = subprocess.check_output([str(binary)], cwd=ROOT, env=env, text=True).strip(); assert base64.b64decode(image); (OUT / "initial.b64").write_text(image)
(OUT / "events.json").write_text(json.dumps({"bit63": 0, "overflow": 1}))
tool = ROOT / ".tools/goose-to-wasm-v2026.6-10-linux-x64"; subprocess.run([str(tool / "bin/goosew"), str(GEN / "client.goose"), "--stdlib", str(tool / "stdlib-web"), "-O2", "-o", str(OUT / "app.wasm")], cwd=ROOT, env=env, check=True)
subprocess.run(["node", str(ROOT / "tests/nested_leaf_overflow.mjs")], cwd=ROOT, env=env, check=True)
print("PASS nested leaf bit63 emission and bit64 conservative fallback")

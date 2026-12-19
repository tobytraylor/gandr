#!/usr/bin/env python3
"""Native/Wasm artifact build checks for canonical trailing-block flush scopes."""
from pathlib import Path
import json
import subprocess
import tempfile

ROOT = Path(__file__).resolve().parents[1]
GSXC = ROOT / "scripts/gsxc"
GOOSE = ROOT / "scripts/goose"
SOURCE = ROOT / "examples/reactivity/FlushScopes.gsx"

def rejected(source: str, fragment: str, *options: str):
    with tempfile.TemporaryDirectory(prefix="gandr-flush-reject-") as d:
        path = Path(d) / "source.gsx"
        path.write_text(source)
        result = subprocess.run([str(GSXC), str(path), "--out", str(Path(d) / "out"), *options], capture_output=True, text=True)
        assert result.returncode == 1 and fragment in result.stderr, result.stderr

def compile_case(source_path: Path, out: Path):
    out.mkdir(parents=True, exist_ok=True)
    subprocess.run([str(GSXC), str(source_path), "--out", str(out), "--namespace", "flush_model"], cwd=ROOT, check=True)
    manifest = json.loads((out / "manifest.json").read_text())
    fixture = out / "fixture.goose"
    fixture.write_text(f'''import std;
import os;
import flush_model;
fn main() {{
    let argv = args();
    var image: flush_model::State[1] = [flush_model::initial()];
    assert(write_file(argv[1], bytes_of(image)));
    var s = image[0];
    flush_model::apply(s, 0);
    var rendered: u8[>..] = [];
    for i in FIELD_COUNT {{ if i > 0 {{ rendered.push(','); }} format(rendered, flush_model::read(s, i as i32)); }}
    print(rendered);
}}
'''.replace("FIELD_COUNT", str(len(manifest["fields"]))))
    native = out / "fixture"
    subprocess.run([str(GOOSE), "build", "--debug", "-o", str(native), str(fixture)], cwd=out, check=True)
    actual = subprocess.check_output([str(native), str(out / "state.bin")], cwd=out, text=True).strip()
    assert actual == "3,0,3,3,2", actual
    wasm = ROOT / ".tools/goose-to-wasm-v2026.6-10-linux-x64"
    subprocess.run([str(wasm / "bin/goosew"), str(out / "client.goose"), "--stdlib", str(wasm / "stdlib-web"), "-O2", "-o", str(out / "app.wasm")], cwd=ROOT, check=True)

def main():
    with tempfile.TemporaryDirectory(prefix="gandr-flush-scopes-compile-") as d:
        compile_case(SOURCE, Path(d))
    # Ordinary flush() remains part of the collection profile even though
    # trailing-block scopes are deliberately unsupported there.
    with tempfile.TemporaryDirectory(prefix="gandr-collection-flush-") as d:
        subprocess.run([
            str(GSXC), str(ROOT / "packages/runtime/collections/Checks.gsx"),
            "--collections", "--support", str(ROOT / "packages/runtime/collections/checks-data.goose"),
            "--out", d,
        ], cwd=ROOT, check=True)
    compile_case(SOURCE, ROOT / "build/flush-scopes")
    rejected('fn App() { signal count = 0; return (<button onClick={() => { flush(() => { count = 1; }); }}>Go</button>); }', "trailing block form")
    rejected('fn App() { signal count = 0; return (<button onClick={() => { flush() { count = 1; } }}>Go</button>); }', "flush scopes are not supported", "--collections", "--support", str(ROOT / "packages/runtime/collections/collections_runtime.goose"))
    print("flush scope native/Wasm build checks passed")

if __name__ == "__main__":
    main()

from pathlib import Path
import subprocess

ROOT = Path(__file__).resolve().parents[1]
OUT = ROOT / "build/callback-argument-snapshot"
OUT.mkdir(parents=True, exist_ok=True)
subprocess.run([str(ROOT / "scripts/gsxc"), str(ROOT / "examples/components/CallbackArgumentSnapshot.gsx"), "--out", str(OUT), "--namespace", "callback_argument_snapshot", "--root", "App"], cwd=ROOT, check=True)
(OUT / "fixture.goose").write_text('''import std;
import os;
import callback_argument_snapshot;
fn main() {
    let argv = args(); var image: callback_argument_snapshot::State[1] = [callback_argument_snapshot::initial()];
    assert(write_file(argv[1], to_bytes(image))); var s = image[0];
    callback_argument_snapshot::apply(s, 0);
    assert(s.v0 == 1 && s.v1 == 0);
    callback_argument_snapshot::apply(s, 2);
    assert(callback_argument_snapshot::view(s.v2) == "after-again" && callback_argument_snapshot::view(s.v3) == "before π 🪿" && callback_argument_snapshot::view(s.v4) == "before π 🪿");
    callback_argument_snapshot::apply(s, 3);
    assert(s.v5.count == 5 && s.v6 == 4);
    callback_argument_snapshot::apply(s, 1);
    assert(s.v0 == 3 && s.v1 == 2);
    callback_argument_snapshot::apply(s, 4);
    assert(callback_argument_snapshot::view(s.v3) == "literal π 🪿" && callback_argument_snapshot::view(s.v4) == "literal π 🪿");
    callback_argument_snapshot::apply(s, 5);
    assert(s.v7 == 1 && s.v8 == 0);
    print("PASS callback event snapshots its argument before flush");
}
''')
native = OUT / "fixture"
subprocess.run([str(ROOT / "scripts/goose"), "build", "--debug", "-o", str(native), str(OUT / "fixture.goose")], cwd=ROOT, check=True)
subprocess.run([str(native), str(OUT / "state.bin")], cwd=ROOT, check=True)
tool = ROOT / ".tools/goose-to-wasm-v2026.6-10-linux-x64"
subprocess.run([str(tool / "bin/goosew"), str(OUT / "client.goose"), "--stdlib", str(tool / "stdlib-web"), "-O2", "-o", str(OUT / "app.wasm")], cwd=ROOT, check=True)
subprocess.run(["node", str(ROOT / "tests/callback_argument_snapshot.mjs")], cwd=ROOT, check=True)

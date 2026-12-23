from pathlib import Path
import subprocess, tempfile

ROOT = Path(__file__).resolve().parents[1]
OUT = ROOT / "build/callback-flush"
OUT.mkdir(parents=True, exist_ok=True)
subprocess.run([str(ROOT / "scripts/gsxc"), str(ROOT / "examples/components/CallbackFlush.gsx"), "--out", str(OUT), "--namespace", "callback_flush", "--root", "App"], cwd=ROOT, check=True)
fixture = OUT / "fixture.goose"
fixture.write_text('''import std;
import os;
import callback_flush;
fn main() {
    let argv = args(); var image: callback_flush::State[1] = [callback_flush::initial()];
    assert(write_file(argv[1], to_bytes(image))); var s = image[0];
    callback_flush::apply(s, 0);
    assert(s.v0 == 2 && s.v1 == 2 && callback_flush::view(s.v2) == "π 🪿" && callback_flush::view(s.v3) == "old");
    print("PASS callback return-valued flush native");
}
''')
native = OUT / "fixture"
subprocess.run([str(ROOT / "scripts/goose"), "build", "--debug", "-o", str(native), str(fixture)], cwd=ROOT, check=True)
subprocess.run([str(native), str(OUT / "state.bin")], cwd=ROOT, check=True)
tool = ROOT / ".tools/goose-to-wasm-v2026.6-10-linux-x64"
subprocess.run([str(tool / "bin/goosew"), str(OUT / "client.goose"), "--stdlib", str(tool / "stdlib-web"), "-O2", "-o", str(OUT / "app.wasm")], cwd=ROOT, check=True)
subprocess.run(["node", str(ROOT / "tests/callback_flush.mjs")], cwd=ROOT, check=True)

with tempfile.TemporaryDirectory(prefix="gandr-keyed-callback-flush-") as d:
    bad = Path(d) / "Bad.gsx"
    bad.write_text("struct User { id: i64 } fn key(user: User) -> i64 { return user.id; } fn Forward<onChange: fn(i64)>() { return <button onClick={() => onChange(1)}>Go</button>; } fn Row(user: User) { signal count = 0; signal seen = 0; fn local(value: i64) { count = value; seen = flush() { count = 2; latest(count) }; } return <Forward onChange={local} />; } fn App() { signal users = [User { id: 1 }]; return <For each={users} keyed={key}>{user => <Row user={user} />}</For>; }\n")
    rejected = subprocess.run([str(ROOT / "scripts/gsxc"), str(bad), "--out", str(Path(d) / "out")], cwd=ROOT, capture_output=True, text=True)
    assert rejected.returncode == 0, rejected.stderr
    bad.write_text("struct User { id: i64 } fn key(user: User) -> i64 { return user.id; } fn Forward<onChange: fn(i64)>() { return <button onClick={() => onChange(1)}>Go</button>; } fn Row(user: User) { signal count = 0; fn local(value: i64) { count = value; flush() { count = 2; } } return <Forward onChange={local} />; } fn App() { signal users = [User { id: 1 }]; return <For each={users} keyed={key}>{user => <Row user={user} />}</For>; }\n")
    rejected = subprocess.run([str(ROOT / "scripts/gsxc"), str(bad), "--out", str(Path(d) / "void-out")], cwd=ROOT, capture_output=True, text=True)
    assert rejected.returncode == 0, rejected.stderr

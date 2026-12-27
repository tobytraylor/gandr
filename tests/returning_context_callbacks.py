#!/usr/bin/env python3
"""Native/Wasm proof for inherited pure returning callback projections."""
from pathlib import Path
import base64, json, os, re, subprocess

ROOT = Path(__file__).resolve().parents[1]
OUT = ROOT / "build/returning-context-callbacks"
GEN = OUT / "generated"
OUT.mkdir(parents=True, exist_ok=True)
env = {**os.environ, "GANDR_REPO_ROOT": str(ROOT), "GANDR_PROJECT_ROOT": str(ROOT)}
source = ROOT / "examples/components/ReturningContextCallback.gsx"
subprocess.run([str(ROOT / "scripts/gsxc"), str(source), "--namespace", "returning_context_callback", "--out", str(GEN)], cwd=ROOT, env=env, check=True)
manifest = json.loads((GEN / "manifest.json").read_text())
event = manifest["events"][0]["id"]
fixture = GEN / "fixture.goose"
fixture.write_text('''import std; import base64; import returning_context_callback;
fn main() {
    var s=returning_context_callback::initial();
    var html:u8[>..]=[]; returning_context_callback::html(html,s); print(html);
    var image:returning_context_callback::State[1]=[s]; var encoded:u8[>..]=[]; base64::encode(encoded,to_bytes(image)); print(encoded);
}
''')
binary = OUT / "fixture"
subprocess.run([str(ROOT / "scripts/goose"), "build", "--debug", "-o", str(binary), str(fixture)], cwd=ROOT, env=env, check=True)
native_lines = subprocess.check_output([str(binary)], cwd=ROOT, env=env, text=True).splitlines()
assert re.search(r'<p data-gs-node="[0-9]+"><span data-gs-text="[0-9]+">13</span></p>', native_lines[0]), native_lines[0]
assert ">103</span>" not in native_lines[0], native_lines[0]
image = native_lines[1].strip()
(OUT / "initial.b64").write_text(image)
(OUT / "event.json").write_text(json.dumps({"id": event}))
tool = ROOT / ".tools/goose-to-wasm-v2026.6-10-linux-x64"
subprocess.run([str(tool / "bin/goosew"), str(GEN / "client.goose"), "--stdlib", str(tool / "stdlib-web"), "-O2", "-o", str(OUT / "app.wasm")], cwd=ROOT, env=env, check=True)
bad_missing = OUT / "missing.gsx"
bad_missing.write_text("fn Consumer() from (format: fn(i64) -> i64) { return <p>{format(3)}</p>; }\nfn App() { return <Consumer />; }\n")
failed = subprocess.run([str(ROOT / "scripts/gsxc"), str(bad_missing), "--out", str(OUT / "missing-out")], cwd=ROOT, env=env, text=True, capture_output=True)
assert failed.returncode != 0 and "missing context value" in failed.stderr.lower(), failed.stderr
bad_signature = OUT / "signature.gsx"
bad_signature.write_text("fn Provider<format: fn(bool) -> i64>(children: Children) { return <>{children}</>; }\nfn Consumer() from (format: fn(i64) -> i64) { return <p>{format(3)}</p>; }\nfn App() { fn project(value: bool) -> i64 { return 1; } return <Provider format={project}><Consumer /></Provider>; }\n")
failed = subprocess.run([str(ROOT / "scripts/gsxc"), str(bad_signature), "--out", str(OUT / "signature-out")], cwd=ROOT, env=env, text=True, capture_output=True)
assert failed.returncode != 0 and "context callback signature" in failed.stderr.lower(), failed.stderr
bad_result = OUT / "result-signature.gsx"
bad_result.write_text("fn Provider<format: fn(i64) -> bool>(children: Children) { return <>{children}</>; }\nfn Consumer() from (format: fn(i64) -> i64) { return <p>{format(3)}</p>; }\nfn App() { fn project(value: i64) -> bool { return value > 0; } return <Provider format={project}><Consumer /></Provider>; }\n")
failed = subprocess.run([str(ROOT / "scripts/gsxc"), str(bad_result), "--out", str(OUT / "result-signature-out")], cwd=ROOT, env=env, text=True, capture_output=True)
assert failed.returncode != 0 and "context callback signature" in failed.stderr.lower(), failed.stderr
assert "expects fn(i64) -> i64, received fn(i64) -> bool" in failed.stderr, failed.stderr
bad_async = OUT / "async.gsx"
bad_async.write_text("fn Provider<format: fn(i64) -> i64>(children: Children) { return <>{children}</>; }\nfn Consumer() from (format: fn(i64) -> i64) { return <p>{format(3)}</p>; }\nfn App() { signal value = 0; return <Provider format={value}><Consumer /></Provider>; }\n")
failed = subprocess.run([str(ROOT / "scripts/gsxc"), str(bad_async), "--async-view", "--functions", str(ROOT / "examples/async/Parallel.gsx"), "--support", str(ROOT / "examples/async/signal-capabilities.goose"), "--out", str(OUT / "async-out")], cwd=ROOT, env=env, text=True, capture_output=True)
assert failed.returncode != 0 and "ancestor context is supported only in the default synchronous profile" in failed.stderr.lower(), failed.stderr
bad_keyed = OUT / "keyed.gsx"
bad_keyed.write_text("struct User { id: i64 }\nfn key(user: User) -> i64 { return user.id; }\nfn Provider<format: fn(i64) -> i64>(children: Children) { return <>{children}</>; }\nfn Consumer() from (format: fn(i64) -> i64) { return <p>{format(3)}</p>; }\nfn App() { signal users = [User { id: 1 }]; fn project(value: i64) -> i64 { return value + 1; } return <Provider format={project}><For each={users} keyed={key}>{user => <Consumer />}</For></Provider>; }\n")
failed = subprocess.run([str(ROOT / "scripts/gsxc"), str(bad_keyed), "--out", str(OUT / "keyed-out")], cwd=ROOT, env=env, text=True, capture_output=True)
assert failed.returncode != 0 and "returning callback context inside keyed rows" in failed.stderr, failed.stderr
other_package = OUT / "other_messages"
other_package.mkdir(exist_ok=True)
other_enum = other_package / "other_messages.goose"
other_enum.write_text("namespace other_messages; enum Locale { en, fr, es }\n")
bad_enum = OUT / "enum-result.gsx"
bad_enum.write_text("import messages from \"../../examples/server_enums/messages\"; import other_messages from \"./other_messages\";\nfn Provider<format: fn(i64) -> messages::Locale>(children: Children) { return <>{children}</>; }\nfn Consumer() from (format: fn(i64) -> other_messages::Locale) { return <p>enum</p>; }\nfn App() { fn project(value: i64) -> messages::Locale { return messages::Locale.en; } return <Provider format={project}><Consumer /></Provider>; }\n")
failed = subprocess.run([str(ROOT / "scripts/gsxc"), str(bad_enum), "--out", str(OUT / "enum-result-out")], cwd=ROOT, env=env, text=True, capture_output=True)
assert failed.returncode != 0 and "context callback signature" in failed.stderr.lower(), failed.stderr
assert "expects fn(i64) -> other_messages::Locale, received fn(i64) -> messages::Locale" in failed.stderr, failed.stderr
subprocess.run(["node", str(ROOT / "tests/returning_context_callbacks.mjs")], cwd=ROOT, env=env, check=True)
print("PASS inherited returning callback context native/Wasm, resume and rejects")

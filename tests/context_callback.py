#!/usr/bin/env python3
from pathlib import Path
import json, os, subprocess

ROOT = Path(__file__).resolve().parents[1]; OUT = ROOT / "build/b011-context-callback"; OUT.mkdir(parents=True, exist_ok=True)
SOURCE = ROOT / "examples/reactivity/ContextCallback.gsx"; env = {**os.environ, "GANDR_REPO_ROOT": str(ROOT), "GANDR_PROJECT_ROOT": str(ROOT)}
subprocess.run([str(ROOT / "scripts/gsxc"), str(SOURCE), "--namespace", "context_callback_model", "--out", str(OUT / "generated")], cwd=ROOT, env=env, check=True)
manifest = json.loads((OUT / "generated/manifest.json").read_text()); consumer = next(x for x in manifest["instances"] if x["component"] == "Consumer"); assert consumer["props"]["onSelect"]["type"] == "fn(i64)"
fixture = OUT / "generated/fixture.goose"; fixture.write_text("""import std;
import context_callback_model;
fn main() {
    var s = context_callback_model::initial(); var w = context_callback_model::Writes{};
    assert(context_callback_model::read(s,0)==0); assert(context_callback_model::stage(s,w,0,context_callback_model::commit)!=0); context_callback_model::commit(s,w); assert(context_callback_model::read(s,0)==5);
    print("PASS inherited typed callback preserves owner authority");
}
""")
binary = OUT / "fixture"; subprocess.run([str(ROOT / "scripts/goose"), "build", "--debug", "-o", str(binary), str(fixture)], cwd=ROOT, env=env, check=True); subprocess.run([str(binary)], cwd=ROOT, env=env, check=True)
tool = ROOT / ".tools/goose-to-wasm-v2026.6-10-linux-x64"; client = OUT / "generated/client.goose"; client.write_text(client.read_text().replace("fn main() {}", "export fn test_seed() { image[0] = context_callback_model::initial(); resumed = true; }\nfn main() {}"))
subprocess.run([str(tool / "bin/goosew"), str(client), "--stdlib", str(tool / "stdlib-web"), "-O2", "-o", str(OUT / "app.wasm")], cwd=ROOT, env=env, check=True); subprocess.run(["node", str(ROOT / "tests/context_callback.mjs")], cwd=ROOT, env=env, check=True)
bad = OUT / "bad.gsx"; bad.write_text("fn Provider<onSelect: fn(bool)>(children: Children) { return <>{children}</>; }\nfn Consumer() from (onSelect: fn(i64)) { return <button onClick={() => onSelect(5)}>Go</button>; }\nfn App() { signal total = 0; fn select(value: bool) { total = 1; } return <Provider onSelect={select}><Consumer /></Provider>; }\n")
rejected = subprocess.run([str(ROOT / "scripts/gsxc"), str(bad), "--namespace", "bad_context_callback", "--out", str(OUT / "bad")], cwd=ROOT, env=env, text=True, capture_output=True); assert rejected.returncode != 0 and "context callback signature" in rejected.stderr.lower(), rejected.stderr
zero = ROOT / "examples/reactivity/ContextCallbackZero.gsx"; accepted = subprocess.run([str(ROOT / "scripts/gsxc"), str(zero), "--namespace", "context_callback_zero_model", "--out", str(OUT / "zero")], cwd=ROOT, env=env, text=True, capture_output=True); assert accepted.returncode == 0, accepted.stderr
keyed = OUT / "keyed.gsx"; keyed.write_text("struct User { id: i64 }\nfn key(user: User) -> i64 { return user.id; }\nfn Provider<onSelect: fn(i64)>(children: Children) { return <>{children}</>; }\nfn Consumer() from (onSelect: fn(i64)) { return <button onClick={() => onSelect(1)}>Go</button>; }\nfn App() { signal users = [User { id: 1 }]; signal total = 0; fn select(value: i64) { total += value; } return <Provider onSelect={select}><For each={users} keyed={key}>{ user => <Consumer /> }</For></Provider>; }\n")
keyed_result = subprocess.run([str(ROOT / "scripts/gsxc"), str(keyed), "--namespace", "keyed_context_callback", "--out", str(OUT / "keyed")], cwd=ROOT, env=env, text=True, capture_output=True); assert keyed_result.returncode == 0, keyed_result.stderr

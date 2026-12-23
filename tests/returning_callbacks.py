#!/usr/bin/env python3
"""B011 proof for non-escaping, pure returning callback props."""
from pathlib import Path
import json, os, subprocess

ROOT = Path(__file__).resolve().parents[1]
OUT = ROOT / "build/returning-callbacks"
GEN = OUT / "generated"
OUT.mkdir(parents=True, exist_ok=True)
env = {**os.environ, "GANDR_REPO_ROOT": str(ROOT), "GANDR_PROJECT_ROOT": str(ROOT)}
source = ROOT / "examples/components/ReturningCallback.gsx"
subprocess.run([str(ROOT / "scripts/gsxc"), str(source), "--namespace", "returning_callback", "--out", str(GEN)], cwd=ROOT, env=env, check=True)
manifest = json.loads((GEN / "manifest.json").read_text())
assert len(manifest["events"]) == 2
fixture = GEN / "fixture.goose"
fixture.write_text('import std; import os; import base64; import returning_callback;\nfn main() { var s=returning_callback::initial(); let argv=args(); for i in argv.len { if i>0 { let id,ok=parse_int(argv[i]); assert(ok); returning_callback::apply(s,id as i32); assert(returning_callback::valid(s)); } } var image:returning_callback::State[1]=[s]; var out:u8[>..]=[]; out.append("["); format(out,returning_callback::read(s,0)); out.append(","); format(out,returning_callback::read(s,1)); out.append("]|"); base64::encode(out,to_bytes(image)); print(out); }\n')
binary = OUT / "fixture"
subprocess.run([str(ROOT / "scripts/goose"), "build", "--debug", "-o", str(binary), str(fixture)], cwd=ROOT, env=env, check=True)
def run(*events):
    result = subprocess.check_output([str(binary), *map(str, events)], cwd=ROOT, env=env, text=True).strip()
    values, image = result.split("|", 1)
    return json.loads(values), image
initial, initial_image = run()
assert initial == [3, 10], initial
assert run(0)[0] == [4, 10], run(0)
assert run(1)[0] == [3, 11], run(1)
# Boolean literals have no child node IDs; they must still work in a pure
# conditional projection without confusing AST metadata for an expression.
conditional = source.read_text().replace("return value + offset;", "return true ? value : offset;")
conditional_path = OUT / "conditional.gsx"; conditional_path.write_text(conditional)
subprocess.run([str(ROOT / "scripts/gsxc"), str(conditional_path), "--out", str(OUT / "conditional-out")], cwd=ROOT, env=env, check=True)
(OUT / "initial.b64").write_text(initial_image)
(OUT / "events.json").write_text(json.dumps({"amount": 0, "offset": 1}))
tool = ROOT / ".tools/goose-to-wasm-v2026.6-10-linux-x64"
subprocess.run([str(tool / "bin/goosew"), str(GEN / "client.goose"), "--stdlib", str(tool / "stdlib-web"), "-O2", "-o", str(OUT / "app.wasm")], cwd=ROOT, env=env, check=True)
subprocess.run(["node", str(ROOT / "tests/returning_callbacks.mjs")], cwd=ROOT, env=env, check=True)
# Returning callbacks stay pure projections.  Helper/resource calls are
# rejected instead of slipping through declaration-only resource analysis.
impure = source.read_text().replace("return value + offset;", "return consume(value);")
bad = OUT / "impure.gsx"; bad.write_text(impure)
failed = subprocess.run([str(ROOT / "scripts/gsxc"), str(bad), "--out", str(OUT / "impure-out")], cwd=ROOT, env=env, text=True, capture_output=True)
assert failed.returncode != 0 and "returning callback" in failed.stderr.lower(), failed.stderr
mismatch = source.read_text().replace("fn Formatter<format: fn(i64) -> i64>", "fn Formatter<format: fn(bool) -> i64>")
bad = OUT / "mismatch.gsx"; bad.write_text(mismatch)
failed = subprocess.run([str(ROOT / "scripts/gsxc"), str(bad), "--out", str(OUT / "mismatch-out")], cwd=ROOT, env=env, text=True, capture_output=True)
assert failed.returncode != 0 and "callback" in failed.stderr.lower(), failed.stderr
# Both declarations are valid independently, so this reaches the signature
# comparison rather than the unsupported-type diagnostic.
void_mismatch = source.read_text().replace("format: fn(i64) -> i64", "format: fn(i64)")
bad = OUT / "void-mismatch.gsx"; bad.write_text(void_mismatch)
failed = subprocess.run([str(ROOT / "scripts/gsxc"), str(bad), "--out", str(OUT / "void-mismatch-out")], cwd=ROOT, env=env, text=True, capture_output=True)
assert failed.returncode != 0 and "callback result signature" in failed.stderr, failed.stderr
# Resource handles hidden in a conditional must not lose their nominal
# ownership just because the projected expression itself returns an integer.
resource_adapter = OUT / "adapter.goose"
resource_adapter.write_text("namespace adapter; fn open() -> i64 { return 7; } fn read(value:i64) -> i64 { return value; } fn close(value:i64) -> bool { return true; }\n")
resource_source = '''import adapter from "./adapter";
resource Body { issuer adapter::open() -> Body; consume adapter::read(Body) -> i64; cleanup adapter::close(Body) -> bool; }
fn Formatter<format: fn(i64) -> i64>(amount:i64) { return <p>{format(amount)}</p>; }
fn App() { let body = adapter::open(); fn project(value:i64) -> i64 { return body == body ? value : 0; } return <Formatter amount={1} format={project} />; }
'''
bad = OUT / "resource-capture.gsx"; bad.write_text(resource_source)
failed = subprocess.run([str(ROOT / "scripts/gsxc"), str(bad), "--out", str(OUT / "resource-capture-out")], cwd=ROOT, env=env, text=True, capture_output=True)
assert failed.returncode != 0 and ("resource" in failed.stderr.lower() or "handle" in failed.stderr.lower()), failed.stderr
event_projection = source.read_text().replace('return <p>{format(amount)}</p>;', 'signal result = 0; return <button onClick={() => result = format(amount)}>{result}</button>;')
bad = OUT / "event-projection.gsx"; bad.write_text(event_projection)
failed = subprocess.run([str(ROOT / "scripts/gsxc"), str(bad), "--out", str(OUT / "event-projection-out")], cwd=ROOT, env=env, text=True, capture_output=True)
assert failed.returncode != 0 and "require a render expression" in failed.stderr, failed.stderr
returning_context = '''fn Consumer() from(format: fn(i64) -> i64) { return <p>{format(3)}</p>; }
fn Provider<format: fn(i64) -> i64>(children: Children) { return <>{children}</>; }
fn App() { fn project(value:i64) -> i64 { return value + 1; } return <Provider format={project}><Consumer /></Provider>; }
'''
context_source = OUT / "returning-context.gsx"; context_source.write_text(returning_context)
accepted = subprocess.run([str(ROOT / "scripts/gsxc"), str(context_source), "--out", str(OUT / "returning-context-out")], cwd=ROOT, env=env, text=True, capture_output=True)
assert accepted.returncode == 0, accepted.stderr
print("PASS native and generated Wasm returning callback projection proof")

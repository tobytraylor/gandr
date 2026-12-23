#!/usr/bin/env python3
"""Native/Wasm/LSP proof for nominal imported-enum returning results."""
from pathlib import Path
import base64
import json
import os
import re
import select
import subprocess

ROOT = Path(__file__).resolve().parents[1]
OUT = ROOT / "build/returning-enum-result"
GEN = OUT / "generated"
OUT.mkdir(parents=True, exist_ok=True)
env = {**os.environ, "GANDR_REPO_ROOT": str(ROOT), "GANDR_PROJECT_ROOT": str(ROOT)}
source = ROOT / "examples/components/ReturningEnumResult.gsx"
subprocess.run([str(ROOT / "scripts/gsxc"), str(source), "--namespace", "returning_enum_result", "--out", str(GEN)], cwd=ROOT, env=env, check=True)
manifest = json.loads((GEN / "manifest.json").read_text())
signature = "fn(messages::Locale) -> messages::Locale"
assert any(value.get("type") == signature for instance in manifest["instances"] for value in instance.get("props", {}).values()), manifest["instances"]
assert any(value.get("type") == "messages::Locale" for value in manifest["bindings"]), manifest["bindings"]

fixture = GEN / "fixture.goose"
fixture.write_text("""import std; import os; import base64; import messages from "../../../examples/server_enums"; import returning_enum_result;
fn main() { var s=returning_enum_result::initial(); let argv=args(); for i in argv.len { if i>0 { let id,ok=parse_int(argv[i]); assert(ok); returning_enum_result::apply(s,id as i32); } } var image:returning_enum_result::State[1]=[s]; var out:u8[>..]=[]; base64::encode(out,to_bytes(image)); out.push(124); var html:u8[>..]=[]; returning_enum_result::html(html,s); out.append(html); print(out); }
""")
binary = OUT / "fixture"
subprocess.run([str(ROOT / "scripts/goose"), "build", "--debug", "-o", str(binary), str(fixture)], cwd=ROOT, env=env, check=True)

def native(*events):
    encoded, markup = subprocess.check_output([str(binary), *map(str, events)], cwd=ROOT, env=env, text=True).strip().split("|", 1)
    return base64.b64decode(encoded), markup

def paragraph(markup):
    match = re.search(r"<p(?:\s[^>]*)?>(.*?)</p>", markup, re.S)
    assert match, markup
    return re.sub(r"<[^>]+>", "", match.group(1)).strip()

initial, markup = native()
assert paragraph(markup) == "Locale.en", markup
es, markup = native(0)
assert paragraph(markup) == "Locale.es", markup
equal, markup = native(1)
assert paragraph(markup) == "Locale.en", markup
captured, markup = native(2)
assert paragraph(markup) == "Locale.es", markup
(OUT / "initial.bin").write_bytes(initial)
(OUT / "events.json").write_text(json.dumps({"spanish": 0, "english": 1, "preferSpanish": 2}) + "\n")

tool = ROOT / ".tools/goose-to-wasm-v2026.6-10-linux-x64"
subprocess.run([str(tool / "bin/goosew"), str(GEN / "client.goose"), "--stdlib", str(tool / "stdlib-web"), "-O2", "-o", str(OUT / "app.wasm")], cwd=ROOT, env=env, check=True)
subprocess.run(["node", str(ROOT / "tests/returning_enum_result.mjs")], cwd=ROOT, env=env, check=True)

bad_root = OUT / "nominal-mismatch"; bad_root.mkdir(exist_ok=True)
bad_source = bad_root / "source"; bad_source.mkdir(exist_ok=True)
(bad_source / "messages.goose").write_text((ROOT / "examples/server_enums/messages.goose").read_text())
other_dir = bad_root / "other"; other_dir.mkdir(exist_ok=True)
(other_dir / "other.goose").write_text("namespace other; enum Locale { en, fr, es }\n")
bad = bad_root / "Bad.gsx"
bad.write_text(source.read_text().replace('import messages from "../server_enums/messages";', 'import messages from "./source";\nimport other from "./other";').replace("fn choose(value: messages::Locale) -> messages::Locale", "fn choose(value: messages::Locale) -> other::Locale").replace("return preferSpanish ? messages::Locale.es: value;", "return other::Locale.es;"))
failed = subprocess.run([str(ROOT / "scripts/gsxc"), str(bad), "--namespace", "bad_returning_enum_result", "--out", str(OUT / "bad")], cwd=ROOT, env=env, text=True, capture_output=True)
assert failed.returncode != 0 and "callback result signature" in (failed.stdout + failed.stderr).lower(), failed.stdout + failed.stderr

subprocess.run([str(ROOT / "scripts/gsxc"), "--help"], cwd=ROOT, env=env, check=True, stdout=subprocess.DEVNULL)
lsp_package = OUT / "server_enums"; lsp_package.mkdir(exist_ok=True)
(lsp_package / "messages.goose").write_text((ROOT / "examples/server_enums/messages.goose").read_text())
body = source.read_text().replace('import messages from "../server_enums/messages";', 'import messages from "./server_enums/messages";')
uri = (OUT / "ReturningEnumResult.gsx").as_uri()
def send(stream, message):
    data = json.dumps(message, ensure_ascii=False).encode(); stream.write(f"Content-Length: {len(data)}\r\n\r\n".encode() + data); stream.flush()
def receive(stream):
    headers = {}
    while True:
        line = stream.readline(); assert line
        if line in (b"\r\n", b"\n"): break
        key, value = line.decode().split(":", 1); headers[key.lower()] = value.strip()
    size = int(headers["content-length"]); data = b""
    while len(data) < size: data += stream.read(size - len(data))
    return json.loads(data)
proc = subprocess.Popen([str(ROOT / "build/gsxc"), "--lsp"], cwd=OUT, stdin=subprocess.PIPE, stdout=subprocess.PIPE, stderr=subprocess.PIPE)
try:
    send(proc.stdin, {"jsonrpc":"2.0", "id":1, "method":"initialize", "params":{"capabilities":{}}}); assert receive(proc.stdout)["id"] == 1
    send(proc.stdin, {"jsonrpc":"2.0", "method":"textDocument/didOpen", "params":{"textDocument":{"uri":uri,"languageId":"gsx","version":1,"text":body}}})
    # Consume diagnostics notification before asking for hover.
    while True:
        response = receive(proc.stdout)
        if response.get("method") == "textDocument/publishDiagnostics": break
    line = next(i for i, value in enumerate(body.splitlines()) if value.startswith("fn LocaleResult"))
    character = body.splitlines()[line].index("LocaleResult") + 2
    send(proc.stdin, {"jsonrpc":"2.0", "id":2, "method":"textDocument/hover", "params":{"textDocument":{"uri":uri},"position":{"line":line,"character":character}}})
    hover = receive(proc.stdout)
    assert signature in hover["result"]["contents"]["value"], hover
finally:
    if proc.poll() is None:
        send(proc.stdin, {"jsonrpc":"2.0", "id":3, "method":"shutdown"}); receive(proc.stdout); send(proc.stdin, {"jsonrpc":"2.0", "method":"exit"}); proc.wait(timeout=5)
print("PASS native/Wasm/LSP imported-enum returning result")

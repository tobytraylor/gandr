#!/usr/bin/env python3
"""B312 imported Goose record-constructor hover/definition proof."""
from pathlib import Path
import json
import select
import subprocess
import tempfile

ROOT = Path(__file__).resolve().parents[1]

def frame(message):
    payload = json.dumps(message, ensure_ascii=False).encode()
    return f"Content-Length: {len(payload)}\r\n\r\n".encode() + payload

def receive(stream):
    ready = select.select([stream], [], [], 10)[0]
    assert ready, "LSP response timeout"
    headers = {}
    while True:
        line = stream.readline()
        assert line, "LSP exited unexpectedly"
        if line in (b"\r\n", b"\n"):
            break
        key, value = line.decode().split(":", 1)
        headers[key.lower()] = value.strip()
    size = int(headers["content-length"]); body = b""
    while len(body) < size: body += stream.read(size - len(body))
    return json.loads(body)

with tempfile.TemporaryDirectory(prefix="gandr-lsp-imported-record-", dir=ROOT / "build") as raw:
    root = Path(raw); package = root / "helpers"; package.mkdir(); helper = package / "helpers.goose"
    helper.write_bytes(("namespace helpers;\r\n\r\nstruct Profile { count: i64, label: u8[..16] }\r\n").encode())
    body = ('// 🪿\r\nimport helpers from "helpers";\r\nstruct Local { count: i64 }\r\nfn App() {\r\n'
            '    let value = "π 🪿"; let imported = helpers :: Profile { count: 1, label: "π 🪿" };\r\n'
            '    let commented = helpers // 🪿\r\n        :: Profile { count: 3, label: "comment" };\r\n'
            '    let local = Local { count: 2 };\r\n    // helpers::Profile in a comment\r\n'
            '    let text = "helpers::Profile";\r\n    return <p>{imported.count}{local.count}{text}</p>;\r\n}\r\n')
    source = root / "Main.gsx"; source.write_bytes(body.encode()); uri = source.as_uri()
    fixture_bytes = {p.relative_to(root): p.read_bytes() for p in root.rglob("*") if p.is_file()}
    process = subprocess.Popen([str(ROOT / "build/gsxc"), "--lsp"], cwd=root, stdin=subprocess.PIPE, stdout=subprocess.PIPE, stderr=subprocess.PIPE, bufsize=0)
    try:
        def send(message): process.stdin.write(frame(message)); process.stdin.flush()
        def notification(method, params): send({"jsonrpc": "2.0", "method": method, "params": params})
        def diagnostics():
            while True:
                result = receive(process.stdout)
                if result.get("method") == "textDocument/publishDiagnostics" and result["params"]["uri"] == uri: return result["params"]
        send({"jsonrpc": "2.0", "id": 1, "method": "initialize", "params": {"capabilities": {}, "rootUri": root.as_uri()}})
        assert receive(process.stdout)["result"]["capabilities"]["hoverProvider"]
        notification("textDocument/didOpen", {"textDocument": {"uri": uri, "languageId": "gsx", "version": 1, "text": body}})
        assert diagnostics()["diagnostics"] == []
        profile_line = body.splitlines()[4]
        position = {"line": 4, "character": len(profile_line[:profile_line.index("Profile") + 1].encode("utf-16-le")) // 2}
        send({"jsonrpc": "2.0", "id": 2, "method": "textDocument/hover", "params": {"textDocument": {"uri": uri}, "position": position}})
        hover = receive(process.stdout); value = hover["result"]["contents"]["value"]
        assert value == "**struct helpers::Profile { count: i64, label: string }**", hover
        send({"jsonrpc": "2.0", "id": 3, "method": "textDocument/definition", "params": {"textDocument": {"uri": uri}, "position": position}})
        definition = receive(process.stdout)["result"]
        assert definition and definition[0]["uri"] == helper.as_uri(), definition
        assert definition[0]["range"]["start"] == {"line": 2, "character": 7}, definition
        assert definition[0]["range"]["end"] == {"line": 2, "character": 14}, definition
        for request_id, line, token in ((4, 4, "helpers"), (5, 8, "helpers::Profile"), (6, 9, "helpers::Profile")):
            start = body.splitlines()[line].index(token)
            send({"jsonrpc": "2.0", "id": request_id, "method": "textDocument/hover", "params": {"textDocument": {"uri": uri}, "position": {"line": line, "character": start}}})
            assert receive(process.stdout)["result"] is None
        local = body.splitlines()[7].index("Local")
        send({"jsonrpc": "2.0", "id": 7, "method": "textDocument/hover", "params": {"textDocument": {"uri": uri}, "position": {"line": 7, "character": local + 1}}})
        assert receive(process.stdout)["result"] is None
        end = len(profile_line[:profile_line.index("Profile") + len("Profile")].encode("utf-16-le")) // 2
        send({"jsonrpc": "2.0", "id": 8, "method": "textDocument/hover", "params": {"textDocument": {"uri": uri}, "position": {"line": 4, "character": end}}})
        assert receive(process.stdout)["result"] is None
        send({"jsonrpc": "2.0", "id": 9, "method": "textDocument/definition", "params": {"textDocument": {"uri": uri}, "position": {"line": 4, "character": end}}})
        assert receive(process.stdout)["result"] == []
        send({"jsonrpc": "2.0", "id": 10, "method": "shutdown"}); assert receive(process.stdout)["result"] is None
        notification("exit", {}); assert process.wait(timeout=5) == 0
        assert {p.relative_to(root): p.read_bytes() for p in root.rglob("*") if p.is_file()} == fixture_bytes
    finally:
        if process.poll() is None: process.kill(); process.wait()
def run_canonical_source():
    source = ROOT / "examples/tooling/lsp/Records.gsx"
    helper = ROOT / "examples/tooling/lsp/helpers/helpers.goose"
    body = source.read_text()
    uri = source.as_uri()
    process = subprocess.Popen([str(ROOT / "build/gsxc"), "--lsp"], cwd=ROOT, stdin=subprocess.PIPE, stdout=subprocess.PIPE, stderr=subprocess.PIPE, bufsize=0)
    try:
        def send(message): process.stdin.write(frame(message)); process.stdin.flush()
        def notification(method, params): send({"jsonrpc": "2.0", "method": method, "params": params})
        def diagnostics():
            while True:
                result = receive(process.stdout)
                if result.get("method") == "textDocument/publishDiagnostics" and result["params"]["uri"] == uri: return result["params"]
        send({"jsonrpc": "2.0", "id": 20, "method": "initialize", "params": {"capabilities": {}, "rootUri": ROOT.as_uri()}})
        assert receive(process.stdout)["result"]["capabilities"]["definitionProvider"]
        notification("textDocument/didOpen", {"textDocument": {"uri": uri, "languageId": "gsx", "version": 1, "text": body}})
        assert diagnostics()["diagnostics"] == []
        line = next(i for i, value in enumerate(body.splitlines()) if "helpers::Profile" in value)
        character = body.splitlines()[line].index("Profile") + 1
        send({"jsonrpc": "2.0", "id": 21, "method": "textDocument/hover", "params": {"textDocument": {"uri": uri}, "position": {"line": line, "character": character}}})
        hover = receive(process.stdout)
        assert hover["result"]["contents"]["value"] == "**struct helpers::Profile { count: i64, label: string }**", hover
        send({"jsonrpc": "2.0", "id": 22, "method": "textDocument/definition", "params": {"textDocument": {"uri": uri}, "position": {"line": line, "character": character}}})
        definition = receive(process.stdout)["result"]
        assert definition and definition[0]["uri"] == helper.as_uri(), definition
        assert definition[0]["range"]["start"] == {"line": 6, "character": 7}, definition
        assert definition[0]["range"]["end"] == {"line": 6, "character": 14}, definition
        send({"jsonrpc": "2.0", "id": 23, "method": "shutdown"}); assert receive(process.stdout)["result"] is None
        notification("exit", {}); assert process.wait(timeout=5) == 0
    finally:
        if process.poll() is None: process.kill(); process.wait()

run_canonical_source()
print("PASS imported Goose record-constructor hover/definition")

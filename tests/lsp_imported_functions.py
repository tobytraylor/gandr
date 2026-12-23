#!/usr/bin/env python3
"""B312 imported Goose helper hover/definition proof."""
from pathlib import Path
import json
import os
import select
import subprocess
import tempfile
import time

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

with tempfile.TemporaryDirectory(prefix="gandr-lsp-imported-") as raw:
    root = Path(raw); package = root / "helpers"; package.mkdir(); helper = package / "helpers.goose"; source = root / "Main.gsx"
    helper.write_bytes("namespace helpers;\r\n\r\nfn adjust(value: i64) -> i64 {\r\n    return value + 1;\r\n}\r\n".encode())
    body = '// 🪿\r\nimport helpers from "helpers";\r\nfn App() { let value = helpers::adjust(1); return <p>{value}</p>; }\r\n'
    source.write_bytes(body.encode())
    uri = source.as_uri()
    process = subprocess.Popen([str(ROOT / "build/gsxc"), "--lsp"], cwd=root,
                               stdin=subprocess.PIPE, stdout=subprocess.PIPE,
                               stderr=subprocess.PIPE, bufsize=0)
    checks = []
    try:
        def send(message): process.stdin.write(frame(message)); process.stdin.flush()
        def notification(method, params): send({"jsonrpc": "2.0", "method": method, "params": params})
        def diagnostics():
            while True:
                result = receive(process.stdout)
                if result.get("method") == "textDocument/publishDiagnostics" and result["params"]["uri"] == uri:
                    return result["params"]
        send({"jsonrpc":"2.0","id":1,"method":"initialize","params":{"capabilities":{},"rootUri":root.as_uri()}})
        assert receive(process.stdout)["result"]["capabilities"]["hoverProvider"]
        notification("textDocument/didOpen", {"textDocument":{"uri":uri,"languageId":"gsx","version":1,"text":body}})
        initial_diagnostics = diagnostics(); assert initial_diagnostics["diagnostics"] == [], initial_diagnostics
        position = {"line":2,"character":body.splitlines()[2].index("helpers::adjust") + len("helpers::")}
        send({"jsonrpc":"2.0","id":2,"method":"textDocument/hover","params":{"textDocument":{"uri":uri},"position":position}})
        hover = receive(process.stdout); assert "helpers::adjust(i64) -> i64" in hover["result"]["contents"]["value"], hover
        send({"jsonrpc":"2.0","id":3,"method":"textDocument/definition","params":{"textDocument":{"uri":uri},"position":position}})
        definition = receive(process.stdout)["result"]
        assert definition and definition[0]["uri"] == helper.as_uri(), definition
        assert definition[0]["range"]["start"] == {"line":2,"character":3}, definition
        assert definition[0]["range"]["end"] == {"line":2,"character":9}, definition
        checks.append("imported helper hover signature and exact UTF-16 definition range")
        send({"jsonrpc":"2.0","id":4,"method":"textDocument/hover","params":{"textDocument":{"uri":uri},"position":{"line":2,"character":body.splitlines()[2].index("helpers::adjust")}}})
        assert receive(process.stdout)["result"] is None
        checks.append("qualified alias token resolves while partial alias stays empty")
        variant = '// 🪿\r\nimport helpers from "helpers";\r\nfn App() { let value = helpers // 🪿\r\n :: adjust(1); return <p>{value}</p>; }\r\n'
        notification("textDocument/didClose", {"textDocument":{"uri":uri}})
        notification("textDocument/didOpen", {"textDocument":{"uri":uri,"languageId":"gsx","version":2,"text":variant}})
        assert diagnostics()["diagnostics"] == []
        member = variant.splitlines()[3].index("adjust")
        send({"jsonrpc":"2.0","id":6,"method":"textDocument/hover","params":{"textDocument":{"uri":uri},"position":{"line":3,"character":member}}})
        while True:
            variant_hover = receive(process.stdout)
            if variant_hover.get("id") == 6: break
        assert "helpers::adjust(i64) -> i64" in variant_hover.get("result", {}).get("contents", {}).get("value", ""), variant_hover
        alias = variant.splitlines()[2].index("helpers")
        send({"jsonrpc":"2.0","id":7,"method":"textDocument/hover","params":{"textDocument":{"uri":uri},"position":{"line":2,"character":alias}}})
        assert receive(process.stdout)["result"] is None
        checks.append("qualified whitespace/comment spans use the exact member token")
        send({"jsonrpc":"2.0","id":5,"method":"shutdown"}); assert receive(process.stdout)["result"] is None
        notification("exit", {}); assert process.wait(timeout=5) == 0
    finally:
        if process.poll() is None: process.kill(); process.wait()
    report = root / "report.json"; report.write_text(json.dumps({"checks":checks}, indent=2) + "\n")
print("PASS imported Goose helper LSP hover/definition")

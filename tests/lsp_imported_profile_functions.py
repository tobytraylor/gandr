#!/usr/bin/env python3
"""Imported-helper navigation remains available for async profile inputs."""
from pathlib import Path
import json
import os
import select
import subprocess
import tempfile

ROOT = Path(__file__).resolve().parents[1]
SUPPORT = ROOT / "examples/async/capabilities.goose"

def frame(message):
    payload = json.dumps(message, ensure_ascii=False).encode()
    return f"Content-Length: {len(payload)}\r\n\r\n".encode() + payload

def receive(stream):
    assert select.select([stream], [], [], 10)[0], "LSP response timeout"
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

def utf16_column(line, needle):
    prefix = line[:line.index(needle)]
    return len(prefix.encode("utf-16-le")) // 2 + len("helpers::"), prefix

def run_profile(arguments, filename, source):
    with tempfile.TemporaryDirectory(prefix="gandr-lsp-imported-profile-") as raw:
        root = Path(raw); package = root / "helpers"; package.mkdir()
        helper = package / "helpers.goose"
        helper.write_text("namespace helpers;\n\nfn adjust(value: i64) -> i64 {\n    return value + 1;\n}\n")
        document = root / filename; document.write_text(source)
        before = {p.relative_to(root): p.read_bytes() for p in root.rglob("*") if p.is_file()}
        process = subprocess.Popen([str(ROOT / "build/gsxc"), "--lsp", *arguments], cwd=root,
                                   stdin=subprocess.PIPE, stdout=subprocess.PIPE,
                                   stderr=subprocess.PIPE, bufsize=0,
                                   env=dict(os.environ, GANDR_PROJECT_ROOT=str(ROOT)))
        uri = document.as_uri(); checks = []
        try:
            def send(message): process.stdin.write(frame(message)); process.stdin.flush()
            def notification(method, params): send({"jsonrpc":"2.0", "method":method, "params":params})
            def diagnostics():
                while True:
                    result = receive(process.stdout)
                    if result.get("method") == "textDocument/publishDiagnostics" and result["params"]["uri"] == uri:
                        return result["params"]
            send({"jsonrpc":"2.0", "id":1, "method":"initialize", "params":{"capabilities":{}, "rootUri":root.as_uri()}})
            assert receive(process.stdout)["result"]["capabilities"]["definitionProvider"]
            notification("textDocument/didOpen", {"textDocument":{"uri":uri,"languageId":"gsx","version":1,"text":source}})
            assert diagnostics()["diagnostics"] == []
            line = source.splitlines()[1]
            character, prefix = utf16_column(line, "helpers::adjust")
            assert "π" in prefix, prefix
            position = {"line":1, "character":character}
            send({"jsonrpc":"2.0", "id":2, "method":"textDocument/hover", "params":{"textDocument":{"uri":uri},"position":position}})
            hover = receive(process.stdout)
            assert "helpers::adjust(i64) -> i64" in hover["result"]["contents"]["value"], hover
            send({"jsonrpc":"2.0", "id":3, "method":"textDocument/definition", "params":{"textDocument":{"uri":uri},"position":position}})
            definition = receive(process.stdout)["result"]
            assert definition and definition[0]["uri"] == helper.as_uri(), definition
            assert definition[0]["range"] == {"start":{"line":2,"character":3}, "end":{"line":2,"character":9}}, definition
            checks.append("async profile imported helper hover/definition with same-line UTF-16 prefix")
            send({"jsonrpc":"2.0", "id":4, "method":"shutdown"}); assert receive(process.stdout)["result"] is None
            notification("exit", {}); assert process.wait(timeout=5) == 0
        finally:
            if process.poll() is None: process.kill(); process.wait()
        assert {p.relative_to(root): p.read_bytes() for p in root.rglob("*") if p.is_file()} == before
        return checks

source = 'async fn Main(id: i64) -> i64 { let label = "π"; let value = helpers::adjust(id); return value; }\n'
checks = []
checks += run_profile(["--async", "--support", str(SUPPORT)], "Main.gsx", 'import helpers from "./helpers";\n' + source)
checks += run_profile(["--async-view", "--functions", "Functions.gsx", "--support", str(SUPPORT), "--support-namespace", "async_support"], "Functions.gsx", 'import helpers from "./helpers";\n' + source)
print("PASS imported helper async-profile LSP hover/definition", len(checks))

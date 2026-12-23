#!/usr/bin/env python3
"""A direct-import error restores the unsaved importing source, not disk."""
from pathlib import Path
import json
import select
import shutil
import subprocess
import tempfile

ROOT = Path(__file__).resolve().parents[1]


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
    size = int(headers["content-length"])
    payload = b""
    while len(payload) < size:
        payload += stream.read(size - len(payload))
    return json.loads(payload)


with tempfile.TemporaryDirectory(prefix="lsp-direct-import-", dir=ROOT / "build") as raw:
    tree = Path(raw) / "source"
    shutil.copytree(ROOT / "examples/tooling/direct-helper-imports", tree)
    before = {p.relative_to(tree): p.read_bytes() for p in tree.rglob("*") if p.is_file()}
    source = tree / "Unsaved.gsx"
    uri = source.as_uri()
    body = "// π 🪿\r\n" + (tree / "Missing.gsx").read_text().replace("\n", "\r\n")
    process = subprocess.Popen([str(ROOT / "build/gsxc"), "--lsp"], cwd=tree,
                               stdin=subprocess.PIPE, stdout=subprocess.PIPE,
                               stderr=subprocess.PIPE, bufsize=0)
    try:
        def send(message):
            payload = json.dumps(message, ensure_ascii=False).encode()
            process.stdin.write(f"Content-Length: {len(payload)}\r\n\r\n".encode() + payload)
            process.stdin.flush()

        def notification(method, params):
            send({"jsonrpc": "2.0", "method": method, "params": params})

        def diagnostics():
            while True:
                message = receive(process.stdout)
                if message.get("method") == "textDocument/publishDiagnostics" and message["params"]["uri"] == uri:
                    return message["params"]

        send({"jsonrpc": "2.0", "id": 1, "method": "initialize",
              "params": {"capabilities": {}, "rootUri": tree.as_uri()}})
        assert receive(process.stdout)["result"]["capabilities"]["positionEncoding"] == "utf-16"
        notification("textDocument/didOpen", {"textDocument": {
            "uri": uri, "languageId": "gsx", "version": 1, "text": body}})
        result = diagnostics()
        assert result["version"] == 1 and len(result["diagnostics"]) == 1, result
        diagnostic = result["diagnostics"][0]
        assert diagnostic["code"] == "GANDR-M018", diagnostic
        assert "cannot resolve Goose module import" in diagnostic["message"], diagnostic
        lines = body.splitlines()
        index = next(i for i, line in enumerate(lines) if '"./absent"' in line)
        line = lines[index]
        column = len(line[:line.index('"./absent"')].encode("utf-16-le")) // 2
        assert diagnostic["range"]["start"] == {"line": index, "character": column}, diagnostic
        assert not source.exists()
        repaired = body.replace('import absent from "./absent";\r\n', "")
        notification("textDocument/didChange", {"textDocument": {"uri": uri, "version": 2},
                                                "contentChanges": [{"text": repaired}]})
        result = diagnostics()
        assert result["version"] == 2 and result["diagnostics"] == [], result
        send({"jsonrpc": "2.0", "id": 2, "method": "shutdown"})
        assert receive(process.stdout)["result"] is None
        notification("exit", {})
        assert process.wait(timeout=5) == 0
        assert {p.relative_to(tree): p.read_bytes() for p in tree.rglob("*") if p.is_file()} == before
    finally:
        if process.poll() is None:
            process.kill()
            process.wait()
print("PASS unsaved direct-import M018 owner/range, repair and no source writes")

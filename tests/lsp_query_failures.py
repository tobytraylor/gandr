#!/usr/bin/env python3
"""Query requests return empty results when compiler analysis reports failure."""
from pathlib import Path
import json
import os
import select
import subprocess

ROOT = Path(__file__).resolve().parents[1]
OUT = ROOT / "build/lsp-query-guards"
OUT.mkdir(parents=True, exist_ok=True)
URI = (OUT / "query.gsx").as_uri()
checks = []


def send(stream, message):
    body = json.dumps(message, ensure_ascii=False).encode()
    stream.write(f"Content-Length: {len(body)}\r\n\r\n".encode() + body)
    stream.flush()


def receive(process):
    assert select.select([process.stdout], [], [], 8)[0], "LSP response timeout"
    headers = {}
    while True:
        line = process.stdout.readline()
        assert line, "LSP exited unexpectedly"
        if line in (b"\r\n", b"\n"):
            break
        key, value = line.decode().split(":", 1)
        headers[key.lower()] = value.strip()
    size = int(headers["content-length"])
    return json.loads(process.stdout.read(size))


def wait_diagnostics(process):
    while True:
        message = receive(process)
        if message.get("method") == "textDocument/publishDiagnostics" and message["params"]["uri"] == URI:
            return message["params"]


def query(process, ident, method, character=0, line=0):
    send(process.stdin, {
        "jsonrpc": "2.0", "id": ident, "method": method,
        "params": {"textDocument": {"uri": URI}, "position": {"line": line, "character": character}},
    })
    while True:
        response = receive(process)
        if response.get("id") == ident:
            return response


env = dict(os.environ)
env["GANDR_TEST_RESULTS_DIR"] = str(ROOT / "build")
subprocess.run(
    [str(ROOT / "scripts/gsxc"), "--help"], cwd=ROOT, env=env,
    check=True, stdout=subprocess.DEVNULL,
)
with (OUT / "stderr.log").open("wb") as log:
    process = subprocess.Popen(
        [str(ROOT / "build/gsxc"), "--lsp"], cwd=OUT, env=env,
        stdin=subprocess.PIPE, stdout=subprocess.PIPE, stderr=log, bufsize=0,
    )
    try:
        send(process.stdin, {"jsonrpc": "2.0", "id": "init", "method": "initialize", "params": {}})
        assert receive(process)["id"] == "init"
        send(process.stdin, {"jsonrpc": "2.0", "method": "did-not-exist", "params": {}})

        syntax = "fn App( { return <p>broken</p>; }\n"
        send(process.stdin, {"jsonrpc": "2.0", "method": "textDocument/didOpen", "params": {"textDocument": {"uri": URI, "languageId": "gsx", "version": 1, "text": syntax}}})
        assert wait_diagnostics(process)["diagnostics"]
        for ident, method in ((1, "textDocument/completion"), (2, "textDocument/hover"), (3, "textDocument/definition")):
            result = query(process, ident, method)["result"]
            assert result == ([] if method.endswith("definition") else {"isIncomplete": False, "items": []} if method.endswith("completion") else None), (method, result)
        checks.append("syntax-error analysis returns protocol-correct empty completion, hover and definition results")

        semantic = "fn App() { return <Missing />; }\n"
        send(process.stdin, {"jsonrpc": "2.0", "method": "textDocument/didChange", "params": {"textDocument": {"uri": URI, "version": 2}, "contentChanges": [{"text": semantic}]}})
        assert wait_diagnostics(process)["diagnostics"]
        for ident, method in ((4, "textDocument/completion"), (5, "textDocument/hover"), (6, "textDocument/definition")):
            result = query(process, ident, method)["result"]
            assert result == ([] if method.endswith("definition") else {"isIncomplete": False, "items": []} if method.endswith("completion") else None), (method, result)
        checks.append("semantic-error analysis does not forward diagnostic JSON as query results")

        valid = (ROOT / "examples/tooling/lsp/Correct.gsx").read_text()
        send(process.stdin, {"jsonrpc": "2.0", "method": "textDocument/didChange", "params": {"textDocument": {"uri": URI, "version": 3}, "contentChanges": [{"text": valid}]}})
        assert wait_diagnostics(process)["diagnostics"] == []
        prefix = valid[:valid.index("<") + 1]
        completion = query(process, 7, "textDocument/completion", len(prefix.rsplit("\n", 1)[-1].encode("utf-16-le")) // 2, prefix.count("\n"))["result"]
        assert any(item["label"] == "App" for item in completion["items"]), completion
        hover = query(process, 8, "textDocument/hover", 4)["result"]
        assert "App" in hover["contents"]["value"], hover
        definition = query(process, 9, "textDocument/definition", 4)["result"]
        assert definition and definition[0]["uri"] == URI, definition
        checks.append("valid repair restores completion, hover and definition after failed analysis")

        send(process.stdin, {"jsonrpc": "2.0", "id": "shutdown", "method": "shutdown"})
        assert receive(process)["result"] is None
        send(process.stdin, {"jsonrpc": "2.0", "method": "exit", "params": {}})
        assert process.wait(timeout=5) == 0
    finally:
        if process.poll() is None:
            process.kill()
            process.wait()

(OUT / "report.json").write_text(json.dumps({"checks": checks, "fullSuiteRun": False, "listenersStarted": False}, indent=2) + "\n")
print(len(checks), "LSP query-failure checks passed")

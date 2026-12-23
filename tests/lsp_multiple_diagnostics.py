#!/usr/bin/env python3
"""Bounded LSP recovery for multiple definite unknown components."""
from pathlib import Path
import json
import os
import select
import subprocess
import tempfile

ROOT = Path(__file__).resolve().parents[1]
subprocess.run([str(ROOT / "scripts/gsxc"), "--help"], cwd=ROOT,
               check=True, stdout=subprocess.DEVNULL)


def send(stream, message):
    body = json.dumps(message, ensure_ascii=False).encode("utf-8")
    stream.write(f"Content-Length: {len(body)}\r\n\r\n".encode() + body)
    stream.flush()


def receive(process):
    assert select.select([process.stdout], [], [], 10)[0], "LSP response timeout"
    headers = {}
    while True:
        line = process.stdout.readline()
        assert line, "LSP exited unexpectedly"
        if line in (b"\r\n", b"\n"):
            break
        key, value = line.decode().split(":", 1)
        headers[key.lower()] = value.strip()
    return json.loads(process.stdout.read(int(headers["content-length"])))


def wait_diagnostics(process, uri):
    while True:
        message = receive(process)
        if message.get("method") == "textDocument/publishDiagnostics" and message["params"]["uri"] == uri:
            return message["params"]["diagnostics"]


with tempfile.TemporaryDirectory(prefix="gandr-lsp-multiple-") as raw:
    out = Path(raw)
    main = out / "main.gsx"
    shared = out / "shared.gsx"
    main.write_text("fn App() { return <Child />; }\n", encoding="utf-8")
    shared.write_text("fn Child() { return (<><MissingA /><MissingB /></>); }\n", encoding="utf-8")
    uri = main.as_uri()
    shared_uri = shared.as_uri()
    env = dict(os.environ, GANDR_PROJECT_ROOT=str(ROOT))
    process = subprocess.Popen(
        [str(ROOT / "build/gsxc"), "--lsp", "--include", str(shared)], cwd=out,
        env=env, stdin=subprocess.PIPE, stdout=subprocess.PIPE, stderr=subprocess.PIPE,
        bufsize=0,
    )
    try:
        send(process.stdin, {"jsonrpc": "2.0", "id": 1, "method": "initialize", "params": {}})
        assert receive(process)["id"] == 1
        send(process.stdin, {"jsonrpc": "2.0", "method": "textDocument/didOpen", "params": {
            "textDocument": {"uri": uri, "languageId": "gsx", "version": 1, "text": main.read_text()}
        }})
        diagnostics = wait_diagnostics(process, uri)
        assert len(diagnostics) == 2, diagnostics
        assert [item["message"].split("\n", 1)[0] for item in diagnostics] == [
            "unknown component MissingA (in " + str(shared) + ":1)",
            "unknown component MissingB (in " + str(shared) + ":1)",
        ]
        for item in diagnostics:
            assert item["code"] == "GSX001"
            assert item["relatedInformation"][0]["location"]["uri"] == shared_uri
            assert item["data"]["help"] == {"path": "docs/diagnostics/GSX001.md"}

        shared.write_text("fn Child(heading: Children) { return <div>{heading}</div>; }\n", encoding="utf-8")
        named = "fn App() { return <Child heading={<><MissingC /><MissingD /></>} />; }\n"
        send(process.stdin, {"jsonrpc": "2.0", "method": "textDocument/didChange", "params": {
            "textDocument": {"uri": uri, "version": 2}, "contentChanges": [{"text": named}]
        }})
        named_diagnostics = wait_diagnostics(process, uri)
        assert len(named_diagnostics) == 2, named_diagnostics
        assert [item["message"].split("\n", 1)[0] for item in named_diagnostics] == [
            "unknown component MissingC", "unknown component MissingD",
        ]
        for item in named_diagnostics:
            assert "relatedInformation" not in item
            assert item["range"]["start"]["line"] == 0
            assert item["data"]["help"] == {"path": "docs/diagnostics/GSX001.md"}

        valid = "fn App() { return <><Title>Demo</Title><p>ok</p></>; }\n"
        send(process.stdin, {"jsonrpc": "2.0", "method": "textDocument/didChange", "params": {
            "textDocument": {"uri": uri, "version": 3}, "contentChanges": [{"text": valid}]
        }})
        valid_diagnostics = wait_diagnostics(process, uri)
        assert valid_diagnostics == [], valid_diagnostics

        invalid = "fn App( { return <div>broken</div>; }\n"
        send(process.stdin, {"jsonrpc": "2.0", "method": "textDocument/didChange", "params": {
            "textDocument": {"uri": uri, "version": 4}, "contentChanges": [{"text": invalid}]
        }})
        invalid_diagnostics = wait_diagnostics(process, uri)
        assert len(invalid_diagnostics) == 1, invalid_diagnostics
        assert "relatedInformation" not in invalid_diagnostics[0]

        many = out / "many.gsx"
        many_uri = many.as_uri()
        tags = "\n".join(f"<Missing{i} />" for i in range(70))
        many_body = "fn App() { return <>" + tags + "</>; }\n"
        send(process.stdin, {"jsonrpc": "2.0", "method": "textDocument/didOpen", "params": {
            "textDocument": {"uri": many_uri, "languageId": "gsx", "version": 1, "text": many_body}
        }})
        many_diagnostics = wait_diagnostics(process, many_uri)
        assert len(many_diagnostics) == 64
        assert many_diagnostics[0]["message"].startswith("unknown component Missing0")
        assert many_diagnostics[-1]["message"].startswith("unknown component Missing63")

        budget = out / "budget.gsx"
        budget_uri = budget.as_uri()
        padding = "x" * 12000
        budget_tags = "".join(f"<BudgetMissing{i} />" for i in range(40))
        budget_body = f'fn App() {{ let pad = "{padding}"; return <>{budget_tags}</>; }}\n'
        send(process.stdin, {"jsonrpc": "2.0", "method": "textDocument/didOpen", "params": {
            "textDocument": {"uri": budget_uri, "languageId": "gsx", "version": 1, "text": budget_body}
        }})
        budget_diagnostics = wait_diagnostics(process, budget_uri)
        assert 0 < len(budget_diagnostics) <= 40
        full_budget = [item for item in budget_diagnostics if item["data"].get("excerpt") not in (None, {})]
        compact_budget = [item for item in budget_diagnostics if item["data"].get("excerpt") is None]
        assert full_budget and compact_budget
        assert all(item["data"]["excerpt"]["text"] == budget_body.rstrip("\n") for item in full_budget)

        send(process.stdin, {"jsonrpc": "2.0", "id": 2, "method": "shutdown"})
        assert receive(process)["id"] == 2
        send(process.stdin, {"jsonrpc": "2.0", "method": "exit", "params": {}})
        assert process.wait(timeout=5) == 0
    finally:
        if process.poll() is None:
            process.kill()
            process.wait()

print("LSP multiple-diagnostic recovery passed")

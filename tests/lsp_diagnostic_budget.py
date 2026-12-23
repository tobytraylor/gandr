#!/usr/bin/env python3
"""Verify oversized included diagnostics compact without changing CLI JSON."""
from pathlib import Path
import json
import os
import select
import subprocess
import tempfile

ROOT = Path(__file__).resolve().parents[1]


def send(stream, message):
    body = json.dumps(message).encode()
    stream.write(f"Content-Length: {len(body)}\r\n\r\n".encode() + body)
    stream.flush()


def receive(process):
    assert select.select([process.stdout], [], [], 15)[0], process.stderr.read().decode()
    headers = {}
    while True:
        line = process.stdout.readline()
        assert line, process.stderr.read().decode()
        if line in (b"\r\n", b"\n"):
            break
        key, value = line.decode().split(":", 1)
        headers[key.lower()] = value.strip()
    return json.loads(process.stdout.read(int(headers["content-length"])))


with tempfile.TemporaryDirectory(prefix="gandr-lsp-budget-") as raw:
    root = Path(raw)
    main = root / "main.gsx"
    shared = root / "shared.gsx"
    prefix = "fn Grand(value: i64) { return <p>{value}</p>; } fn Child(seed: i64) { return <section>🪿"
    line = prefix + ("x" * 600_000) + "<Grand wrong={1} value={seed} /></section>; }"
    shared.write_text(line + "\n", encoding="utf-8")
    main.write_text("fn App() { return <Child seed={1} />; }\n", encoding="utf-8")
    uri = main.as_uri()
    shared_uri = shared.as_uri()
    env = dict(os.environ, GANDR_PROJECT_ROOT=str(ROOT))
    process = subprocess.Popen(
        [str(ROOT / "scripts/gsxc"), "--lsp", "--include", str(shared)],
        cwd=root, env=env, stdin=subprocess.PIPE, stdout=subprocess.PIPE,
        stderr=subprocess.PIPE, bufsize=0,
    )
    try:
        send(process.stdin, {"jsonrpc": "2.0", "id": 1, "method": "initialize", "params": {}})
        assert receive(process)["id"] == 1
        send(process.stdin, {"jsonrpc": "2.0", "method": "textDocument/didOpen", "params": {
            "textDocument": {"uri": uri, "languageId": "gsx", "version": 1, "text": main.read_text()}
        }})
        while True:
            message = receive(process)
            if message.get("method") == "textDocument/publishDiagnostics" and message["params"]["uri"] == uri:
                diagnostics = message["params"]["diagnostics"]
                break
        assert len(diagnostics) == 1, diagnostics
        diagnostic = diagnostics[0]
        assert diagnostic["code"] == "GSX002"
        assert "unknown prop wrong on Grand" in diagnostic["message"]
        assert diagnostic["data"] == {"help": {"path": "docs/diagnostics/GSX002.md"}}
        related = diagnostic["relatedInformation"]
        assert related[0]["location"]["uri"] == shared_uri
        # The existing compiler location points at the attribute's preceding
        # delimiter (the same convention as the normal GSX002 diagnostic).
        expected_utf16 = len(line[:line.index("wrong") - 1].encode("utf-16-le")) // 2
        assert related[0]["location"]["range"]["start"] == {"line": 0, "character": expected_utf16}, (expected_utf16, related)
        assert len(json.dumps(diagnostics).encode()) < 48 * 1024
        send(process.stdin, {"jsonrpc": "2.0", "id": 2, "method": "shutdown"})
        assert receive(process)["id"] == 2
        send(process.stdin, {"jsonrpc": "2.0", "method": "exit", "params": {}})
        assert process.wait(timeout=5) == 0
    finally:
        if process.poll() is None:
            process.kill()
            process.wait()

    # Invalid UTF-8 before the related location must not produce a fabricated
    # UTF-16 coordinate, even when the included line is large enough to force
    # compact serialization.
    shared.write_bytes((prefix.encode("utf-8") + b"\xff" + (b"x" * 600_000) +
                        b"<Grand wrong={1} value={seed} /></section>;\n"))
    process = subprocess.Popen(
        [str(ROOT / "scripts/gsxc"), "--lsp", "--include", str(shared)],
        cwd=root, env=env, stdin=subprocess.PIPE, stdout=subprocess.PIPE,
        stderr=subprocess.PIPE, bufsize=0,
    )
    try:
        send(process.stdin, {"jsonrpc": "2.0", "id": 1, "method": "initialize", "params": {}})
        assert receive(process)["id"] == 1
        send(process.stdin, {"jsonrpc": "2.0", "method": "textDocument/didOpen", "params": {
            "textDocument": {"uri": uri, "languageId": "gsx", "version": 1, "text": main.read_text()}
        }})
        while True:
            message = receive(process)
            if message.get("method") == "textDocument/publishDiagnostics" and message["params"]["uri"] == uri:
                malformed_diagnostics = message["params"]["diagnostics"]
                break
        assert len(malformed_diagnostics) == 1
        malformed = malformed_diagnostics[0]
        assert "valid UTF-8" in malformed["message"]
        assert "relatedInformation" not in malformed
        assert len(json.dumps(malformed_diagnostics).encode()) < 48 * 1024
        send(process.stdin, {"jsonrpc": "2.0", "id": 2, "method": "shutdown"})
        assert receive(process)["id"] == 2
        send(process.stdin, {"jsonrpc": "2.0", "method": "exit", "params": {}})
        assert process.wait(timeout=5) == 0
    finally:
        if process.poll() is None:
            process.kill()
            process.wait()

    shared.write_text(line + "\n", encoding="utf-8")

    # The ordinary CLI keeps the existing format-1 excerpt contract.
    cli = subprocess.run(
        [str(ROOT / "scripts/gsxc"), str(main), "--include", str(shared),
         "--diagnostics", "json", "--out", str(root / "cli-out")],
        cwd=root, env=env, text=True, capture_output=True,
    )
    assert cli.returncode == 1, (cli.stdout, cli.stderr)
    record = json.loads(cli.stdout)
    assert record["code"] == "GSX002"
    assert record["excerpt"]["text"] == line

print("LSP oversized diagnostic budget and CLI compatibility passed")

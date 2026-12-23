#!/usr/bin/env python3
"""Verify LSP provenance retains CLI diagnostic context and included-file locations."""
from pathlib import Path
import json
import os
import select
import subprocess
import tempfile

ROOT = Path(__file__).resolve().parents[1]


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
    size = int(headers["content-length"])
    return json.loads(process.stdout.read(size))


def wait_diagnostics(process, uri):
    while True:
        message = receive(process)
        if message.get("method") == "textDocument/publishDiagnostics" and message["params"]["uri"] == uri:
            return message["params"]


with tempfile.TemporaryDirectory(prefix="gandr-lsp-provenance-") as raw:
    out = Path(raw)
    main = out / "main.gsx"
    shared = out / "shared space.gsx"
    main.write_text("fn App() { return (<Child />); }\n", encoding="utf-8")
    shared.write_bytes('\r\n'.join([
        "// included source",
        'fn Child() { let x = "🦢"; return (<Missing />); }',
        "",
    ]).encode("utf-8"))
    main_uri = main.as_uri()
    shared_uri = shared.as_uri()
    env = dict(os.environ, GANDR_PROJECT_ROOT=str(ROOT))

    cli = subprocess.run(
        [str(ROOT / "scripts/gsxc"), str(main), "--include", str(shared), "--diagnostics", "json", "--out", str(out / "cli")],
        cwd=ROOT, env=env, text=True, capture_output=True, check=False,
    )
    assert cli.returncode == 1 and cli.stderr == "", cli
    cli_record = json.loads(cli.stdout)
    assert cli_record["code"] == "GSX001"
    assert cli_record["location"]["file"] == str(shared)
    assert cli_record["help"] == {"path": "docs/diagnostics/GSX001.md"}
    assert cli_record["location"]["line"] == 2
    assert cli_record["excerpt"]["caretColumn"] == 36

    process = subprocess.Popen(
        [str(ROOT / "build/gsxc"), "--lsp", "--include", str(shared)],
        cwd=out, env=env, stdin=subprocess.PIPE, stdout=subprocess.PIPE,
        stderr=subprocess.PIPE, bufsize=0,
    )
    try:
        send(process.stdin, {"jsonrpc": "2.0", "id": 1, "method": "initialize", "params": {}})
        assert receive(process)["id"] == 1
        send(process.stdin, {"jsonrpc": "2.0", "method": "textDocument/didOpen", "params": {
            "textDocument": {"uri": main_uri, "languageId": "gsx", "version": 1, "text": main.read_text()}
        }})
        diagnostics = wait_diagnostics(process, main_uri)["diagnostics"]
        assert len(diagnostics) == 1
        diagnostic = diagnostics[0]
        assert diagnostic["code"] == cli_record["code"]
        assert "(in " + str(shared) + ":2)" in diagnostic["message"]
        # The primary document has no trustworthy range for an error in the
        # included file; provenance is carried by standard relatedInformation.
        assert diagnostic["range"] == {"start": {"line": 0, "character": 0}, "end": {"line": 0, "character": 0}}
        related = diagnostic["relatedInformation"]
        assert len(related) == 1
        assert related[0]["location"]["uri"] == shared_uri
        expected_utf16 = len('fn Child() { let x = "🦢"; return (<'.encode("utf-16-le")) // 2
        assert expected_utf16 == 36
        assert related[0]["location"]["range"] == {"start": {"line": 1, "character": expected_utf16}, "end": {"line": 1, "character": expected_utf16}}
        assert related[0]["message"].startswith("unknown component Missing")
        assert diagnostic["data"] == {
            "help": {"path": "docs/diagnostics/GSX001.md"},
            "excerpt": {"text": cli_record["excerpt"]["text"], "caretColumn": 36, "columnUnit": "unicode-codepoint"},
        }

        unknown = out / "unknown.gsx"
        unknown_uri = unknown.as_uri()
        unknown_body = "fn App() { return (<p>{missing}</p>); }\n"
        send(process.stdin, {"jsonrpc": "2.0", "method": "textDocument/didOpen", "params": {
            "textDocument": {"uri": unknown_uri, "languageId": "gsx", "version": 1, "text": unknown_body}
        }})
        unknown_diagnostic = wait_diagnostics(process, unknown_uri)["diagnostics"][0]
        assert "code" not in unknown_diagnostic
        assert unknown_diagnostic["range"]["start"]["character"] == 23
        assert "relatedInformation" not in unknown_diagnostic
        assert unknown_diagnostic["data"] == {
            "excerpt": {"text": unknown_body.rstrip("\n"), "caretColumn": 24, "columnUnit": "unicode-codepoint"},
        }

        null_location = out / "null-location.gsx"
        null_uri = null_location.as_uri()
        null_body = "fn App() { signal count = 0; return (<p>{count()}</p>); }\n"
        send(process.stdin, {"jsonrpc": "2.0", "method": "textDocument/didOpen", "params": {
            "textDocument": {"uri": null_uri, "languageId": "gsx", "version": 1, "text": null_body}
        }})
        null_diagnostic = wait_diagnostics(process, null_uri)["diagnostics"][0]
        assert null_diagnostic["code"] == "GANDR-R001"
        assert "relatedInformation" not in null_diagnostic
        assert null_diagnostic["data"] == {"help": {"path": "docs/diagnostics/GANDR-R001.md"}}

        send(process.stdin, {"jsonrpc": "2.0", "id": 2, "method": "shutdown"})
        assert receive(process)["id"] == 2
        send(process.stdin, {"jsonrpc": "2.0", "method": "exit", "params": {}})
        assert process.wait(timeout=5) == 0
    finally:
        if process.poll() is None:
            process.kill()
            process.wait()

print("LSP diagnostic provenance parity passed")

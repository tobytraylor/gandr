#!/usr/bin/env python3
"""B312: async server-profile completion keeps private record names out of shared code."""
from pathlib import Path
import json
import os
import select
import shutil
import subprocess
import tempfile

ROOT = Path(__file__).resolve().parents[1]


def send(stream, message):
    payload = json.dumps(message, ensure_ascii=False).encode()
    stream.write(f"Content-Length: {len(payload)}\r\n\r\n".encode() + payload)
    stream.flush()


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
    body = stream.read(int(headers["content-length"]))
    return json.loads(body)


def completion(process, uri, line, source_line, token, field=False):
    if field:
        start = source_line.index("label")
        cursor = start + 2
    else:
        start = source_line.index(token)
        prefix = token.rsplit("::", 1)[0] + "::Pro"
        cursor = start + len(prefix)
    send(process.stdin, {
        "jsonrpc": "2.0", "id": 2, "method": "textDocument/completion",
        "params": {"textDocument": {"uri": uri},
                    "position": {"line": line,
                                 "character": len(source_line[:cursor].encode("utf-16-le")) // 2}}
    })
    while True:
        result = receive(process.stdout)
        if result.get("id") == 2:
            return result["result"]


with tempfile.TemporaryDirectory(prefix="gandr-lsp-record-privacy-", dir=ROOT / "build") as raw:
    work = Path(raw)
    shutil.copytree(ROOT / "tests/fixtures/async-imports/privacy", work, dirs_exist_ok=True)
    (work / "secret.goose").write_text(
        "namespace secret;\n\n"
        "struct Profile { count: i64, label: u8[..16] }\n\n"
        "fn hidden(value: i64) -> i64 { return value + 9000; }\n"
    )
    (work / "helpers" ).mkdir()
    (work / "helpers" / "helpers.goose").write_text(
        "namespace helpers;\n\n"
        "struct Profile { count: i64, label: u8[..16] }\n\n"
        "fn adjust(value: i64) -> i64 { return value + 1; }\n"
    )
    # Functions imports only the portable helpers package.  The server preload
    # makes secret metadata available to the analyzer, but it must not make that
    # private record a shared completion candidate.
    functions = work / "Functions.gsx"
    functions.write_text(
        'import helpers from "./helpers";\n'
        'async fn load(value: i64) -> i64 { return public(value); }\n'
    )
    main = work / "App.gsx"
    main.write_text(
        'fn App() {\n'
        '    signal result = load(1);\n'
        '    let shown = helpers::Profile { count: 1, label: "public" };\n'
        '    let hidden = secret::Profile { count: 1, label: "private" };\n'
        '    return <p>{result}{shown.count}{hidden.count}</p>;\n'
        '}\n'
    )
    uri = main.as_uri()
    command = [str(ROOT / "build/gsxc"), "--lsp", "--async-view",
               "--functions", str(functions),
               "--server-functions", str(work / "Server.gsx"),
               "--support", str(ROOT / "examples/server_functions/capabilities.goose")]
    process = subprocess.Popen(command, cwd=work, stdin=subprocess.PIPE,
                               stdout=subprocess.PIPE, stderr=subprocess.PIPE,
                               bufsize=0,
                               env=dict(os.environ, GANDR_PROJECT_ROOT=str(ROOT)))
    try:
        send(process.stdin, {"jsonrpc": "2.0", "id": 1, "method": "initialize", "params": {}})
        while receive(process.stdout).get("id") != 1:
            pass
        send(process.stdin, {"jsonrpc": "2.0", "method": "textDocument/didOpen",
                             "params": {"textDocument": {"uri": uri, "languageId": "gsx",
                                                            "version": 1,
                                                            "text": main.read_text()}}})
        # Consume the profile's diagnostic notification before querying.  The
        # completion assertion is intentionally independent of code generation;
        # it checks the analyzer's imported-record visibility boundary.
        while True:
            diagnostic = receive(process.stdout)
            if diagnostic.get("method") == "textDocument/publishDiagnostics":
                break
        lines = main.read_text().splitlines()
        public_line = next(i for i, line in enumerate(lines) if "helpers::Profile" in line)
        private_line = next(i for i, line in enumerate(lines) if "secret::Pro" in line)
        public = completion(process, uri, public_line, lines[public_line], "helpers::Profile")
        public_items = [item for item in public["items"] if item["label"] == "Profile"]
        assert public_items and public_items[0]["kind"] == 22, public
        assert "helpers::Profile" in public_items[0]["detail"], public
        public_field = completion(process, uri, public_line, lines[public_line], "helpers::Profile", field=True)
        public_fields = [item for item in public_field["items"] if item["label"] == "label"]
        assert public_fields and public_fields[0]["kind"] == 5, public_field
        assert public_fields[0]["detail"] == "helpers::Profile.label: string", public_field
        private = completion(process, uri, private_line, lines[private_line], "secret::Pro")
        assert not any(item["label"] == "Profile" for item in private["items"]), private
        private_field = completion(process, uri, private_line, lines[private_line], "secret::Profile", field=True)
        assert not any(item["label"] == "label" for item in private_field["items"]), private_field
        send(process.stdin, {"jsonrpc": "2.0", "id": 3, "method": "shutdown"})
        while receive(process.stdout).get("id") != 3:
            pass
        send(process.stdin, {"jsonrpc": "2.0", "method": "exit", "params": {}})
        assert process.wait(timeout=5) == 0
    finally:
        if process.poll() is None:
            process.kill()
            process.wait()

print("PASS shared async completion exposes public imported Profile and excludes private server Profile")

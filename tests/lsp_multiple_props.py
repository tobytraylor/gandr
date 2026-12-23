#!/usr/bin/env python3
"""Verify LSP preflight reports multiple definite component-prop errors."""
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
    assert select.select([process.stdout], [], [], 10)[0]
    headers = {}
    while True:
        line = process.stdout.readline()
        assert line, process.stderr.read().decode()
        if line in (b"\r\n", b"\n"):
            break
        key, value = line.decode().split(":", 1)
        headers[key.lower()] = value.strip()
    return json.loads(process.stdout.read(int(headers["content-length"])))


with tempfile.TemporaryDirectory(prefix="gandr-lsp-props-") as raw:
    root = Path(raw)
    main = root / "main.gsx"
    shared = root / "shared.gsx"
    shared.write_text(
        "fn Grand(value: i64) { return <p>{value}</p>; }\n"
        "fn Child<onSave: fn(i64)>(seed: i64, children: Children) {\n"
        "    return <section>{children}<Grand wrongSharedA={1} wrongSharedB={2} value={seed} /></section>;\n"
        "}\n",
        encoding="utf-8",
    )
    main.write_text(
        "fn App() {\n"
        "    signal saved = 0;\n"
        "    fn save(value: i64) { saved = value; }\n"
        "    return <Child seed={1} children={<span>ok</span>}\n"
        "        onSave={save} wrongLocalA={1} wrongLocalB={2} />;\n"
        "}\n",
        encoding="utf-8",
    )
    uri = main.as_uri()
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
            if message.get("method") == "textDocument/publishDiagnostics":
                if message["params"]["uri"] == uri:
                    diagnostics = message["params"]["diagnostics"]
                    break
        first_lines = [item["message"].split("\n", 1)[0] for item in diagnostics]
        assert first_lines[:2] == [
            "unknown prop wrongLocalA on Child",
            "unknown prop wrongLocalB on Child",
        ], diagnostics
        assert first_lines[2].startswith("unknown prop wrongSharedA on Grand (in "), diagnostics
        assert first_lines[3].startswith("unknown prop wrongSharedB on Grand (in "), diagnostics
        assert all(item["code"] == "GSX002" for item in diagnostics)
        assert all(item["data"]["help"] == {"path": "docs/diagnostics/GSX002.md"} for item in diagnostics)
        assert diagnostics[0]["range"]["start"]["line"] == 4
        assert diagnostics[1]["range"]["start"]["line"] == 4
        assert all("relatedInformation" in item for item in diagnostics[2:])
        assert all(str(shared) in item["message"] for item in diagnostics[2:])

        # Repair both source files: named Children and the callback remain
        # valid, and the same normal lowering path should become clean.
        shared.write_text(
            "fn Grand(value: i64) { return <p>{value}</p>; }\n"
            "fn Child<onSave: fn(i64)>(seed: i64, children: Children) {\n"
            "    return <section>{children}<Grand value={seed} /></section>;\n"
            "}\n",
            encoding="utf-8",
        )
        repaired = "fn App() { signal saved = 0; fn save(value: i64) { saved = value; } return <Child seed={1} children={<span>ok</span>} onSave={save} />; }\n"
        send(process.stdin, {"jsonrpc": "2.0", "method": "textDocument/didChange", "params": {
            "textDocument": {"uri": uri, "version": 2}, "contentChanges": [{"text": repaired}]
        }})
        while True:
            message = receive(process)
            if message.get("method") == "textDocument/publishDiagnostics" and message["params"]["uri"] == uri:
                assert message["params"]["diagnostics"] == [], message
                break

        # Built-in boundaries and intrinsic HTML attributes do not use
        # component declaration metadata and must not produce GSX002.
        valid = "fn App() { return <><Meta name=\"description\" content=\"ok\" /><p class=\"x\">ok</p></>; }\n"
        send(process.stdin, {"jsonrpc": "2.0", "method": "textDocument/didChange", "params": {
            "textDocument": {"uri": uri, "version": 3}, "contentChanges": [{"text": valid}]
        }})
        while True:
            message = receive(process)
            if message.get("method") == "textDocument/publishDiagnostics" and message["params"]["uri"] == uri:
                assert message["params"]["diagnostics"] == [], message
                break

        send(process.stdin, {"jsonrpc": "2.0", "id": 2, "method": "shutdown"})
        assert receive(process)["id"] == 2
        send(process.stdin, {"jsonrpc": "2.0", "method": "exit", "params": {}})
        assert process.wait(timeout=5) == 0
    finally:
        if process.poll() is None:
            process.kill()
            process.wait()

    # The repaired source must also pass the ordinary CLI, not only LSP.
    # Recreate the valid main because the final editor version is the builtin
    # smoke case above.
    main.write_text(repaired, encoding="utf-8")
    cli = subprocess.run(
        [str(ROOT / "scripts/gsxc"), str(main), "--include", str(shared),
         "--out", str(root / "cli-out"), "--namespace", "lsp_props_model"],
        cwd=root, env=env, text=True, capture_output=True,
    )
    assert cli.returncode == 0, (cli.stdout, cli.stderr)

print("LSP multiple component-prop diagnostics passed")

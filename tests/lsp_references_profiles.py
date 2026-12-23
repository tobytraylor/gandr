#!/usr/bin/env python3
"""Focused LSP references checks for standalone async profiles."""
from pathlib import Path
import json
import os
import select
import subprocess
import tempfile

ROOT = Path(__file__).resolve().parents[1]
SUPPORT = ROOT / "examples/async/capabilities.goose"
TOOL = Path(os.environ.get("GANDR_LSP_TEST_TOOL", ROOT / "build/gsxc"))
OUTPUT = Path(os.environ["GANDR_LSP_TEST_OUTPUT"]).resolve() if os.environ.get("GANDR_LSP_TEST_OUTPUT") else None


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
    size = int(headers["content-length"])
    body = b""
    while len(body) < size:
        body += stream.read(size - len(body))
    return json.loads(body)


def utf16_position(line, byte_prefix):
    return len(line[:byte_prefix].encode("utf-16-le")) // 2


def run_profile(arguments, filename, source):
    with tempfile.TemporaryDirectory(prefix="gandr-lsp-references-") as raw:
        root = Path(raw)
        package = root / "helpers"
        package.mkdir()
        helper = package / "helpers.goose"
        helper.write_text(
            "namespace helpers;\n\n"
            "fn adjust(value: i64) -> i64 {\n"
            "    return value + 1;\n"
            "}\n"
        )
        document = root / filename
        document.write_text(source)
        before = {p.relative_to(root): p.read_bytes() for p in root.rglob("*") if p.is_file()}
        env = dict(os.environ, GANDR_PROJECT_ROOT=str(root))
        process = subprocess.Popen(
            [str(TOOL), "--lsp", *arguments],
            cwd=root,
            stdin=subprocess.PIPE,
            stdout=subprocess.PIPE,
            stderr=subprocess.PIPE,
            bufsize=0,
            env=env,
        )
        uri = document.as_uri()

        def send(message):
            process.stdin.write(frame(message))
            process.stdin.flush()

        def notification(method, params):
            send({"jsonrpc": "2.0", "method": method, "params": params})

        def diagnostics():
            while True:
                result = receive(process.stdout)
                if result.get("method") == "textDocument/publishDiagnostics" and result["params"]["uri"] == uri:
                    return result["params"]

        try:
            send({"jsonrpc": "2.0", "id": 1, "method": "initialize", "params": {"capabilities": {}, "rootUri": root.as_uri()}})
            capabilities = receive(process.stdout)["result"]["capabilities"]
            assert capabilities.get("referencesProvider") is True, capabilities
            notification("textDocument/didOpen", {"textDocument": {"uri": uri, "languageId": "gsx", "version": 1, "text": source}})
            first_diagnostics = diagnostics()
            assert first_diagnostics["diagnostics"] == [], first_diagnostics

            line_number = 2
            line = source.splitlines()[line_number]
            calls = []
            cursor = 0
            while True:
                found = line.find("helpers::adjust", cursor)
                if found < 0:
                    break
                calls.append({"line": line_number, "character": utf16_position(line, found + len("helpers::"))})
                cursor = found + len("helpers::adjust")
            assert len(calls) == 2, (line, calls)

            def request(request_id, position, include):
                send({
                    "jsonrpc": "2.0",
                    "id": request_id,
                    "method": "textDocument/references",
                    "params": {
                        "textDocument": {"uri": uri},
                        "position": position,
                        "context": {"includeDeclaration": include},
                    },
                })
                return receive(process.stdout)

            no_decl = request(2, calls[0], False)
            expected_calls = [
                {"uri": uri, "range": {"start": call, "end": {"line": call["line"], "character": call["character"] + len("adjust")}}}
                for call in calls
            ]
            assert no_decl["result"] == expected_calls, no_decl

            with_decl = request(3, calls[1], True)
            assert len(with_decl["result"]) == 3, with_decl
            assert with_decl["result"][0]["uri"] == helper.as_uri(), with_decl
            assert with_decl["result"][0]["range"] == {"start": {"line": 2, "character": 3}, "end": {"line": 2, "character": 9}}, with_decl
            assert with_decl["result"][1:] == expected_calls, with_decl

            comment_line = "// helpers::adjust is not a call"
            comment_position = {"line": 3, "character": len("// helpers::")}
            notification("textDocument/didChange", {"textDocument": {"uri": uri, "version": 2}, "contentChanges": [{"text": source + comment_line + "\n"}]})
            assert diagnostics()["diagnostics"] == []
            unknown = request(4, comment_position, True)
            assert unknown["result"] == [], unknown

            send({"jsonrpc": "2.0", "id": 5, "method": "shutdown"})
            assert receive(process.stdout)["result"] is None
            notification("exit", {})
            assert process.wait(timeout=5) == 0
        finally:
            if process.poll() is None:
                process.kill()
                process.wait()
        assert {p.relative_to(root): p.read_bytes() for p in root.rglob("*") if p.is_file()} == before


source = (
    'import helpers from "./helpers";\n'
    '// helpers::adjust in a comment is not a call\n'
    'async fn Main(id: i64) -> i64 { let label = "π 🦢"; let a = helpers::adjust (id); let b = helpers::adjust(a); return b; }\n'
)
run_profile(["--async", "--support", str(SUPPORT)], "Main.gsx", source)
run_profile(["--async-view", "--functions", "Functions.gsx", "--support", str(SUPPORT), "--support-namespace", "async_support"], "Functions.gsx", source)
if OUTPUT is not None:
    OUTPUT.mkdir(parents=True, exist_ok=True)
    (OUTPUT / "report.json").write_text(json.dumps({"references": True, "profiles": ["async", "async-view"], "fullSuiteRun": False}, indent=2) + "\n")
print("PASS async-profile LSP references")

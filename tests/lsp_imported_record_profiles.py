#!/usr/bin/env python3
"""Imported record constructor hover/definition in async profile inputs."""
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
    while len(body) < size:
        body += stream.read(size - len(body))
    return json.loads(body)


def run_profile(arguments, filename, source):
    with tempfile.TemporaryDirectory(prefix="gandr-lsp-imported-record-") as raw:
        root = Path(raw); package = root / "helpers"; package.mkdir()
        helper = package / "helpers.goose"
        helper.write_text("namespace helpers;\n\nstruct Profile { count: i64, label: u8[..16] }\n")
        document = root / filename; document.write_text(source)
        before = {p.relative_to(root): p.read_bytes() for p in root.rglob("*") if p.is_file()}
        process = subprocess.Popen([str(ROOT / "build/gsxc"), "--lsp", *arguments], cwd=root,
                                   stdin=subprocess.PIPE, stdout=subprocess.PIPE,
                                   stderr=subprocess.PIPE, bufsize=0,
                                   env=dict(os.environ, GANDR_PROJECT_ROOT=str(ROOT)))
        uri = document.as_uri()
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
            line_index = next(i for i, line in enumerate(source.splitlines()) if "helpers::Profile" in line)
            line = source.splitlines()[line_index]
            prefix = line[:line.index("helpers::Profile")]
            character = len(prefix.encode("utf-16-le")) // 2 + len("helpers::")
            position = {"line":line_index, "character":character}
            send({"jsonrpc":"2.0", "id":2, "method":"textDocument/hover", "params":{"textDocument":{"uri":uri},"position":position}})
            hover = receive(process.stdout)
            assert hover["result"]["contents"]["value"] == "**struct helpers::Profile { count: i64, label: string }**", hover
            send({"jsonrpc":"2.0", "id":3, "method":"textDocument/definition", "params":{"textDocument":{"uri":uri},"position":position}})
            definition = receive(process.stdout)["result"]
            assert definition and definition[0]["uri"] == helper.as_uri(), definition
            assert definition[0]["range"] == {"start":{"line":2,"character":7},"end":{"line":2,"character":14}}, definition
            for request_id, field, field_type in ((4, "count", "i64"), (5, "label", "string")):
                field_index = line.index(field, line.index("Profile"))
                field_position = {"line":line_index, "character":len(line[:field_index + 2].encode("utf-16-le")) // 2}
                send({"jsonrpc":"2.0", "id":request_id, "method":"textDocument/hover", "params":{"textDocument":{"uri":uri},"position":field_position}})
                field_hover = receive(process.stdout)
                assert field_hover["result"]["contents"]["value"] == f"**field helpers::Profile.{field}: {field_type}**", field_hover
                send({"jsonrpc":"2.0", "id":request_id + 10, "method":"textDocument/definition", "params":{"textDocument":{"uri":uri},"position":field_position}})
                field_definition = receive(process.stdout)["result"]
                field_line = helper.read_text().splitlines()[2]; field_start = field_line.index(field)
                assert field_definition == [{"uri":helper.as_uri(),"range":{"start":{"line":2,"character":field_start},"end":{"line":2,"character":field_start + len(field)}}}], field_definition
            send({"jsonrpc":"2.0", "id":30, "method":"shutdown"}); assert receive(process.stdout)["result"] is None
            notification("exit", {}); assert process.wait(timeout=5) == 0
        finally:
            if process.poll() is None:
                process.kill(); process.wait()
        assert {p.relative_to(root): p.read_bytes() for p in root.rglob("*") if p.is_file()} == before


source = '''import helpers from "./helpers";
async fn Main(id: i64) -> i64 { let prefix = "π 🪿"; let profile = helpers::Profile { count: id, label: "π" }; return profile.count; }
'''
run_profile(["--async", "--support", str(SUPPORT)], "Main.gsx", source)
run_profile(["--async-view", "--functions", "Functions.gsx", "--support", str(SUPPORT), "--support-namespace", "async_support"], "Functions.gsx", source)
print("PASS imported record async-profile LSP hover/definition")

#!/usr/bin/env python3
"""B312 imported record field hover/definition proof."""
from pathlib import Path
import json
import os
import select
import subprocess
import tempfile

ROOT = Path(__file__).resolve().parents[1]

def frame(message):
    payload = json.dumps(message, ensure_ascii=False).encode()
    return f"Content-Length: {len(payload)}\r\n\r\n".encode() + payload

def receive(stream):
    assert select.select([stream], [], [], 10)[0], "LSP response timeout"
    headers = {}
    while True:
        line = stream.readline()
        assert line
        if line in (b"\r\n", b"\n"):
            break
        key, value = line.decode().split(":", 1)
        headers[key.lower()] = value.strip()
    size = int(headers["content-length"]); body = b""
    while len(body) < size: body += stream.read(size - len(body))
    return json.loads(body)

def units(text):
    return len(text.encode("utf-16-le")) // 2

with tempfile.TemporaryDirectory(prefix="gandr-lsp-imported-fields-", dir=ROOT / "build") as raw:
    root = Path(raw); package = root / "helpers"; package.mkdir()
    helper = package / "helpers.goose"
    helper.write_bytes(("namespace helpers;\r\n\r\n"
                        "struct Profile { count: i64,\r\n// 🪿\r\n"
                        "label: u8[..16] }\r\n").encode())
    body = ('// 🪿\r\nimport helpers from "helpers";\r\nfn App() {\r\n'
            '    let prefix = "π 🪿"; let value = helpers::Profile { label: prefix, count: 1 };\r\n'
            '    let comment = "helpers::Profile.count"; // helpers::Profile.label\r\n'
            '    let local = Local { count: 2 };\r\n'
            '    return <p>{value.count}{local.count}{comment}</p>;\r\n}\r\n')
    body = body.replace('fn App() {', 'struct Local { count: i64 }\r\nfn App() {')
    source = root / "Main.gsx"; source.write_bytes(body.encode()); uri = source.as_uri()
    before = {p.relative_to(root): p.read_bytes() for p in root.rglob("*") if p.is_file()}
    process = subprocess.Popen([str(ROOT / "build/gsxc"), "--lsp"], cwd=root,
                               stdin=subprocess.PIPE, stdout=subprocess.PIPE,
                               stderr=subprocess.PIPE, bufsize=0)
    try:
        def send(message): process.stdin.write(frame(message)); process.stdin.flush()
        def notification(method, params): send({"jsonrpc":"2.0", "method":method, "params":params})
        def diagnostics():
            while True:
                result = receive(process.stdout)
                if result.get("method") == "textDocument/publishDiagnostics" and result["params"]["uri"] == uri:
                    return result["params"]
        send({"jsonrpc":"2.0", "id":1, "method":"initialize", "params":{"capabilities":{}, "rootUri":root.as_uri()}})
        assert receive(process.stdout)["result"]["capabilities"]["hoverProvider"]
        notification("textDocument/didOpen", {"textDocument":{"uri":uri,"languageId":"gsx","version":1,"text":body}})
        assert diagnostics()["diagnostics"] == []
        line_no = next(i for i, value in enumerate(body.splitlines()) if "helpers::Profile" in value)
        line = body.splitlines()[line_no]
        count = line.index("count", line.index("Profile"))
        position = {"line": line_no, "character": units(line[:count + 2])}
        send({"jsonrpc":"2.0", "id":2, "method":"textDocument/hover", "params":{"textDocument":{"uri":uri},"position":position}})
        hover = receive(process.stdout)
        assert hover["result"]["contents"]["value"] == "**field helpers::Profile.count: i64**", hover
        send({"jsonrpc":"2.0", "id":3, "method":"textDocument/definition", "params":{"textDocument":{"uri":uri},"position":position}})
        definition = receive(process.stdout)["result"]
        helper_lines = helper.read_text().splitlines()
        helper_line_no = next(i for i, value in enumerate(helper_lines) if "count:" in value)
        helper_line = helper_lines[helper_line_no]
        start = helper_line.index("count")
        assert definition == [{"uri":helper.as_uri(),"range":{"start":{"line":helper_line_no,"character":start},"end":{"line":helper_line_no,"character":start + len("count")}}}], definition
        label = line.index("label")
        send({"jsonrpc":"2.0", "id":4, "method":"textDocument/hover", "params":{"textDocument":{"uri":uri},"position":{"line":line_no,"character":units(line[:label + 2])}}})
        label_hover = receive(process.stdout)
        assert label_hover["result"]["contents"]["value"] == "**field helpers::Profile.label: string**", label_hover
        send({"jsonrpc":"2.0", "id":14, "method":"textDocument/definition", "params":{"textDocument":{"uri":uri},"position":{"line":line_no,"character":units(line[:label + 2])}}})
        label_definition = receive(process.stdout)["result"]
        helper_lines = helper.read_text().splitlines(); label_line_no = next(i for i, value in enumerate(helper_lines) if "label:" in value)
        helper_line = helper_lines[label_line_no]; label_start = helper_line.index("label")
        assert label_definition == [{"uri":helper.as_uri(),"range":{"start":{"line":label_line_no,"character":units(helper_line[:label_start])},"end":{"line":label_line_no,"character":units(helper_line[:label_start]) + len("label")}}}], label_definition
        comment_row = next(i for i, value in enumerate(body.splitlines()) if '"helpers::Profile.count"' in value)
        comment_line = body.splitlines()[comment_row]
        string_field = comment_line.index("count", comment_line.index('"helpers::Profile'))
        comment_field = comment_line.index("label", comment_line.index("// helpers"))
        local_row = next(i for i, value in enumerate(body.splitlines()) if "local.count" in value)
        local_line = body.splitlines()[local_row]
        negative_positions = ((5, comment_row, string_field + 1), (6, comment_row, comment_field + 1),
                              (7, local_row, local_line.index("count", local_line.index("local")) + 1))
        for request_id, row, column in negative_positions:
            send({"jsonrpc":"2.0","id":request_id,"method":"textDocument/hover",
                  "params":{"textDocument":{"uri":uri},"position":{"line":row,"character":units(body.splitlines()[row][:column])}}})
            assert receive(process.stdout)["result"] is None
            send({"jsonrpc":"2.0","id":request_id + 10,"method":"textDocument/definition",
                  "params":{"textDocument":{"uri":uri},"position":{"line":row,"character":units(body.splitlines()[row][:column])}}})
            assert receive(process.stdout)["result"] == []
        missing = line.index("count") + len("count")
        send({"jsonrpc":"2.0","id":7,"method":"textDocument/hover",
              "params":{"textDocument":{"uri":uri},"position":{"line":line_no,"character":units(line[:missing])}}})
        assert receive(process.stdout)["result"] is None
        send({"jsonrpc":"2.0","id":8,"method":"textDocument/hover",
              "params":{"textDocument":{"uri":uri},"position":{"line":line_no,"character":units(line[:line.index("1")])}}})
        assert receive(process.stdout)["result"] is None
        send({"jsonrpc":"2.0","id":9,"method":"shutdown"}); assert receive(process.stdout)["result"] is None
        notification("exit", {}); assert process.wait(timeout=5) == 0
    finally:
        if process.poll() is None: process.kill(); process.wait()
    assert {p.relative_to(root): p.read_bytes() for p in root.rglob("*") if p.is_file()} == before

def run_canonical_example():
    source = ROOT / "examples/tooling/lsp/Records.gsx"
    helper = ROOT / "examples/tooling/lsp/helpers/helpers.goose"
    body = source.read_text()
    uri = source.as_uri()
    process = subprocess.Popen([str(ROOT / "build/gsxc"), "--lsp"], cwd=ROOT,
                               stdin=subprocess.PIPE, stdout=subprocess.PIPE,
                               stderr=subprocess.PIPE, bufsize=0)
    try:
        def send(message): process.stdin.write(frame(message)); process.stdin.flush()
        def notification(method, params): send({"jsonrpc":"2.0", "method":method, "params":params})
        def diagnostics():
            while True:
                result = receive(process.stdout)
                if result.get("method") == "textDocument/publishDiagnostics" and result["params"]["uri"] == uri:
                    return result["params"]
        send({"jsonrpc":"2.0", "id":20, "method":"initialize", "params":{"capabilities":{}, "rootUri":ROOT.as_uri()}})
        assert receive(process.stdout)["result"]["capabilities"]["hoverProvider"]
        notification("textDocument/didOpen", {"textDocument":{"uri":uri,"languageId":"gsx","version":1,"text":body}})
        assert diagnostics()["diagnostics"] == []
        line_no = next(i for i, line in enumerate(body.splitlines()) if "count:" in line)
        line = body.splitlines()[line_no]; index = line.index("count")
        position = {"line":line_no, "character":len(line[:index + 2].encode("utf-16-le")) // 2}
        send({"jsonrpc":"2.0", "id":21, "method":"textDocument/hover", "params":{"textDocument":{"uri":uri},"position":position}})
        hover = receive(process.stdout)
        assert hover["result"]["contents"]["value"] == "**field helpers::Profile.count: i64**", hover
        send({"jsonrpc":"2.0", "id":22, "method":"textDocument/definition", "params":{"textDocument":{"uri":uri},"position":position}})
        definition = receive(process.stdout)["result"]
        helper_line = helper.read_text().splitlines()[6]; start = helper_line.index("count")
        assert definition == [{"uri":helper.as_uri(),"range":{"start":{"line":6,"character":start},"end":{"line":6,"character":start + len("count")}}}], definition
        send({"jsonrpc":"2.0", "id":23, "method":"shutdown"}); assert receive(process.stdout)["result"] is None
        notification("exit", {}); assert process.wait(timeout=5) == 0
    finally:
        if process.poll() is None: process.kill(); process.wait()

run_canonical_example()
print("PASS imported record field hover/definition and canonical Records.gsx")

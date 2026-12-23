#!/usr/bin/env python3
"""B312 imported record-constructor completion proof."""
from pathlib import Path
import json
import select
import subprocess
import tempfile

ROOT = Path(__file__).resolve().parents[1]

def run(body, line, character, arguments=()):
    with tempfile.TemporaryDirectory(prefix="gandr-lsp-imported-record-completion-", dir=ROOT / "build") as raw:
        root = Path(raw); package = root / "helpers"; package.mkdir()
        (package / "helpers.goose").write_text(
            "namespace helpers;\r\n\r\nstruct Profile { count: i64, label: u8[..16] }\r\n"
        )
        source = root / ("Functions.gsx" if "--async-view" in arguments else "App.gsx"); source.write_text(body); uri = source.as_uri()
        resolved = []
        for argument in arguments:
            if argument == str(ROOT / "examples/async/capabilities.goose"):
                support = root / "support.goose"; support.write_text((ROOT / "examples/async/capabilities.goose").read_text()); resolved.append(str(support))
            elif argument == "Functions.gsx": resolved.append(str(root / argument))
            else: resolved.append(argument)
        process = subprocess.Popen([str(ROOT / "build/gsxc"), "--lsp", *resolved], cwd=root, stdin=subprocess.PIPE,
                                   stdout=subprocess.PIPE, stderr=subprocess.PIPE, bufsize=0)
        def send(message):
            payload = json.dumps(message, ensure_ascii=False).encode()
            process.stdin.write(f"Content-Length: {len(payload)}\r\n\r\n".encode() + payload); process.stdin.flush()
        def receive():
            assert select.select([process.stdout], [], [], 10)[0], "LSP response timeout"
            headers = {}
            while True:
                part = process.stdout.readline(); assert part, process.stderr.read().decode()
                if part in (b"\r\n", b"\n"): break
                key, value = part.decode().split(":", 1); headers[key.lower()] = value.strip()
            return json.loads(process.stdout.read(int(headers["content-length"])))
        try:
            send({"jsonrpc": "2.0", "id": 1, "method": "initialize", "params": {}})
            while receive().get("id") != 1: pass
            send({"jsonrpc": "2.0", "method": "textDocument/didOpen", "params": {"textDocument": {"uri": uri, "languageId": "gsx", "version": 1, "text": body}}})
            send({"jsonrpc": "2.0", "id": 2, "method": "textDocument/completion", "params": {"textDocument": {"uri": uri}, "position": {"line": line, "character": character}}})
            while True:
                result = receive()
                if result.get("id") == 2: break
            send({"jsonrpc": "2.0", "id": 3, "method": "shutdown"})
            while receive().get("id") != 3: pass
            send({"jsonrpc": "2.0", "method": "exit", "params": {}}); assert process.wait(timeout=5) == 0
            return result["result"]
        finally:
            if process.poll() is None: process.kill(); process.wait()

body = ('// 🪿\r\nimport helpers from "helpers";\r\nfn App() { let prefix = "π 🪿"; '
        'let value = helpers::Profile { count: 1, label: "π 🪿" }; return <p>{value.count}{prefix}</p>; }\r\n')
line = body.splitlines()[2]
token = "helpers::Profile"
token_start = line.index(token) + len("helpers::")
cursor = len(line[:token_start + len("Pro")].encode("utf-16-le")) // 2
result = run(body, 2, cursor)
items = [item for item in result["items"] if item["label"] == "Profile"]
assert len(items) == 1, result
item = items[0]
assert item["kind"] == 22, result
assert "helpers::Profile" in item["detail"] and "count: i64" in item["detail"] and "label: string" in item["detail"], result
edit = item["textEdit"]
start = len(line[:token_start].encode("utf-16-le")) // 2
end = len(line[:token_start + len("Profile")].encode("utf-16-le")) // 2
assert edit["range"] == {"start": {"line": 2, "character": start}, "end": {"line": 2, "character": end}}, result
assert edit["newText"] == "Profile", result
assert line[:token_start] + edit["newText"] + line[token_start + len("Profile"):] == line

partial = body.replace("helpers::Profile", "helpers::")
partial_line = partial.splitlines()[2]; partial_at = partial_line.index("helpers::") + len("helpers::")
partial_result = run(partial, 2, len(partial_line[:partial_at].encode("utf-16-le")) // 2)
assert any(item["label"] == "Profile" and item["kind"] == 22 for item in partial_result["items"]), partial_result

unknown = body.replace("helpers::Profile", "other::Pro")
unknown_line = unknown.splitlines()[2]; unknown_at = unknown_line.index("other::Pro") + len("other::Pro")
assert run(unknown, 2, len(unknown_line[:unknown_at].encode("utf-16-le")) // 2)["items"] == [], "unknown alias must not fabricate records"
profile_body = ('import helpers from "helpers";\n'
                'async fn Main(value: i64) -> i64 { let record = helpers::Profile { count: value, label: "π" }; return record.count; }\n')
profile_line = profile_body.splitlines()[1]
profile_at = profile_line.index("helpers::Profile") + len("helpers::Pro")
profile_character = len(profile_line[:profile_at].encode("utf-16-le")) // 2
for profile_args in (("--async", "--support", str(ROOT / "examples/async/capabilities.goose")),
                     ("--async-view", "--functions", "Functions.gsx", "--support", str(ROOT / "examples/async/capabilities.goose"), "--support-namespace", "async_support")):
    profile_result = run(profile_body, 1, profile_character, profile_args)
    profile_items = [item for item in profile_result["items"] if item["label"] == "Profile"]
    assert profile_items and profile_items[0]["kind"] == 22, profile_result
print("PASS imported record constructor completion: kind, detail, UTF-16 replacement and unfinished token")

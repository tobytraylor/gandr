#!/usr/bin/env python3
"""B312 imported record-constructor field completion proof."""
from pathlib import Path
import json
import select
import subprocess
import tempfile

ROOT = Path(__file__).resolve().parents[1]

def completion(body, line_number, character, arguments=(), helper_body=None):
    with tempfile.TemporaryDirectory(prefix="gandr-lsp-record-field-", dir=ROOT / "build") as raw:
        root = Path(raw); package = root / "helpers"; package.mkdir()
        (package / "helpers.goose").write_text(helper_body if helper_body is not None else
            "namespace helpers;\r\n\r\nstruct Profile { count: i64, title: u8[..16], label: u8[..16] }\r\n")
        source = root / ("Functions.gsx" if "--async-view" in arguments else "App.gsx")
        source.write_text(body); uri = source.as_uri()
        resolved = []
        for argument in arguments:
            if argument == str(ROOT / "examples/async/capabilities.goose"):
                support = root / "support.goose"; support.write_text((ROOT / "examples/async/capabilities.goose").read_text()); resolved.append(str(support))
            elif argument == "Functions.gsx": resolved.append(str(source))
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
            send({"jsonrpc": "2.0", "id": 2, "method": "textDocument/completion", "params": {"textDocument": {"uri": uri}, "position": {"line": line_number, "character": character}}})
            while True:
                result = receive()
                if result.get("id") == 2: break
            send({"jsonrpc": "2.0", "id": 3, "method": "shutdown"})
            while receive().get("id") != 3: pass
            send({"jsonrpc": "2.0", "method": "exit", "params": {}}); assert process.wait(timeout=5) == 0
            return result["result"]
        finally:
            if process.poll() is None: process.kill(); process.wait()

body = ('// 🪿\r\nimport helpers from "helpers";\r\nfn App() { let value = helpers::Profile { count: 1, title: "prior", label: "π 🪿" }; return <p>{value.count}</p>; }\r\n')
line = body.splitlines()[2]
field_start = line.index("label")
cursor = len(line[:field_start + 2].encode("utf-16-le")) // 2
result = completion(body, 2, cursor)
items = [item for item in result["items"] if item["label"] == "label"]
assert len(items) == 1 and items[0]["kind"] == 5, result
item = items[0]; assert item["detail"] == "helpers::Profile.label: string", result
edit = item["textEdit"]
assert edit["newText"] == "label", result
assert edit["range"] == {"start": {"line": 2, "character": len(line[:field_start].encode("utf-16-le")) // 2},
                          "end": {"line": 2, "character": len(line[:field_start + 5].encode("utf-16-le")) // 2}}, result

for profile_args in (("--async", "--support", str(ROOT / "examples/async/capabilities.goose")),
                     ("--async-view", "--functions", "Functions.gsx", "--support", str(ROOT / "examples/async/capabilities.goose"), "--support-namespace", "async_support")):
    profile_body = ('import helpers from "helpers";\n'
                    'async fn Main(value: i64) -> i64 { let record = helpers::Profile { count: value, title: "prior", label: "π" }; return record.count; }\n')
    profile_line = profile_body.splitlines()[1]; start = profile_line.index("label")
    profile_result = completion(profile_body, 1, len(profile_line[:start + 2].encode("utf-16-le")) // 2, profile_args)
    assert any(item["label"] == "label" and item["kind"] == 5 for item in profile_result["items"]), profile_result

commented = body.replace('label: "π 🪿"', '/* label */: "π 🪿"')
comment_line = commented.splitlines()[2]; comment_at = comment_line.index("/* label */") + len("/* label */")
commented_result = completion(commented, 2, len(comment_line[:comment_at].encode("utf-16-le")) // 2)
assert not any(item["label"] == "label" and item["kind"] == 5 for item in commented_result["items"]), "comments must not fabricate field candidates"
unknown = body.replace("helpers::Profile", "other::Profile")
unknown_line = unknown.splitlines()[2]; unknown_at = unknown_line.index("label") + 2
assert completion(unknown, 2, len(unknown_line[:unknown_at].encode("utf-16-le")) // 2)["items"] == [], "unknown aliases must not fabricate fields"
quoted = body.replace('let value = helpers::Profile { count: 1, title: "prior", label: "π 🪿" };', 'let text = "helpers::Profile { la";')
quoted_line = quoted.splitlines()[2]; quoted_at = quoted_line.index("helpers::Profile") + len("helpers::Profile { la")
assert completion(quoted, 2, len(quoted_line[:quoted_at].encode("utf-16-le")) // 2)["items"] == [], "quoted text must not fabricate fields"
commented_outer = body.replace('let value = helpers::Profile { count: 1, title: "prior", label: "π 🪿" };', '/* helpers::Profile { la */ let value = 1;')
commented_outer_line = commented_outer.splitlines()[2]; commented_outer_at = commented_outer_line.index("helpers::Profile") + len("helpers::Profile { la")
assert not any(item["label"] == "label" and item["kind"] == 5 for item in completion(commented_outer, 2, len(commented_outer_line[:commented_outer_at].encode("utf-16-le")) // 2)["items"]), "comments must not fabricate fields"
rhs = body.replace('count: 1, title:', 'count: la')
rhs_line = rhs.splitlines()[2]; rhs_at = rhs_line.index("count: la") + len("count: la")
assert completion(rhs, 2, len(rhs_line[:rhs_at].encode("utf-16-le")) // 2)["items"] == [], "record values must not be treated as field keys"
later = body.replace('title: "prior", label:', 'title: "prior", la')
later_line = later.splitlines()[2]; later_at = later_line.index("title: \"prior\", la") + len('title: "prior", la')
later_result = completion(later, 2, len(later_line[:later_at].encode("utf-16-le")) // 2)
assert any(item["label"] == "label" and item["kind"] == 5 for item in later_result["items"]), later_result
comment_later = body.replace('title: "prior", label:', 'title: "prior", /* between fields */ la')
comment_later_line = comment_later.splitlines()[2]; comment_later_at = comment_later_line.index("/* between fields */ la") + len("/* between fields */ la")
comment_later_result = completion(comment_later, 2, len(comment_later_line[:comment_later_at].encode("utf-16-le")) // 2)
assert any(item["label"] == "label" and item["kind"] == 5 for item in comment_later_result["items"]), comment_later_result
outside = body.replace('let value = helpers::Profile { count: 1, title: "prior", label: "π 🪿" };', 'let value = helpers::Profile { count: 1, title: "prior", label: "π 🪿" }; let other = call(1, la')
outside_line = outside.splitlines()[2]; outside_at = outside_line.index("call(1, la") + len("call(1, la")
assert completion(outside, 2, len(outside_line[:outside_at].encode("utf-16-le")) // 2)["items"] == [], "closed constructors must not leak fields"
rhs_call = body.replace('count: 1, title:', 'count: call(1, la')
rhs_call_line = rhs_call.splitlines()[2]; rhs_call_at = rhs_call_line.index("call(1, la") + len("call(1, la")
assert completion(rhs_call, 2, len(rhs_call_line[:rhs_call_at].encode("utf-16-le")) // 2)["items"] == [], "nested calls must not fabricate fields"
closing = body.replace('count: 1, label: "π 🪿"', 'count: 1, label: "π 🪿"')
closing_line = closing.splitlines()[2]; closing_at = closing_line.index('};') + 1
assert completion(closing, 2, len(closing_line[:closing_at].encode("utf-16-le")) // 2)["items"] == [], "closing braces must not fabricate fields"
authored = ROOT / "examples/tooling/lsp"
canonical = (authored / "Records.gsx").read_text()
canonical_line, canonical_text = next((i, line) for i, line in enumerate(canonical.splitlines()) if line.lstrip().startswith("label:"))
canonical_cursor = len(canonical_text[:canonical_text.index("label") + 2].encode("utf-16-le")) // 2
canonical_result = completion(canonical, canonical_line, canonical_cursor,
                              helper_body=(authored / "helpers/helpers.goose").read_text())
assert any(item["label"] == "label" and item["kind"] == 5 and item["detail"] == "helpers::Profile.label: string"
           for item in canonical_result["items"]), canonical_result
print("PASS imported record field completion: default, async, async-view, UTF-16 suffix, negative contexts and canonical Records.gsx")

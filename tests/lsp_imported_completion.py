#!/usr/bin/env python3
"""Bounded completion for validated imported Goose helper members."""
from pathlib import Path
import json
import select
import subprocess
import tempfile

ROOT = Path(__file__).resolve().parents[1]

def run(body, line, character, method="textDocument/completion", helper_body=None):
    with tempfile.TemporaryDirectory(prefix="gandr-lsp-imported-completion-") as raw:
        root = Path(raw); package = root / "helpers"; package.mkdir()
        (package / "helpers.goose").write_text(helper_body if helper_body is not None else "namespace helpers;\nfn add(value: i64) -> i64 { return value + 1; }\nfn adjust(value: i64) -> i64 { return value * 2; }\n")
        source = root / "App.gsx"; source.write_text(body); uri = source.as_uri()
        process = subprocess.Popen([str(ROOT / "build/gsxc"), "--lsp"], cwd=root, stdin=subprocess.PIPE,
                                   stdout=subprocess.PIPE, stderr=subprocess.PIPE, bufsize=0)
        def send(message):
            payload = json.dumps(message, ensure_ascii=False).encode(); process.stdin.write(f"Content-Length: {len(payload)}\r\n\r\n".encode() + payload); process.stdin.flush()
        def receive():
            assert select.select([process.stdout], [], [], 10)[0], "LSP response timeout"
            headers = {}
            while True:
                part = process.stdout.readline(); assert part, process.stderr.read().decode()
                if part in (b"\r\n", b"\n"): break
                key, value = part.decode().split(":", 1); headers[key.lower()] = value.strip()
            return json.loads(process.stdout.read(int(headers["content-length"])))
        try:
            send({"jsonrpc":"2.0", "id":1, "method":"initialize", "params":{}})
            while receive().get("id") != 1: pass
            send({"jsonrpc":"2.0", "method":"textDocument/didOpen", "params":{"textDocument":{"uri":uri,"languageId":"gsx","version":1,"text":body}}})
            send({"jsonrpc":"2.0", "id":2, "method":method, "params":{"textDocument":{"uri":uri},"position":{"line":line,"character":character}}})
            while True:
                result = receive()
                if result.get("id") == 2: break
            send({"jsonrpc":"2.0", "id":3, "method":"shutdown"})
            while receive().get("id") != 3: pass
            send({"jsonrpc":"2.0", "method":"exit", "params":{}}); assert process.wait(timeout=5) == 0
            return result["result"]
        finally:
            if process.poll() is None: process.kill(); process.wait()

body = 'import helpers from "./helpers";\r\nfn App() { let label = "π 🪿"; let value = helpers::adjust(1); return <p>{value}</p>; }\r\n'
line = body.splitlines()[1]; cursor = len(line[:line.index("helpers::adjust") + len("helpers::ad")].encode("utf-16-le")) // 2
result = run(body, 1, cursor)
labels = {item["label"] for item in result["items"]}
assert labels == {"add", "adjust"}, result
for item in result["items"]:
    assert item["detail"] == "fn(i64) -> i64", result
    assert item["textEdit"]["range"]["start"]["character"] == cursor - 2, result
    assert item["textEdit"]["range"]["end"]["character"] == cursor + 4, result
    assert item["textEdit"]["newText"] == item["label"], result
assert result["isIncomplete"] is False
empty_at = line.index("helpers::adjust") + len("helpers::")
empty_result = run(body, 1, len(line[:empty_at].encode("utf-16-le")) // 2)
assert {item["label"] for item in empty_result["items"]} == {"add", "adjust"}, empty_result
for item in empty_result["items"]:
    assert item["textEdit"]["range"]["start"]["character"] == len(line[:empty_at].encode("utf-16-le")) // 2, empty_result
    assert item["textEdit"]["range"]["end"]["character"] == len(line[:empty_at + len("adjust")].encode("utf-16-le")) // 2, empty_result
    start = empty_at; end = start + len("adjust")
    assert line[:start] + item["textEdit"]["newText"] + line[end:] == line[:start] + item["label"] + line[end:], empty_result
partial = 'import helpers from "./helpers";\nfn App() { let value = helpers::ad; return <p>{value}</p>; }\n'
partial_line = partial.splitlines()[1]; partial_at = partial_line.index("helpers::ad") + len("helpers::ad")
partial_result = run(partial, 1, len(partial_line[:partial_at].encode("utf-16-le")) // 2)
assert {item["label"] for item in partial_result["items"]} == {"add", "adjust"}, partial_result


unknown = 'import helpers from "./helpers";\nfn App() { let value = other::ad; return <p>{value}</p>; }\n'
unknown_line = unknown.splitlines()[1]; unknown_at = unknown_line.index("other::ad") + len("other::ad")
assert run(unknown, 1, len(unknown_line[:unknown_at].encode("utf-16-le")) // 2)["items"] == [], "unknown aliases must not fabricate members"
quoted = 'fn App() { let value = "helpers::ad"; return <p>{value}</p>; }\n'
quoted_line = quoted.splitlines()[0]; quoted_at = quoted_line.index("helpers::ad") + len("helpers::ad")
assert run(quoted, 0, len(quoted_line[:quoted_at].encode("utf-16-le")) // 2)["items"] == [], "strings must not become module contexts"
comment = '// helpers::ad\nfn App() { return <p>ok</p>; }\n'
assert run(comment, 0, len("// helpers::ad".encode("utf-16-le")) // 2)["items"] == [], "comments must not become module contexts"
plain = 'import helpers from "./helpers";\nfn App() { return <p>helpers::ad</p>; }\n'
assert run(plain, 1, len('fn App() { return <p>helpers::ad'.encode("utf-16-le")) // 2)["items"] == [], "plain markup must not become code contexts"
fragment = 'import helpers from "./helpers";\nfn App() { return <>helpers::ad</>; }\n'
fragment_line = fragment.splitlines()[1]; fragment_at = fragment_line.index("helpers::ad") + len("helpers::ad")
assert run(fragment, 1, len(fragment_line[:fragment_at].encode("utf-16-le")) // 2)["items"] == [], "fragment plaintext must not become code contexts"
after_void = 'import helpers from "./helpers";\nfn App() { let value = helpers::ad; return <input />; }\n'
after_void_line = after_void.splitlines()[1]; after_void_at = after_void_line.index("helpers::ad") + len("helpers::ad")
assert {item["label"] for item in run(after_void, 1, len(after_void_line[:after_void_at].encode("utf-16-le")) // 2)["items"]} == {"add", "adjust"}, "code after a void tag must remain eligible"
attribute = 'import helpers from "./helpers";\nfn App() { return <div data-value={helpers::ad}></div>; }\n'
attribute_line = attribute.splitlines()[1]; attribute_at = attribute_line.index("helpers::ad") + len("helpers::ad")
assert {item["label"] for item in run(attribute, 1, len(attribute_line[:attribute_at].encode("utf-16-le")) // 2)["items"]} == {"add", "adjust"}, "attribute expressions are code contexts"
nested_attribute = attribute.replace("return <div", "return <><div").replace("</div>;", "</div></>;")
nested_line = nested_attribute.splitlines()[1]; nested_at = nested_line.index("helpers::ad") + len("helpers::ad")
assert {item["label"] for item in run(nested_attribute, 1, len(nested_line[:nested_at].encode("utf-16-le")) // 2)["items"]} == {"add", "adjust"}, "nested attribute expressions are code contexts"
qualified = 'import helpers from "./helpers";\nfn App() { let value = object.helpers::ad; return <p>{value}</p>; }\n'
qualified_line = qualified.splitlines()[1]; qualified_at = qualified_line.index("helpers::ad") + len("helpers::ad")
assert run(qualified, 1, len(qualified_line[:qualified_at].encode("utf-16-le")) // 2)["items"] == [], "member-qualified aliases must not leak suggestions"
numeric = 'import helpers from "./helpers";\nfn App() { let value = 1helpers::ad; return <p>{value}</p>; }\n'
numeric_line = numeric.splitlines()[1]; numeric_at = numeric_line.index("1helpers::ad") + len("1helpers::ad")
assert run(numeric, 1, len(numeric_line[:numeric_at].encode("utf-16-le")) // 2)["items"] == [], "invalid aliases must not fabricate members"
signature_helper = "namespace helpers;\nstruct Pair { left: i64, right: i64 }\nfn mix(a: i64, b: bool, c: i64, d: bool, e: Pair, f: bool) -> i64 { return a; }\n"
signature_body = 'import helpers from "./helpers";\nfn App() { let prefix="π 🪿"; let value = helpers::mix(1, false, 2, /* outer /* , } */ , ) */ true, helpers::Pair { left: 3, right: 4 }, false,); return <p>{value}</p>; }\n'
signature_line = signature_body.splitlines()[1]; comma = signature_line.index("right")
signature_result = run(signature_body, 1, len(signature_line[:comma].encode("utf-16-le")) // 2, "textDocument/signatureHelp", signature_helper)
assert signature_result["activeParameter"] == 4, signature_result
assert signature_result["signatures"][0]["label"] == "helpers::mix(i64, bool, i64, bool, helpers::Pair, bool) -> i64", signature_result
assert len(signature_result["signatures"][0]["parameters"]) == 6, signature_result
signature = signature_result["signatures"][0]
assert signature["activeParameter"] == 4
assert [signature["label"][start:end] for start,end in (p["label"] for p in signature["parameters"])] == ["i64", "bool", "i64", "bool", "helpers::Pair", "bool"]
unknown_signature = signature_body.replace("helpers::mix", "other::mix")
unknown_signature_line = unknown_signature.splitlines()[1]; unknown_comma = unknown_signature_line.index(",") + 1
assert run(unknown_signature, 1, len(unknown_signature_line[:unknown_comma].encode("utf-16-le")) // 2, "textDocument/signatureHelp", signature_helper) is None
enum_helper = "namespace helpers;\nenum Mode { cold, warm }\n"
enum_body = 'import helpers from "./helpers";\nfn App() { let prefix = "π 🪿"; let mode = helpers::Mode.cold; return <p>{prefix}{mode}</p>; }\n'
enum_line = enum_body.splitlines()[1]
enum_start = enum_line.index("helpers::") + len("helpers::")
enum_at = enum_start + len("Mo")
enum_result = run(enum_body, 1, len(enum_line[:enum_at].encode("utf-16-le")) // 2, helper_body=enum_helper)
assert {item["label"] for item in enum_result["items"]} == {"Mode"}, enum_result
enum_item = enum_result["items"][0]
assert enum_item["kind"] == 13 and enum_item["detail"] == "enum helpers::Mode", enum_result
assert enum_item["textEdit"]["newText"] == "Mode", enum_result
assert enum_item["textEdit"]["range"]["start"]["character"] == len(enum_line[:enum_start].encode("utf-16-le")) // 2, enum_result
assert enum_item["textEdit"]["range"]["end"]["character"] == len(enum_line[:enum_start + len("Mode")].encode("utf-16-le")) // 2, enum_result
incomplete = 'import helpers from "./helpers";\nfn App() { let mode = helpers::Mo; return <p>{mode}</p>; }\n'
incomplete_line = incomplete.splitlines()[1]
incomplete_at = incomplete_line.index("helpers::Mo") + len("helpers::Mo")
incomplete_result = run(incomplete, 1, len(incomplete_line[:incomplete_at].encode("utf-16-le")) // 2, helper_body=enum_helper)
assert {item["label"] for item in incomplete_result["items"]} == {"Mode"}, incomplete_result
print("PASS imported helper completion and signature help: metadata, UTF-16 edits, active parameter and unknown context")

#!/usr/bin/env python3
"""Focused B312 textDocument/references protocol proof.

The test intentionally exercises only parsed GSX declarations/component tags and
validated imported helper calls.  It is not a workspace-wide index test.
"""
from pathlib import Path
import json
import os
import select
import subprocess
import tempfile

ROOT = Path(__file__).resolve().parents[1]
TOOL = os.environ.get("GANDR_LSP_TEST_TOOL", str(ROOT / "build/gsxc"))
OUTPUT = Path(os.environ.get("GANDR_LSP_TEST_OUTPUT", str(ROOT / "build/lsp-references")))
OUTPUT.mkdir(parents=True, exist_ok=True)

def frame(message):
    raw = json.dumps(message, ensure_ascii=False, separators=(",", ":")).encode()
    return f"Content-Length: {len(raw)}\r\n\r\n".encode() + raw

def position(source, needle, occurrence=0):
    lines = source.splitlines()
    seen = 0
    for line_no, line in enumerate(lines):
        start = 0
        while True:
            found = line.find(needle, start)
            if found < 0: break
            if seen == occurrence: return {"line": line_no, "character": len(line[:found].encode("utf-16-le")) // 2}
            seen += 1; start = found + 1
    raise AssertionError(f"missing {needle!r} occurrence {occurrence}")

def span(uri, source, needle, occurrence=0):
    start = position(source, needle, occurrence)
    end = dict(start); end["character"] += len(needle.encode("utf-16-le")) // 2
    return {"uri": uri, "range": {"start": start, "end": end}}

def receive(stream, process):
    ready = select.select([stream], [], [], 10)[0]
    assert ready, f"LSP timeout (exit={process.poll()})"
    headers = {}
    while True:
        line = stream.readline(); assert line, "LSP exited unexpectedly"
        if line in (b"\r\n", b"\n"): break
        key, value = line.decode().split(":", 1); headers[key.lower()] = value.strip()
    size = int(headers["content-length"]); body = b""
    while len(body) < size: body += stream.read(size - len(body))
    return json.loads(body)

with tempfile.TemporaryDirectory(prefix="gandr references ") as raw:
    root = Path(raw); package = root / "helpers"; package.mkdir(); main = root / "Main.gsx"
    helper = package / "helpers.goose"
    helper_body = "// π helper\r\nnamespace helpers;\r\n\r\nfn adjust(value: i64) -> i64 {\r\n    return value + 1;\r\n}\r\nenum Mode { cold, warm }\r\n"
    main_body = "// 🪿\r\nimport helpers from \"helpers\";\r\nfn Card() { return <p>card</p>; }\r\nfn App() { let label=\"π 🪿\"; let text=\"helpers::adjust\"; let a=helpers::adjust(1); let mode=helpers::Mode.cold; return <main><Card /><Card></Card><p>{helpers::adjust(a)}{mode}</p></main>; } // helpers::adjust\r\n"
    card_path = root / "card.gsx"; card_uri = card_path.as_uri(); component_main = root / "component_main.gsx"; component_uri = component_main.as_uri()
    card_body = "fn Card() { return <p>disk</p>; }\r\n"
    component_body = "import.card;\r\nfn App() { return <><Card /><Card /></>; }\r\n"
    long_dir = root / ("x" * 180); long_dir.mkdir(); long_path = long_dir / "LongReferences.gsx"; long_uri = long_path.as_uri()
    long_body = "fn Card() { return <p>card</p>; }\r\nfn App() { return <main>" + "".join("<Card />" for _ in range(500)) + "</main>; }\r\n"
    helper.write_bytes(helper_body.encode()); main.write_bytes(main_body.encode()); card_path.write_bytes(card_body.encode()); component_main.write_bytes(component_body.encode())
    long_path.write_text(long_body)
    uri, helper_uri = main.as_uri(), helper.as_uri()
    before = {path: path.read_bytes() for path in root.rglob("*") if path.is_file()}
    process = subprocess.Popen([TOOL, "--lsp"], cwd=root, stdin=subprocess.PIPE, stdout=subprocess.PIPE, stderr=subprocess.PIPE, bufsize=0)
    checks = []
    try:
        def send(message): process.stdin.write(frame(message)); process.stdin.flush()
        def notification(method, params): send({"jsonrpc":"2.0", "method":method, "params":params})
        def response(identifier):
            while True:
                item = receive(process.stdout, process)
                if item.get("id") == identifier: return item
        send({"jsonrpc":"2.0", "id":1, "method":"initialize", "params":{"rootUri":root.as_uri(), "capabilities":{}}})
        capabilities = response(1)["result"]["capabilities"]
        assert capabilities.get("referencesProvider") is True, capabilities
        notification("textDocument/didOpen", {"textDocument":{"uri":uri,"languageId":"gsx","version":1,"text":main_body}})
        while True:
            item = receive(process.stdout, process)
            if item.get("method") == "textDocument/publishDiagnostics" and item["params"]["uri"] == uri:
                assert item["params"]["diagnostics"] == [], item["params"]["diagnostics"]
                break
        card_position = position(main_body, "Card", 1)
        send({"jsonrpc":"2.0", "id":2, "method":"textDocument/references", "params":{"textDocument":{"uri":uri}, "position":card_position, "context":{"includeDeclaration":False}}})
        card_refs = response(2)["result"]
        expected_cards = [span(uri, main_body, "Card", 1), span(uri, main_body, "Card", 2), span(uri, main_body, "Card", 3)]
        assert card_refs == expected_cards, card_refs
        send({"jsonrpc":"2.0", "id":3, "method":"textDocument/references", "params":{"textDocument":{"uri":uri}, "position":card_position, "context":{"includeDeclaration":True}}})
        with_decl = response(3)["result"]
        assert with_decl == [span(uri, main_body, "Card", 0), *expected_cards], with_decl
        checks.append("component opening-tag references and optional declaration use exact CRLF UTF-16 ranges")

        helper_position = position(main_body, "adjust", 1)
        send({"jsonrpc":"2.0", "id":4, "method":"textDocument/references", "params":{"textDocument":{"uri":uri}, "position":helper_position, "context":{"includeDeclaration":False}}})
        helper_refs = response(4)["result"]
        expected_helpers = [span(uri, main_body, "adjust", 1), span(uri, main_body, "adjust", 2)]
        assert helper_refs == expected_helpers, helper_refs
        send({"jsonrpc":"2.0", "id":5, "method":"textDocument/references", "params":{"textDocument":{"uri":uri}, "position":helper_position, "context":{"includeDeclaration":True}}})
        helper_decl = response(5)["result"]
        assert helper_decl == [span(helper_uri, helper_body, "adjust"), *expected_helpers], helper_decl
        checks.append("imported helper calls include physical declaration only when requested")
        enum_position = position(main_body, "cold")
        send({"jsonrpc":"2.0", "id":6, "method":"textDocument/references", "params":{"textDocument":{"uri":uri}, "position":enum_position, "context":{"includeDeclaration":False}}})
        enum_refs = response(6)["result"]
        assert enum_refs == [span(uri, main_body, "cold")], enum_refs
        send({"jsonrpc":"2.0", "id":16, "method":"textDocument/references", "params":{"textDocument":{"uri":uri}, "position":enum_position, "context":{"includeDeclaration":True}}})
        enum_with_decl = response(16)["result"]
        assert enum_with_decl == [span(helper_uri, helper_body, "cold"), span(uri, main_body, "cold")], enum_with_decl
        checks.append("imported enum member references reuse declaration provenance and UTF-16 ranges")
        send({"jsonrpc":"2.0", "id":7, "method":"textDocument/references", "params":{"textDocument":{"uri":uri}, "position":helper_position, "context":{}}})
        malformed = response(7); assert malformed.get("error", {}).get("code") == -32602, malformed
        checks.append("references require a boolean includeDeclaration context")

        # Imported GSX overlays must update declaration provenance too.  The
        # Goose helper above deliberately keeps its declaration line stable;
        # this separate module shifts the component declaration in memory.
        notification("textDocument/didOpen", {"textDocument":{"uri":card_uri,"languageId":"gsx","version":1,"text":card_body}})
        notification("textDocument/didOpen", {"textDocument":{"uri":component_uri,"languageId":"gsx","version":1,"text":component_body}})
        component_position = position(component_body, "Card", 0)
        send({"jsonrpc":"2.0", "id":8, "method":"textDocument/references", "params":{"textDocument":{"uri":component_uri}, "position":component_position, "context":{"includeDeclaration":True}}})
        component_refs = response(8)["result"]
        assert component_refs == [span(card_uri, card_body, "Card"), span(component_uri, component_body, "Card", 0), span(component_uri, component_body, "Card", 1)], component_refs
        shifted_card = "// π overlay\r\n\r\nfn Card() { return <p>overlay</p>; }\r\n"
        notification("textDocument/didChange", {"textDocument":{"uri":card_uri,"version":2}, "contentChanges":[{"text":shifted_card}]})
        send({"jsonrpc":"2.0", "id":9, "method":"textDocument/references", "params":{"textDocument":{"uri":component_uri}, "position":component_position, "context":{"includeDeclaration":True}}})
        shifted_refs = response(9)["result"]
        assert shifted_refs[0] == span(card_uri, shifted_card, "Card"), shifted_refs
        checks.append("imported GSX overlay shifts declaration provenance without filesystem writes")

        # Strings, comments and unknown aliases are deliberately non-reference
        # contexts; paired closing names now resolve to the same component.
        negatives = [
            position(main_body, "helpers::adjust", 2),
            position(main_body, "helpers::adjust", 3),
            {"line": 0, "character": main_body.splitlines()[0].index("🪿") + 1},
            {"line": 3, "character": len(main_body.splitlines()[3].encode("utf-16-le")) // 2 + 1},
        ]
        for identifier, pos in enumerate(negatives, 20):
            send({"jsonrpc":"2.0", "id":identifier, "method":"textDocument/references", "params":{"textDocument":{"uri":uri}, "position":pos, "context":{"includeDeclaration":False}}})
            assert response(identifier)["result"] == []
        checks.append("unsupported/comment positions return no references")

        # Active and queued cancellation must use the standard JSON-RPC error.
        send({"jsonrpc":"2.0", "id":30, "method":"textDocument/references", "params":{"textDocument":{"uri":uri}, "position":helper_position, "context":{"includeDeclaration":True}}})
        send({"jsonrpc":"2.0", "id":31, "method":"textDocument/references", "params":{"textDocument":{"uri":uri}, "position":card_position, "context":{"includeDeclaration":False}}})
        send({"jsonrpc":"2.0", "method":"$/cancelRequest", "params":{"id":31}})
        send({"jsonrpc":"2.0", "method":"$/cancelRequest", "params":{"id":30}})
        canceled_a = response(30); canceled_b = response(31)
        assert canceled_a.get("error", {}).get("code") == -32800, canceled_a
        assert canceled_b.get("error", {}).get("code") == -32800, canceled_b
        checks.append("active and queued reference requests return standard cancellation errors")

        # A short synthetic URI keeps 512 locations below the byte budget, so
        # the following 513-location request proves the count cap separately.
        count_uri = "file:///tmp/r.gsx"
        count_body = "fn Card() { return <p>card</p>; }\nfn Many() { return <main>" + "".join("<Card />" for _ in range(512)) + "</main>; }\nfn App() { return <p>ok</p>; }\n"
        notification("textDocument/didOpen", {"textDocument":{"uri":count_uri,"languageId":"gsx","version":1,"text":count_body}})
        send({"jsonrpc":"2.0", "id":40, "method":"textDocument/references", "params":{"textDocument":{"uri":count_uri}, "position":position(count_body,"Card"), "context":{"includeDeclaration":False}}})
        count_result = response(40); assert isinstance(count_result.get("result"), list) and len(count_result["result"]) == 512, count_result
        count_body_513 = count_body.replace("".join("<Card />" for _ in range(512)), "".join("<Card />" for _ in range(513)))
        notification("textDocument/didChange", {"textDocument":{"uri":count_uri,"version":2}, "contentChanges":[{"text":count_body_513}]})
        send({"jsonrpc":"2.0", "id":42, "method":"textDocument/references", "params":{"textDocument":{"uri":count_uri}, "position":position(count_body_513,"Card"), "context":{"includeDeclaration":False}}})
        count_overflow = response(42); assert count_overflow.get("error", {}).get("code") == -32803, count_overflow
        # A long URI proves the byte budget independently of the location count.
        notification("textDocument/didOpen", {"textDocument":{"uri":long_uri,"languageId":"gsx","version":1,"text":long_body}})
        send({"jsonrpc":"2.0", "id":41, "method":"textDocument/references", "params":{"textDocument":{"uri":long_uri}, "position":position(long_body,"Card"), "context":{"includeDeclaration":False}}})
        long_overflow = response(41); assert long_overflow.get("error", {}).get("code") == -32803, long_overflow
        checks.append("reference location and 64 KiB response budgets fail explicitly")

        # The checked-in code-only example is also exercised, so the catalog's
        # source and the protocol proof cannot drift independently.
        authored = ROOT / "examples/tooling/lsp"
        authored_ref = authored / "References.gsx"
        authored_helper = authored / "helpers/helpers.goose"
        authored_invalid = authored / "Invalid.gsx"
        authored_correct = authored / "Correct.gsx"
        authored_ref_body = authored_ref.read_text()
        authored_uri, authored_helper_uri = authored_ref.as_uri(), authored_helper.as_uri()
        for item, language, version in ((authored_ref, "gsx", 1), (authored_invalid, "gsx", 1), (authored_correct, "gsx", 1)):
            notification("textDocument/didOpen", {"textDocument":{"uri":item.as_uri(),"languageId":language,"version":version,"text":item.read_text()}})
        authored_diags = {}
        while len(authored_diags) < 3:
            item = receive(process.stdout, process)
            if item.get("method") == "textDocument/publishDiagnostics":
                target = item["params"]["uri"]
                if target in {authored_ref.as_uri(), authored_invalid.as_uri(), authored_correct.as_uri()}:
                    authored_diags[target] = item["params"]["diagnostics"]
        assert authored_diags[authored_ref.as_uri()] == []
        assert authored_correct.as_uri() in authored_diags and authored_diags[authored_correct.as_uri()] == []
        assert authored_diags[authored_invalid.as_uri()] and authored_diags[authored_invalid.as_uri()][0]["code"] == "GSX001"
        authored_card = position(authored_ref_body, "Card", 0)
        send({"jsonrpc":"2.0", "id":50, "method":"textDocument/references", "params":{"textDocument":{"uri":authored_uri}, "position":authored_card, "context":{"includeDeclaration":False}}})
        authored_cards = response(50)
        assert authored_cards["result"] == [span(authored_uri, authored_ref_body, "Card", i) for i in (1, 2, 3)], authored_cards
        authored_adjust = position(authored_ref_body, "adjust", 0)
        send({"jsonrpc":"2.0", "id":51, "method":"textDocument/references", "params":{"textDocument":{"uri":authored_uri}, "position":authored_adjust, "context":{"includeDeclaration":False}}})
        authored_adjusts = response(51)
        assert authored_adjusts["result"] == [span(authored_uri, authored_ref_body, "adjust", 0), span(authored_uri, authored_ref_body, "adjust", 1)], authored_adjusts
        send({"jsonrpc":"2.0", "id":52, "method":"textDocument/references", "params":{"textDocument":{"uri":authored_invalid.as_uri()}, "position":position(authored_invalid.read_text(), "Missing"), "context":{"includeDeclaration":False}}})
        assert response(52)["result"] == [], "analysis diagnostics must not leak as reference results"
        checks.append("checked-in References example, Invalid diagnostic and Correct diagnostic are source-backed")
        send({"jsonrpc":"2.0", "id":99, "method":"shutdown"}); assert response(99).get("result") is None
        notification("exit", {}); assert process.wait(timeout=5) == 0
    finally:
        if process.poll() is None: process.kill(); process.wait()
    after = {path: path.read_bytes() for path in root.rglob("*") if path.is_file()}
    assert before == after, "LSP references emitted or modified workspace files"
    (OUTPUT / "report.json").write_text(json.dumps({"checks":checks}, indent=2) + "\n")
print("PASS native LSP references: declarations, overlays, cancellation and budget")

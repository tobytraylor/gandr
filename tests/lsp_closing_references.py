#!/usr/bin/env python3
"""B312 paired GSX closing-tag reference ranges (isolated focused proof)."""
from pathlib import Path
import json, os, select, subprocess, tempfile

ROOT = Path(__file__).resolve().parents[1]
TOOL = os.environ.get("GANDR_LSP_TEST_TOOL", str(ROOT / "build/gsxc"))

def frame(msg):
    raw = json.dumps(msg, ensure_ascii=False, separators=(",", ":")).encode()
    return f"Content-Length: {len(raw)}\r\n\r\n".encode() + raw

def pos(source, needle, occurrence=0):
    seen = 0
    for line, text in enumerate(source.splitlines()):
        start = 0
        while True:
            at = text.find(needle, start)
            if at < 0: break
            if seen == occurrence:
                return {"line": line, "character": len(text[:at].encode("utf-16-le")) // 2}
            seen += 1; start = at + 1
    raise AssertionError((needle, occurrence))

def span(uri, source, needle, occurrence=0):
    start = pos(source, needle, occurrence); end = dict(start)
    end["character"] += len(needle.encode("utf-16-le")) // 2
    return {"uri": uri, "range": {"start": start, "end": end}}

def recv(stream, proc):
    assert select.select([stream], [], [], 15)[0], f"timeout exit={proc.poll()}"
    headers = {}
    while True:
        line = stream.readline(); assert line
        if line in (b"\r\n", b"\n"): break
        key, value = line.decode().split(":", 1); headers[key.lower()] = value.strip()
    size = int(headers["content-length"]); body = b""
    while len(body) < size: body += stream.read(size - len(body))
    return json.loads(body)

with tempfile.TemporaryDirectory(prefix="gandr-closing-references ") as raw:
    root = Path(raw); main = root / "Main.gsx"; uri = main.as_uri()
    # CRLF and a non-BMP character keep the closing span conversion on the
    # same UTF-16/source-snapshot path as opening-tag references.
    source = (
        "// 🪿\r\n"
        "fn Card(children: Children) { return <p>{children}</p>; }\r\n"
        "fn Tile() { return <span>tile</span>; }\r\n"
        "fn App() { return <main>\r\n<Card>\r\n<p>x</p>\r\n</ Card >\r\n<Tile />\r\n<input />\r\n<><span /></>\r\n</main>; }\r\n"
    )
    main.write_bytes(source.encode())
    proc = subprocess.Popen([TOOL, "--lsp"], cwd=root, stdin=subprocess.PIPE,
                            stdout=subprocess.PIPE, stderr=subprocess.PIPE, bufsize=0)
    def send(msg): proc.stdin.write(frame(msg)); proc.stdin.flush()
    def response(ident):
        while True:
            item = recv(proc.stdout, proc)
            if item.get("id") == ident: return item
    try:
        send({"jsonrpc":"2.0", "id":1, "method":"initialize", "params":{"rootUri":root.as_uri(), "capabilities":{}}})
        assert response(1)["result"]["capabilities"]["referencesProvider"] is True
        send({"jsonrpc":"2.0", "method":"textDocument/didOpen", "params":{"textDocument":{"uri":uri,"languageId":"gsx","version":1,"text":source}}})
        while True:
            item = recv(proc.stdout, proc)
            if item.get("method") == "textDocument/publishDiagnostics" and item["params"]["uri"] == uri:
                assert item["params"]["diagnostics"] == [], item["params"]["diagnostics"]; break
        # Card occurrences: declaration 0, opening 1, closing 2.
        query = pos(source, "Card", 1)
        send({"jsonrpc":"2.0", "id":2, "method":"textDocument/references", "params":{"textDocument":{"uri":uri},"position":query,"context":{"includeDeclaration":False}}})
        got = response(2)["result"]
        expected = [span(uri, source, "Card", 1), span(uri, source, "Card", 2)]
        assert got == expected, got
        send({"jsonrpc":"2.0", "id":3, "method":"textDocument/references", "params":{"textDocument":{"uri":uri},"position":query,"context":{"includeDeclaration":True}}})
        assert response(3)["result"] == [span(uri, source, "Card", 0), *expected]
        closing_query = pos(source, "Card", 2)
        send({"jsonrpc":"2.0", "id":4, "method":"textDocument/references", "params":{"textDocument":{"uri":uri},"position":closing_query,"context":{"includeDeclaration":False}}})
        assert response(4)["result"] == expected
        shifted = "// overlay 🪿\r\n" + source
        send({"jsonrpc":"2.0", "method":"textDocument/didChange", "params":{"textDocument":{"uri":uri,"version":2},"contentChanges":[{"text":shifted}]}})
        shifted_closing = pos(shifted, "Card", 2)
        send({"jsonrpc":"2.0", "id":5, "method":"textDocument/references", "params":{"textDocument":{"uri":uri},"position":shifted_closing,"context":{"includeDeclaration":False}}})
        assert response(5)["result"] == [span(uri, shifted, "Card", 1), span(uri, shifted, "Card", 2)]
        send({"jsonrpc":"2.0", "method":"textDocument/didChange", "params":{"textDocument":{"uri":uri,"version":3},"contentChanges":[{"text":source}]}})
        # Self-closing, fragment, and intrinsic void tags have no closing-name
        # span and must not fabricate references.
        for ident, needle, occ in ((10, "input", 0), (11, "Tile", 1), (12, "span", 0)):
            send({"jsonrpc":"2.0", "id":ident, "method":"textDocument/references", "params":{"textDocument":{"uri":uri},"position":pos(source, needle, occ),"context":{"includeDeclaration":False}}})
            result = response(ident)["result"]
            if needle in ("input", "span"): assert result == []
            else: assert result == [span(uri, source, "Tile", 1)]
        send({"jsonrpc":"2.0", "id":99, "method":"shutdown"}); assert response(99).get("result") is None
        send({"jsonrpc":"2.0", "method":"exit"}); assert proc.wait(timeout=5) == 0
    finally:
        if proc.poll() is None: proc.kill(); proc.wait()
print("PASS paired closing-tag references with UTF-16/CRLF and self-closing/void negatives")

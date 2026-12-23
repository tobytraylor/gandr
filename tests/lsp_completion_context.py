#!/usr/bin/env python3
"""Compiler-owned GSX completion while the buffer is incomplete.

This deliberately talks to the framed LSP process instead of reproducing a
GSX parser in Python.  ``--command`` permits the same assertions against an
installed SDK compiler.
"""
import argparse, json, pathlib, select, subprocess, re

ROOT = pathlib.Path(__file__).resolve().parents[1]
parser = argparse.ArgumentParser()
parser.add_argument("--command", default=None, help="gsxc executable (default: build/gsxc)")
parser.add_argument("--output", default=None, help="scratch directory for the LSP process")
args = parser.parse_args()
command = pathlib.Path(args.command or (ROOT / "build/gsxc")).resolve()
scratch = pathlib.Path(args.output or (ROOT / "build/lsp-completion-context")).resolve()
scratch.mkdir(parents=True, exist_ok=True)

def conversation(body, line, character, on_type=False):
    uri = (scratch / "incomplete.gsx").as_uri()
    process = subprocess.Popen([str(command), "--lsp"], cwd=scratch,
                               stdin=subprocess.PIPE, stdout=subprocess.PIPE,
                               stderr=subprocess.PIPE, bufsize=0)
    def send(message):
        raw = json.dumps(message, ensure_ascii=False).encode()
        process.stdin.write(f"Content-Length: {len(raw)}\r\n\r\n".encode() + raw)
        process.stdin.flush()
    def receive():
        assert select.select([process.stdout], [], [], 8)[0], "LSP response timeout"
        headers = {}
        while True:
            line_bytes = process.stdout.readline()
            assert line_bytes, process.stderr.read().decode()
            if line_bytes in (b"\r\n", b"\n"):
                break
            key, value = line_bytes.decode().split(":", 1)
            headers[key.lower()] = value.strip()
        size = int(headers["content-length"])
        return json.loads(process.stdout.read(size))
    def response(identifier):
        while True:
            result = receive()
            if result.get("id") == identifier:
                return result
    try:
        send({"jsonrpc":"2.0", "id":1, "method":"initialize", "params":{}})
        assert response(1)["result"]["capabilities"]["positionEncoding"] == "utf-16"
        send({"jsonrpc":"2.0", "method":"textDocument/didOpen", "params":{
            "textDocument":{"uri":uri,"languageId":"gsx","version":1,"text":body}}})
        send({"jsonrpc":"2.0", "id":2, "method":"textDocument/onTypeFormatting" if on_type else "textDocument/completion", "params":{
            "textDocument":{"uri":uri}, "position":{"line":line,"character":character}, "ch":">", "options":{}}})
        result = response(2)
        send({"jsonrpc":"2.0", "id":3, "method":"shutdown"})
        assert response(3)["result"] is None
        send({"jsonrpc":"2.0", "method":"exit", "params":{}})
        assert process.wait(timeout=5) == 0
        return result["result"]
    finally:
        if process.poll() is None:
            process.kill(); process.wait()

def imported_overlay_props():
    main = scratch / "app.gsx"; card = scratch / "card.gsx"
    main_uri, card_uri = main.as_uri(), card.as_uri()
    process = subprocess.Popen([str(command), "--lsp"], cwd=scratch, stdin=subprocess.PIPE, stdout=subprocess.PIPE, stderr=subprocess.PIPE, bufsize=0)
    def send(message):
        raw = json.dumps(message).encode(); process.stdin.write(f"Content-Length: {len(raw)}\r\n\r\n".encode() + raw); process.stdin.flush()
    def receive():
        assert select.select([process.stdout], [], [], 8)[0], "LSP response timeout"
        headers = {}
        while True:
            line = process.stdout.readline(); assert line
            if line in (b"\r\n", b"\n"): break
            key, value = line.decode().split(":", 1); headers[key.lower()] = value.strip()
        return json.loads(process.stdout.read(int(headers["content-length"])))
    try:
        send({"jsonrpc":"2.0", "id":1, "method":"initialize", "params":{}})
        while receive().get("id") != 1: pass
        send({"jsonrpc":"2.0", "method":"textDocument/didOpen", "params":{"textDocument":{"uri":card_uri,"languageId":"gsx","version":1,"text":"fn Card(title: string) { return <p>{title}</p>; }"}}})
        send({"jsonrpc":"2.0", "method":"textDocument/didOpen", "params":{"textDocument":{"uri":main_uri,"languageId":"gsx","version":1,"text":"import.card;\nfn App() { return <Card ti"}}})
        send({"jsonrpc":"2.0", "id":2, "method":"textDocument/completion", "params":{"textDocument":{"uri":main_uri},"position":{"line":1,"character":len("fn App() { return <Card ti")}}})
        while True:
            result = receive()
            if result.get("id") == 2: break
        send({"jsonrpc":"2.0", "method":"textDocument/didChange", "params":{"textDocument":{"uri":card_uri,"version":2},"contentChanges":[{"text":"fn Card(enabled: bool) { return <p>{enabled}</p>; }"}]}})
        changed = "import.card;\nfn App() { return <Card en"
        send({"jsonrpc":"2.0", "method":"textDocument/didChange", "params":{"textDocument":{"uri":main_uri,"version":2},"contentChanges":[{"text":changed}]}})
        send({"jsonrpc":"2.0", "id":4, "method":"textDocument/completion", "params":{"textDocument":{"uri":main_uri},"position":{"line":1,"character":len(changed.splitlines()[1])}}})
        while True:
            updated = receive()
            if updated.get("id") == 4: break
        enabled = next(item for item in updated["result"]["items"] if item["label"] == "enabled")
        assert enabled.get("detail") == "bool" and "textEdit" in enabled, updated
        assert enabled["textEdit"]["range"]["end"]["character"] == enabled["textEdit"]["range"]["start"]["character"] + 2, updated
        assert not any(item["label"] == "title" for item in updated["result"]["items"]), updated
        send({"jsonrpc":"2.0", "id":3, "method":"shutdown"})
        while receive().get("id") != 3: pass
        send({"jsonrpc":"2.0", "method":"exit", "params":{}}); process.wait(timeout=5)
        return result["result"]
    finally:
        if process.poll() is None: process.kill(); process.wait()

checks = []
def apply_text_edit(source, edit):
    """Apply a UTF-16 LSP edit to the original source, without normalization."""
    def offset(position):
        lines = source.splitlines(keepends=True)
        assert 0 <= position["line"] < len(lines)
        line = lines[position["line"]].rstrip("\r\n")
        units = 0
        index = 0
        while index < len(line) and units < position["character"]:
            units += 2 if ord(line[index]) > 0xffff else 1
            index += 1
        assert units == position["character"], (position, line, units)
        return sum(len(part) for part in lines[:position["line"]]) + index
    start = offset(edit["range"]["start"])
    end = offset(edit["range"]["end"])
    return source[:start] + edit["newText"] + source[end:]

body = "fn Card(title: string) { return <p>{title}</p>; }\nfn App() { return <Ca"
result = conversation(body, 1, len(body.splitlines()[1]))
assert any(item["label"] == "Card" and item["kind"] == 7 for item in result["items"]), result
checks.append("local component completion filters an incomplete opening tag")

body = "fn Card(title: string) { return <p>{title}</p>; }\nfn App() { return <Card ti"
result = conversation(body, 1, len(body.splitlines()[1]))
assert any(item["label"] == "title" for item in result["items"]), result
checks.append("component props come from normal compiler-parsed declarations")

# Explicit ranges replace the typed prefix in the original buffer.  Keep CRLF
# and a non-BMP character in the line so this verifies the negotiated UTF-16
# coordinates rather than relying on Python's code-point indexing.
body = 'fn Card(title: string) { return <p>{title}</p>; }\r\nfn App() { let 🦢 = "x"; return <Card ti'
line = body.splitlines()[1]
result = conversation(body, 1, len(line.encode("utf-16-le")) // 2)
title = next(item for item in result["items"] if item["label"] == "title")
assert "textEdit" in title and title["textEdit"]["newText"] == "title", result
assert apply_text_edit(body, title["textEdit"]) == body.replace("<Card ti", "<Card title")
checks.append("component attribute completion supplies an applying UTF-16 replacement edit")

body = 'fn Card() { return <p>card</p>; }\nfn App() { let 🦢 = "x"; return <Ca'
line = body.splitlines()[1]
result = conversation(body, 1, len(line.encode("utf-16-le")) // 2)
card = next(item for item in result["items"] if item["label"] == "Card")
assert apply_text_edit(body, card["textEdit"]) == body.replace("<Ca", "<Card")
checks.append("opening-tag completion replaces the middle-word prefix after non-BMP text")

body = 'fn Card() { return <p>card</p>; }\nfn App() { return <Ca' + 'rd>; }'
result = conversation(body, 1, len('fn App() { return <Ca'.encode('utf-16-le')) // 2)
card = next(item for item in result["items"] if item["label"] == "Card")
assert apply_text_edit(body, card["textEdit"]) == body
assert card["textEdit"]["range"]["end"]["character"] == card["textEdit"]["range"]["start"]["character"] + 4
checks.append("opening-tag completion replaces a middle token without duplicating its suffix")

body = 'fn Card(title: string) { return <p>{title}</p>; }\nfn App() { return <Card ti' + 'tle="x" />; }'
result = conversation(body, 1, len('fn App() { return <Card ti'.encode('utf-16-le')) // 2)
title = next(item for item in result["items"] if item["label"] == "title")
assert apply_text_edit(body, title["textEdit"]) == body
assert 'title="x"' in apply_text_edit(body, title["textEdit"])
checks.append("attribute completion replaces only a middle token and leaves its value untouched")

body = 'fn App() { return <div></di' + 'v>; }'
result = conversation(body, 0, len('fn App() { return <div></di'.encode('utf-16-le')) // 2)
div = next(item for item in result["items"] if item["label"] == "div")
assert apply_text_edit(body, div["textEdit"]) == body
checks.append("closing-tag completion replaces a middle token before the delimiter")

result = imported_overlay_props()
assert any(item["label"] == "title" and item.get("detail") == "string" for item in result["items"]), result
checks.append("incomplete imported component props use an unsaved overlay and compiler type metadata")

body = "fn App() { return <div></d"
result = conversation(body, 0, len(body))
assert any(item["label"] == "caption" for item in result["items"]) is False
assert any(item["label"] == "div" for item in result["items"]), result
checks.append("closing tags use the same intrinsic tag policy")

body = "fn App() { return <div>ready</div>; }"
result = conversation(body, 0, body.index(">") + 1, on_type=True)
assert result and result[0]["newText"] == "</div>", result
checks.append("on-type formatting inserts a nearest non-void closing tag")
assert conversation("fn App() { return <input>; }", 0, len("fn App() { return <input>"), on_type=True) == [], "void elements must not receive closing edits"
fragment_edit = conversation("fn App() { return <>ready</>; }", 0, len("fn App() { return <>") , on_type=True); assert fragment_edit[0]["newText"] == "</>", fragment_edit
checks.append("on-type formatting skips void elements and closes fragments")

body = "fn Card() { return <p>ok</p>; }\nfn App() { return <"
result = conversation(body, 1, len(body.splitlines()[1]))
labels = {item["label"] for item in result["items"]}
assert {"div", "button", "Card"}.issubset(labels), result
checks.append("incomplete tag context offers intrinsic and projected component names")

body = "fn Card(title: string) { return <p>{title}</p>; }\nfn App() { let text = \"hello\"; return <p>{text}</p>; }"
result = conversation(body, 1, len(body.splitlines()[1]))
assert not any(item["label"] == "div" for item in result["items"]), result
checks.append("ordinary text outside an opening tag does not emit intrinsic tag candidates")

def at_end(body, on_type=False):
    tail = body.rsplit("\n", 1)[-1]
    return conversation(body, body.count("\n"), len(tail.encode("utf-16-le")) // 2, on_type)

result = at_end('fn App() { return <input va')
assert {item['label'] for item in result['items']} == {'value'}, result
result = at_end('fn Card(title: string, enabled: bool) { return <p>{title}</p>; }\nfn App() { return <Card title="x" ')
assert {item['label'] for item in result['items']} == {'enabled'}, result
assert result['items'][0]['detail'] == 'bool' and 'Required' in result['items'][0]['documentation'], result
checks.append('prefix filtering and supplied-prop suppression keep the completion list relevant')

result = at_end('fn App() { return <form on')
assert {item['label'] for item in result['items']} == {'onClick', 'onSubmit'}, result
result = at_end('fn App() { return <div on')
assert {item['label'] for item in result['items']} == {'onClick'}, result
checks.append('event suggestions follow the current element rather than inventing unsupported handlers')

result = at_end('fn App() { return <Lo')
assert {item['label'] for item in result['items']} == {'Loading'}, result
result = at_end('fn App() { return <Show wh')
assert {item['label'] for item in result['items']} == {'when'}, result
checks.append('supported built-in GSX tags and their parameters are offered')

for body in ['fn App() { // <', 'fn App() { let text = "<', 'fn App() { return <p>{item <']:
    assert at_end(body)['items'] == [], body
checks.append('comments, strings and comparison expressions do not receive tag candidates')

result = at_end('fn App() { let text = "🦢"; return <di')
assert {item['label'] for item in result['items']} == {'div'}, result
result = at_end('fn App() { return <main>\n  <section></s')
assert {item['label'] for item in result['items']} == {'section'}, result
checks.append('UTF-16 cursor coordinates and multiline nearest-closing context work together')

assert at_end('fn App() { return <main>', True)[0]['newText'] == '</main>'
assert at_end('fn App() { return <><input>', True) == []
assert at_end('fn App() { return <main><Card />', True) == []
body = 'fn App() { return <p>  </p>; }'
assert conversation(body, 0, body.index('>') + 1, on_type=True) == []
checks.append('actual unmatched openings close while void/self-closing/existing closures stay unchanged')

# Metadata follows the compiler policy; completion is not a second HTML engine.
lower = (ROOT / 'packages/compiler/lower.goose').read_text()
lsp = (ROOT / 'packages/compiler/lsp.goose').read_text()
def string_table(text, name):
    body = text.split('fn ' + name + '(', 1)[1].split('\nfn ', 1)[0]
    array = re.search(r'for \w+ in \[(.*?)\]', body, re.S).group(1)
    return set(re.findall(r'"([^"\n]+)"', array))
assert string_table(lower, 'allowed_tag') == string_table(lsp, 'completion_intrinsic')
assert string_table(lower, 'allowed_attr') == string_table(lsp, 'completion_attrs')
checks.append('intrinsic completion metadata matches the supported compiler tag and attribute policy')

(scratch / "report.json").write_text(json.dumps({"checks":checks,"fullSuiteRun":False,"listenersStarted":False}, indent=2) + "\n")
print(len(checks), "LSP completion-context checks passed")

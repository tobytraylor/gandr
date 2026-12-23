#!/usr/bin/env python3
"""Focused JSON-RPC cancellation/queue proof for the native compiler LSP."""
import json, os, pathlib, select, subprocess

ROOT = pathlib.Path(__file__).resolve().parents[1]
OUT = pathlib.Path(os.environ.get("GANDR_LSP_TEST_OUTPUT", str(ROOT / "build/lsp-cancellation")))
OUT.mkdir(parents=True, exist_ok=True)
TOOL = os.environ.get("GANDR_LSP_TEST_TOOL", str(ROOT / "build/gsxc"))
ERROR_LOG = (OUT / "stderr.log").open("wb")
process = subprocess.Popen([TOOL, "--lsp"], cwd=OUT,
                           stdin=subprocess.PIPE, stdout=subprocess.PIPE,
                           stderr=ERROR_LOG, bufsize=0)

def failure_context():
    ERROR_LOG.flush()
    return f"LSP exited={process.poll()} stderr={ERROR_LOG.name}"

def frame(message):
    raw = json.dumps(message, ensure_ascii=False, separators=(",", ":")).encode()
    return f"Content-Length: {len(raw)}\r\n\r\n".encode() + raw

def send(message):
    process.stdin.write(frame(message)); process.stdin.flush()

def send_many(messages):
    process.stdin.write(b"".join(frame(message) for message in messages)); process.stdin.flush()

def receive():
    assert select.select([process.stdout], [], [], 8)[0], failure_context()
    headers = {}
    while True:
        line = process.stdout.readline(); assert line, failure_context()
        if line in (b"\r\n", b"\n"): break
        key, value = line.decode().split(":", 1); headers[key.lower()] = value.strip()
    return json.loads(process.stdout.read(int(headers["content-length"])))

def response(identifier):
    while True:
        item = receive()
        if item.get("id") == identifier: return item

try:
    send({"jsonrpc":"2.0", "id":1, "method":"initialize", "params":{}})
    assert response(1)["result"]["capabilities"]["positionEncoding"] == "utf-16"
    uri = (OUT / "Cancel.gsx").as_uri()
    body = "fn App() { return <p>cancel</p>; }\n"
    send({"jsonrpc":"2.0", "method":"textDocument/didOpen", "params":{"textDocument":{"uri":uri,"languageId":"gsx","version":1,"text":body}}})
    while receive().get("method") != "textDocument/publishDiagnostics": pass
    position = {"line":0,"character":body.index("<") + 1}
    send_many([
        {"jsonrpc":"2.0", "id":41, "method":"textDocument/completion", "params":{"textDocument":{"uri":uri},"position":position}},
        {"jsonrpc":"2.0", "method":"$/cancelRequest", "params":{"id":41}},
    ])
    canceled = response(41)
    assert canceled.get("error", {}).get("code") == -32800, canceled

    # A queued request can be cancelled before it starts; later work survives.
    send_many([
        {"jsonrpc":"2.0", "id":45, "method":"textDocument/completion", "params":{"textDocument":{"uri":uri},"position":position}},
        {"jsonrpc":"2.0", "id":46, "method":"textDocument/hover", "params":{"textDocument":{"uri":uri},"position":{"line":0,"character":3}}},
        {"jsonrpc":"2.0", "method":"$/cancelRequest", "params":{"id":46}},
        {"jsonrpc":"2.0", "method":"$/cancelRequest", "params":{"id":45}},
    ])
    queued_first = response(45)
    queued_second = response(46)
    assert queued_first["error"]["code"] == -32800
    assert queued_second["error"]["code"] == -32800
    send({"jsonrpc":"2.0", "id":47, "method":"textDocument/completion", "params":{"textDocument":{"uri":uri},"position":position}})
    assert "result" in response(47)

    # A non-cancel request arriving before a matching cancel is deferred and
    # remains available after the active request is aborted.
    send_many([
        {"jsonrpc":"2.0", "id":42, "method":"textDocument/completion", "params":{"textDocument":{"uri":uri},"position":position}},
        {"jsonrpc":"2.0", "id":43, "method":"textDocument/hover", "params":{"textDocument":{"uri":uri},"position":{"line":0,"character":3}}},
        {"jsonrpc":"2.0", "method":"$/cancelRequest", "params":{"id":42}},
    ])
    canceled = response(42); assert canceled["error"]["code"] == -32800, canceled
    hover = response(43); assert hover["result"] is not None, hover

    # Unknown cancellation IDs are deferred but do not abort the active work.
    send_many([
        {"jsonrpc":"2.0", "id":44, "method":"textDocument/completion", "params":{"textDocument":{"uri":uri},"position":position}},
        {"jsonrpc":"2.0", "method":"$/cancelRequest", "params":{"id":999}},
    ])
    completed = response(44); assert "result" in completed, completed

    # Pre-request cancellation and ID reuse do not poison a future request.
    send({"jsonrpc":"2.0", "method":"$/cancelRequest", "params":{"id":48}})
    send({"jsonrpc":"2.0", "id":48, "method":"textDocument/completion", "params":{"textDocument":{"uri":uri},"position":position}})
    assert "result" in response(48)
    send_many([
        {"jsonrpc":"2.0", "id":49, "method":"textDocument/completion", "params":{"textDocument":{"uri":uri},"position":position}},
        {"jsonrpc":"2.0", "method":"$/cancelRequest", "params":{"id":49}},
    ])
    assert response(49)["error"]["code"] == -32800
    send({"jsonrpc":"2.0", "id":49, "method":"textDocument/completion", "params":{"textDocument":{"uri":uri},"position":position}})
    assert "result" in response(49)

    # IDs are compared by JSON type and preserve Unicode string values.
    unicode_id = "取消-π"
    send_many([
        {"jsonrpc":"2.0", "id":unicode_id, "method":"textDocument/completion", "params":{"textDocument":{"uri":uri},"position":position}},
        {"jsonrpc":"2.0", "method":"$/cancelRequest", "params":{"id":unicode_id}},
    ])
    unicode_cancel = response(unicode_id); assert unicode_cancel["error"]["code"] == -32800, unicode_cancel

    # Numeric and string IDs with the same printed digits are distinct.
    send_many([
        {"jsonrpc":"2.0", "id":61, "method":"textDocument/completion", "params":{"textDocument":{"uri":uri},"position":position}},
        {"jsonrpc":"2.0", "method":"$/cancelRequest", "params":{"id":"61"}},
    ])
    typed = response(61); assert "result" in typed, typed

    # Missing, null and structured IDs never cancel an active request.
    send_many([
        {"jsonrpc":"2.0", "id":62, "method":"textDocument/completion", "params":{"textDocument":{"uri":uri},"position":position}},
        {"jsonrpc":"2.0", "method":"$/cancelRequest", "params":{}},
        {"jsonrpc":"2.0", "method":"$/cancelRequest", "params":{"id":None}},
        {"jsonrpc":"2.0", "method":"$/cancelRequest", "params":{"id":{"n":62}}},
    ])
    invalid_ids = response(62); assert "result" in invalid_ids, invalid_ids

    # Formatting can be cancelled and a later formatting request still runs.
    formatting = {"textDocument":{"uri":uri},"options":{"tabSize":2,"insertSpaces":True}}
    send_many([
        {"jsonrpc":"2.0", "id":63, "method":"textDocument/formatting", "params":formatting},
        {"jsonrpc":"2.0", "method":"$/cancelRequest", "params":{"id":63}},
    ])
    formatted_cancel = response(63); assert formatted_cancel["error"]["code"] == -32800, formatted_cancel
    send({"jsonrpc":"2.0", "id":64, "method":"textDocument/formatting", "params":formatting})
    formatted = response(64); assert formatted.get("result") and isinstance(formatted["result"], list), formatted
    assert "<p>cancel</p>" in formatted["result"][0]["newText"], formatted
    send_many([
        {"jsonrpc":"2.0", "id":65, "method":"textDocument/formatting", "params":formatting},
        {"jsonrpc":"2.0", "id":66, "method":"textDocument/formatting", "params":formatting},
        {"jsonrpc":"2.0", "method":"$/cancelRequest", "params":{"id":66}},
        {"jsonrpc":"2.0", "method":"$/cancelRequest", "params":{"id":65}},
    ])
    assert response(65)["error"]["code"] == -32800
    assert response(66)["error"]["code"] == -32800
    send({"jsonrpc":"2.0", "id":67, "method":"textDocument/formatting", "params":formatting})
    assert isinstance(response(67).get("result"), list)
    # Formatter cancellation and a queued semantic request share one write;
    # the formatter must not consume the queued hover frame as worker input.
    send_many([
        {"jsonrpc":"2.0", "id":68, "method":"textDocument/formatting", "params":formatting},
        {"jsonrpc":"2.0", "id":69, "method":"textDocument/hover", "params":{"textDocument":{"uri":uri},"position":{"line":0,"character":3}}},
        {"jsonrpc":"2.0", "method":"$/cancelRequest", "params":{"id":68}},
    ])
    assert response(68)["error"]["code"] == -32800
    queued_hover = response(69); assert queued_hover.get("result", {}).get("contents"), queued_hover
    send({"jsonrpc":"2.0", "id":70, "method":"textDocument/formatting", "params":formatting})
    later_format = response(70); assert later_format.get("result") and later_format["result"][0].get("newText"), later_format

    # Successful formatting with a queued frame proves the formatter worker
    # cannot consume inherited protocol read-ahead while polling its peer.
    send_many([
        {"jsonrpc":"2.0", "id":72, "method":"textDocument/formatting", "params":formatting},
        {"jsonrpc":"2.0", "id":73, "method":"textDocument/hover", "params":{"textDocument":{"uri":uri},"position":{"line":0,"character":3}}},
    ])
    successful_format = response(72); assert successful_format.get("result") and "<p>cancel</p>" in successful_format["result"][0].get("newText", ""), successful_format
    successful_hover = response(73); assert successful_hover.get("result", {}).get("contents"), successful_hover

    # Metadata IDs are bounded by the existing frame, not an arbitrary 512B
    # truncation. This exercises a queued 600-byte Unicode ID.
    long_id = "π" * 300
    send_many([
        {"jsonrpc":"2.0", "id":71, "method":"textDocument/completion", "params":{"textDocument":{"uri":uri},"position":position}},
        {"jsonrpc":"2.0", "id":long_id, "method":"textDocument/hover", "params":{"textDocument":{"uri":uri},"position":{"line":0,"character":3}}},
        {"jsonrpc":"2.0", "method":"$/cancelRequest", "params":{"id":long_id}},
        {"jsonrpc":"2.0", "method":"$/cancelRequest", "params":{"id":71}},
    ])
    assert response(71)["error"]["code"] == -32800
    assert response(long_id)["error"]["code"] == -32800

    send({"jsonrpc":"2.0", "id":99, "method":"shutdown"}); assert response(99)["result"] is None
    send({"jsonrpc":"2.0", "method":"exit"}); assert process.wait(timeout=5) == 0
finally:
    if process.poll() is None:
        process.kill(); process.wait()
    ERROR_LOG.close()

def invalid_frame(raw):
    child = subprocess.Popen([TOOL, "--lsp"], cwd=OUT,
                             stdin=subprocess.PIPE, stdout=subprocess.PIPE,
                             stderr=subprocess.PIPE)
    child.stdin.write(raw); child.stdin.close()
    assert child.wait(timeout=5) == 2, child.stderr.read().decode()

invalid_frame(b"Content-Length: nope\r\n\r\n")
invalid_frame(b"Content-Length: 1048577\r\n\r\n")
invalid_frame(b"Content-Length: 4\r\n\r\n{}")

def overflow_probe():
    child = subprocess.Popen([TOOL, "--lsp"], cwd=OUT, stdin=subprocess.PIPE,
                             stdout=subprocess.PIPE, stderr=subprocess.PIPE)
    try:
        def write(message): child.stdin.write(frame(message)); child.stdin.flush()
        write({"jsonrpc":"2.0", "id":1, "method":"initialize", "params":{}})
        # Consume initialize without a second protocol helper.
        ready = select.select([child.stdout], [], [], 8)[0]; assert ready
        headers = {}
        while True:
            line = child.stdout.readline(); assert line
            if line == b"\r\n": break
            key, value = line.decode().split(":", 1); headers[key.lower()] = value.strip()
        child.stdout.read(int(headers["content-length"]))
        write({"jsonrpc":"2.0", "method":"textDocument/didOpen", "params":{"textDocument":{"uri":uri,"languageId":"gsx","version":1,"text":body}}})
        # The first request owns the worker; the next 17 complete frames exceed the
        # explicit deferred FIFO and must terminate the endpoint after cleanup.
        burst = [{"jsonrpc":"2.0", "id":70, "method":"textDocument/completion", "params":{"textDocument":{"uri":uri},"position":position}}]
        burst.extend({"jsonrpc":"2.0", "id":100 + i, "method":"textDocument/hover", "params":{"textDocument":{"uri":uri},"position":{"line":0,"character":3}}} for i in range(17))
        child.stdin.write(b"".join(frame(item) for item in burst)); child.stdin.flush(); child.stdin.close()
        assert child.wait(timeout=8) == 2
        assert "LSP deferred-input queue overflow" in child.stderr.read().decode()
    finally:
        if child.poll() is None:
            child.kill(); child.wait()

overflow_probe()
(OUT / "report.json").write_text(json.dumps({"checks":21,"fullSuiteRun":False,"listenersStarted":False,"overflowFatal":True,"queuedCancellation":True,"largeUnicodeId":True,"successfulFormatterQueue":True}, indent=2) + "\n")
print("21 LSP cancellation/queue/framing checks passed")

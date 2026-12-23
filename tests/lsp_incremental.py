#!/usr/bin/env python3
"""Native stdio proof for bounded UTF-16 incremental GSX edits."""
from pathlib import Path
import json, os, select, subprocess, tempfile

ROOT = Path(__file__).resolve().parents[1]
OUT = Path(os.environ.get("GANDR_LSP_TEST_OUTPUT", str(ROOT / "build" / "lsp-incremental"))).resolve()
OUT.mkdir(parents=True, exist_ok=True)
BIN = Path(os.environ.get("GANDR_LSP_TEST_TOOL", str(ROOT / "build" / "gsxc"))).resolve()
if not os.environ.get("GANDR_LSP_TEST_TOOL"):
    subprocess.run([str(ROOT / "scripts" / "gsxc"), "--help"], cwd=ROOT, check=True, stdout=subprocess.DEVNULL)

def frame(message):
    body = json.dumps(message, ensure_ascii=False, separators=(",", ":")).encode()
    return f"Content-Length: {len(body)}\r\n\r\n".encode() + body

def utf16(text):
    return len(text.encode("utf-16-le")) // 2

def main():
    source = "fn App() {\r\n  return <p>🦢 old</p>;\r\n}\r\n"
    uri = (OUT / "incremental.gsx").as_uri()
    with tempfile.TemporaryDirectory(prefix="gandr-lsp-incremental-") as temp:
        shared_path = Path(temp) / "card.gsx"
        shared_path.write_text("fn Card() { return <p>disk</p>; }\n")
        log = Path(temp) / "stderr.log"
        with log.open("wb") as stderr:
            process = subprocess.Popen([str(BIN), "--lsp", "--include", "card.gsx"], cwd=temp, stdin=subprocess.PIPE,
                                       stdout=subprocess.PIPE, stderr=stderr, bufsize=0)
            def send(message):
                process.stdin.write(frame(message)); process.stdin.flush()
            def receive():
                ready = select.select([process.stdout], [], [], 8)[0]
                assert ready, "LSP response timeout"
                headers = {}
                while True:
                    line = process.stdout.readline()
                    assert line, "LSP exited unexpectedly"
                    if line in (b"\r\n", b"\n"):
                        break
                    key, value = line.decode().split(":", 1)
                    headers[key.lower()] = value.strip()
                size = int(headers["content-length"])
                payload = b""
                while len(payload) < size:
                    payload += process.stdout.read(size - len(payload))
                return json.loads(payload)
            def notify(method, params):
                send({"jsonrpc": "2.0", "method": method, "params": params})
            def diagnostics_for(target_uri=uri):
                while True:
                    result = receive()
                    if result.get("method") == "textDocument/publishDiagnostics" and result["params"]["uri"] == target_uri:
                        return result["params"]
            diagnostics = diagnostics_for
            try:
                send({"jsonrpc": "2.0", "id": 1, "method": "initialize", "params": {}})
                initialized = receive()
                assert initialized["result"]["capabilities"]["textDocumentSync"]["change"] == 2
                notify("initialized", {})
                notify("textDocument/didOpen", {"textDocument": {"uri": uri, "version": 1, "text": source}})
                assert diagnostics()["diagnostics"] == []

                # Replace a non-BMP-adjacent token on a CRLF line.  The edit
                # position is UTF-16, not a byte or Unicode-codepoint offset.
                line = source.splitlines()[1]
                prefix = "  return <p>🦢 "
                start = {"line": 1, "character": utf16(prefix)}
                end = {"line": 1, "character": utf16(prefix + "old")}
                # The replacement is a component tag, so the compiler must
                # report the same unknown-component diagnostic as a full edit.
                notify("textDocument/didChange", {"textDocument": {"uri": uri, "version": 2},
                    "contentChanges": [{"range": {"start": start, "end": end}, "text": "<Missing />"}]})
                report = diagnostics()
                assert report["version"] == 2 and report["diagnostics"] and report["diagnostics"][0]["code"] == "GSX001", report
                assert "Missing" in report["diagnostics"][0]["message"]

                # Multiple ranged edits are applied in order against the
                # intermediate source, not against the original full buffer.
                missing_prefix = "  return <p>🦢 <Missing />"
                replace_start = {"line": 1, "character": utf16("  return <p>🦢 ")}
                replace_end = {"line": 1, "character": utf16(missing_prefix)}
                notify("textDocument/didChange", {"textDocument": {"uri": uri, "version": 3},
                    "contentChanges": [
                        {"range": {"start": replace_start, "end": replace_end}, "text": "<span>ok</span>"},
                        {"range": {"start": {"line": 1, "character": utf16("  return ")},
                                   "end": {"line": 1, "character": utf16("  return <p>🦢 <span>ok</span></p>")}},
                         "text": "<div>🦢 <span>ok</span></div>"},
                    ]})
                assert diagnostics()["diagnostics"] == []

                # A split-surrogate edit is rejected atomically; the following
                # valid range still applies to the unchanged version-3 source.
                notify("textDocument/didChange", {"textDocument": {"uri": uri, "version": 4},
                    "contentChanges": [{"range": {"start": {"line": 1, "character": utf16("  return <div>") + 1},
                                                   "end": {"line": 1, "character": utf16("  return <div>") + 1}}, "text": "<Missing />"}]})
                valid_start = {"line": 1, "character": utf16("  return <div>🦢 <span>")}
                valid_end = {"line": 1, "character": utf16("  return <div>🦢 <span>ok")}
                notify("textDocument/didChange", {"textDocument": {"uri": uri, "version": 5},
                    "contentChanges": [{"range": {"start": valid_start, "end": valid_end}, "text": "yes"}]})
                assert diagnostics()["diagnostics"] == []

                # An end position beyond the document is also atomic.
                notify("textDocument/didChange", {"textDocument": {"uri": uri, "version": 6},
                    "contentChanges": [{"range": {"start": {"line": 1, "character": utf16("  return <div>🦢 <span>yes")},
                                                   "end": {"line": 99, "character": 0}}, "text": "<Missing />"}]})
                valid_start = {"line": 1, "character": utf16("  return <div>🦢 <span>")}
                valid_end = {"line": 1, "character": utf16("  return <div>🦢 <span>yes")}
                notify("textDocument/didChange", {"textDocument": {"uri": uri, "version": 7},
                    "contentChanges": [{"range": {"start": valid_start, "end": valid_end}, "text": "yep"}]})
                assert diagnostics()["diagnostics"] == []

                # Legacy clients may still send one full-document replacement.
                full_invalid = "fn App() { return <Missing />; }\r\n"
                notify("textDocument/didChange", {"textDocument": {"uri": uri, "version": 8},
                    "contentChanges": [{"text": full_invalid}]})
                assert diagnostics()["diagnostics"]
                notify("textDocument/didChange", {"textDocument": {"uri": uri, "version": 9},
                    "contentChanges": [{"text": source}]})
                assert diagnostics()["diagnostics"] == []

                # Full and ranged events may be mixed; each range sees the
                # source produced by the preceding event in the same array.
                mixed = "fn App() {\r\n  return <p>old</p>;\r\n}\r\n"
                notify("textDocument/didChange", {"textDocument": {"uri": uri, "version": 10},
                    "contentChanges": [
                        {"text": mixed},
                        {"range": {"start": {"line": 1, "character": utf16("  return <p>")},
                                   "end": {"line": 1, "character": utf16("  return <p>old")}}, "text": "<Missing />"},
                    ]})
                assert diagnostics()["diagnostics"]
                notify("textDocument/didChange", {"textDocument": {"uri": uri, "version": 11},
                    "contentChanges": [{"text": source}]})
                assert diagnostics()["diagnostics"] == []

                # An invalid second edit rolls back the first edit too; the
                # same client version can then be repaired from the old body.
                notify("textDocument/didChange", {"textDocument": {"uri": uri, "version": 12},
                    "contentChanges": [
                        {"range": {"start": {"line": 1, "character": utf16("  return <p>🦢 ")},
                                   "end": {"line": 1, "character": utf16("  return <p>🦢 old")}}, "text": "new"},
                        {"range": {"start": {"line": 99, "character": 0}, "end": {"line": 99, "character": 0}}, "text": "x"},
                    ]})
                notify("textDocument/didChange", {"textDocument": {"uri": uri, "version": 12},
                    "contentChanges": [{"text": source}]})
                assert diagnostics()["diagnostics"] == []

                # A trailing empty CRLF line is an addressable insertion point.
                notify("textDocument/didChange", {"textDocument": {"uri": uri, "version": 13},
                    "contentChanges": [{"range": {"start": {"line": 3, "character": 0}, "end": {"line": 3, "character": 0}}, "text": "// tail\r\n"}]})
                assert diagnostics()["diagnostics"] == []

                bare_cr = "fn App() {\r  return <p>old</p>;\r}\r"
                notify("textDocument/didChange", {"textDocument": {"uri": uri, "version": 14},
                    "contentChanges": [{"text": bare_cr}]})
                assert diagnostics()["diagnostics"] == []
                notify("textDocument/didChange", {"textDocument": {"uri": uri, "version": 15},
                    "contentChanges": [{"range": {"start": {"line": 1, "character": utf16("  return <p>")},
                                                   "end": {"line": 1, "character": utf16("  return <p>old")}}, "text": "new"}]})
                assert diagnostics()["diagnostics"] == []

                # An imported overlay rechecks its open consuming root after a
                # ranged edit, without writing either authored file.
                consumer_path = Path(temp) / "consumer.gsx"
                consumer_uri = consumer_path.as_uri(); shared_uri = shared_path.as_uri()
                consumer_text = "import.card;\nfn App() { return <Card />; }\n"
                consumer_path.write_text(consumer_text)
                notify("textDocument/didOpen", {"textDocument": {"uri": consumer_uri, "version": 1, "text": consumer_text}})
                assert diagnostics_for(consumer_uri)["diagnostics"] == []
                invalid_shared = "fn Card() { return <Missing />; }\n"
                notify("textDocument/didOpen", {"textDocument": {"uri": shared_uri, "version": 1, "text": invalid_shared}})
                assert diagnostics_for(consumer_uri)["diagnostics"]
                assert diagnostics_for(shared_uri)["diagnostics"]
                shared_prefix = "fn Card() { return "
                shared_end = shared_prefix + "<Missing />"
                notify("textDocument/didChange", {"textDocument": {"uri": shared_uri, "version": 2},
                    "contentChanges": [{"range": {"start": {"line": 0, "character": utf16(shared_prefix)},
                                                   "end": {"line": 0, "character": utf16(shared_end)}}, "text": "<p>overlay</p>"}]})
                assert diagnostics_for(consumer_uri)["diagnostics"] == []
                assert diagnostics_for(shared_uri)["diagnostics"] == []

                # A stale full edit cannot replace the valid version-9 source.
                notify("textDocument/didChange", {"textDocument": {"uri": uri, "version": 8},
                    "contentChanges": [{"text": "fn App() { return <Missing />; }"}]})
                send({"jsonrpc": "2.0", "id": 2, "method": "textDocument/completion",
                      "params": {"textDocument": {"uri": uri}, "position": {"line": 1, "character": 2}}})
                assert receive()["id"] == 2
                send({"jsonrpc": "2.0", "id": 3, "method": "shutdown"})
                assert receive()["result"] is None
                notify("exit", {})
                assert process.wait(timeout=5) == 0
            finally:
                if process.poll() is None:
                    process.kill(); process.wait()
    print("incremental LSP checks passed")

if __name__ == "__main__":
    main()

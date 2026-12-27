#!/usr/bin/env python3
"""Verify LSP provenance retains CLI diagnostic context and included-file locations."""
from pathlib import Path
import json
import os
import select
import subprocess
import tempfile

ROOT = Path(__file__).resolve().parents[1]
subprocess.run([str(ROOT / "scripts/gsxc"), "--help"], cwd=ROOT, check=True, stdout=subprocess.DEVNULL)


def send(stream, message):
    body = json.dumps(message, ensure_ascii=False).encode("utf-8")
    stream.write(f"Content-Length: {len(body)}\r\n\r\n".encode() + body)
    stream.flush()


def receive(process):
    assert select.select([process.stdout], [], [], 10)[0], "LSP response timeout"
    headers = {}
    while True:
        line = process.stdout.readline()
        assert line, "LSP exited unexpectedly"
        if line in (b"\r\n", b"\n"):
            break
        key, value = line.decode().split(":", 1)
        headers[key.lower()] = value.strip()
    size = int(headers["content-length"])
    return json.loads(process.stdout.read(size))


def wait_diagnostics(process, uri):
    while True:
        message = receive(process)
        if message.get("method") == "textDocument/publishDiagnostics" and message["params"]["uri"] == uri:
            return message["params"]


with tempfile.TemporaryDirectory(prefix="gandr-lsp-provenance-") as raw:
    out = Path(raw)
    main = out / "main.gsx"
    shared = out / "shared space.gsx"
    main.write_text("fn App() { return (<Child />); }\n", encoding="utf-8")
    shared.write_bytes('\r\n'.join([
        "// included source",
        'fn Child() { let x = "🦢"; return (<Missing />); }',
        "",
    ]).encode("utf-8"))
    main_uri = main.as_uri()
    shared_uri = shared.as_uri()
    env = dict(os.environ, GANDR_PROJECT_ROOT=str(ROOT))

    cli = subprocess.run(
        [str(ROOT / "build/gsxc"), str(main), "--include", str(shared), "--diagnostics", "json", "--out", str(out / "cli")],
        cwd=ROOT, env=env, text=True, capture_output=True, check=False,
    )
    assert cli.returncode == 1 and cli.stderr == "", cli
    cli_record = json.loads(cli.stdout)
    assert cli_record["code"] == "GSX001"
    assert cli_record["location"]["file"] == str(shared)
    assert cli_record["help"] == {"path": "docs/diagnostics/GSX001.md"}
    assert cli_record["location"]["line"] == 2
    assert cli_record["excerpt"]["caretColumn"] == 36

    process = subprocess.Popen(
        [str(ROOT / "build/gsxc"), "--lsp", "--include", str(shared)],
        cwd=out, env=env, stdin=subprocess.PIPE, stdout=subprocess.PIPE,
        stderr=subprocess.PIPE, bufsize=0,
    )
    try:
        send(process.stdin, {"jsonrpc": "2.0", "id": 1, "method": "initialize", "params": {}})
        assert receive(process)["id"] == 1
        send(process.stdin, {"jsonrpc": "2.0", "method": "textDocument/didOpen", "params": {
            "textDocument": {"uri": main_uri, "languageId": "gsx", "version": 1, "text": main.read_text()}
        }})
        diagnostics = wait_diagnostics(process, main_uri)["diagnostics"]
        assert len(diagnostics) == 1
        diagnostic = diagnostics[0]
        assert diagnostic["code"] == cli_record["code"]
        assert "(in " + str(shared) + ":2)" in diagnostic["message"]
        # The primary document has no trustworthy range for an error in the
        # included file; provenance is carried by standard relatedInformation.
        assert diagnostic["range"] == {"start": {"line": 0, "character": 0}, "end": {"line": 0, "character": 0}}
        related = diagnostic["relatedInformation"]
        assert len(related) == 1
        assert related[0]["location"]["uri"] == shared_uri
        expected_utf16 = len('fn Child() { let x = "🦢"; return (<'.encode("utf-16-le")) // 2
        assert expected_utf16 == 36
        assert related[0]["location"]["range"] == {"start": {"line": 1, "character": expected_utf16}, "end": {"line": 1, "character": expected_utf16}}
        assert related[0]["message"].startswith("unknown component Missing")
        assert diagnostic["data"] == {
            "help": {"path": "docs/diagnostics/GSX001.md"},
            "excerpt": {"text": cli_record["excerpt"]["text"], "caretColumn": 36, "columnUnit": "unicode-codepoint"},
        }

        unknown = out / "unknown.gsx"
        unknown_uri = unknown.as_uri()
        unknown_body = "fn App() { return (<p>{missing}</p>); }\n"
        send(process.stdin, {"jsonrpc": "2.0", "method": "textDocument/didOpen", "params": {
            "textDocument": {"uri": unknown_uri, "languageId": "gsx", "version": 1, "text": unknown_body}
        }})
        unknown_diagnostic = wait_diagnostics(process, unknown_uri)["diagnostics"][0]
        assert "code" not in unknown_diagnostic
        assert unknown_diagnostic["range"]["start"]["character"] == 23
        assert "relatedInformation" not in unknown_diagnostic
        assert unknown_diagnostic["data"] == {
            "excerpt": {"text": unknown_body.rstrip("\n"), "caretColumn": 24, "columnUnit": "unicode-codepoint"},
        }

        getter = out / "getter.gsx"
        getter_uri = getter.as_uri()
        getter_body = 'fn App() { signal count = 0; return (<p title="é 🦢">{count()}</p>); }\r\n'
        send(process.stdin, {"jsonrpc": "2.0", "method": "textDocument/didOpen", "params": {
            "textDocument": {"uri": getter_uri, "languageId": "gsx", "version": 1, "text": getter_body}
        }})
        getter_diagnostic = wait_diagnostics(process, getter_uri)["diagnostics"][0]
        getter_prefix = getter_body[:getter_body.index("count()")]
        getter_utf16 = len(getter_prefix.encode("utf-16-le")) // 2
        assert getter_diagnostic["code"] == "GANDR-R001"
        assert getter_diagnostic["range"] == {
            "start": {"line": 0, "character": getter_utf16},
            "end": {"line": 0, "character": getter_utf16},
        }, getter_diagnostic
        assert "relatedInformation" not in getter_diagnostic
        assert getter_diagnostic["data"] == {
            "help": {"path": "docs/diagnostics/GANDR-R001.md"},
            "excerpt": {"text": getter_body.rstrip("\r\n"), "caretColumn": len(getter_prefix) + 1,
                        "columnUnit": "unicode-codepoint"},
        }, getter_diagnostic

        # Unsaved typed component lets and a typed prop mismatch use the same
        # compiler checks, with UTF-16 ranges after a non-BMP string.
        prop_uri = (out / "typed-prop.gsx").as_uri()
        prop_body = 'fn Card(active:bool) { return <p>{active}</p>; } fn App() { let title:string="é 🦢"; return <Card active={1}/>; }\r\n'
        send(process.stdin, {"jsonrpc": "2.0", "method": "textDocument/didOpen", "params": {
            "textDocument": {"uri": prop_uri, "languageId": "gsx", "version": 1, "text": prop_body}
        }})
        prop_diagnostic = wait_diagnostics(process, prop_uri)["diagnostics"][0]
        prop_prefix = prop_body[:prop_body.index("1}")]
        prop_utf16 = len(prop_prefix.encode("utf-16-le")) // 2
        assert "Card.active expects bool, received i64" in prop_diagnostic["message"], prop_diagnostic
        assert "code" not in prop_diagnostic, prop_diagnostic
        assert prop_diagnostic["range"] == {
            "start": {"line": 0, "character": prop_utf16},
            "end": {"line": 0, "character": prop_utf16},
        }, prop_diagnostic
        assert prop_diagnostic["data"] == {"excerpt": {
            "text": prop_body.rstrip("\r\n"), "caretColumn": len(prop_prefix) + 1,
            "columnUnit": "unicode-codepoint",
        }}, prop_diagnostic

        # Included-file R002 is attached to the caller with the actual helper
        # location in relatedInformation, not an invented caller range.
        tracked_body = 'fn Child() { signal count = 0; let title = "é 🦢"; let doubled:i64 = count * 2; return (<p>{doubled}</p>); }\r\n'
        shared.write_bytes(tracked_body.encode("utf-8"))
        send(process.stdin, {"jsonrpc": "2.0", "method": "textDocument/didChange", "params": {
            "textDocument": {"uri": main_uri, "version": 2},
            "contentChanges": [{"text": main.read_text()}],
        }})
        tracked_diagnostic = wait_diagnostics(process, main_uri)["diagnostics"][0]
        assert tracked_diagnostic["code"] == "GANDR-R002", tracked_diagnostic
        tracked_prefix = tracked_body[:tracked_body.index("count * 2")]
        tracked_utf16 = len(tracked_prefix.encode("utf-16-le")) // 2
        assert tracked_diagnostic["range"] == {
            "start": {"line": 0, "character": 0}, "end": {"line": 0, "character": 0},
        }, tracked_diagnostic
        related = tracked_diagnostic["relatedInformation"]
        assert len(related) == 1 and related[0]["location"] == {
            "uri": shared_uri, "range": {
                "start": {"line": 0, "character": tracked_utf16},
                "end": {"line": 0, "character": tracked_utf16},
            },
        }, tracked_diagnostic
        assert tracked_diagnostic["data"] == {
            "help": {"path": "docs/diagnostics/GANDR-R002.md"},
            "excerpt": {"text": tracked_body.rstrip("\r\n"), "caretColumn": len(tracked_prefix) + 1,
                        "columnUnit": "unicode-codepoint"},
        }, tracked_diagnostic

        # Keep the null-position fallback covered where the existing whole-
        # record-render guard still has no authored span.
        null_uri = (out / "null-location.gsx").as_uri()
        send(process.stdin, {"jsonrpc": "2.0", "method": "textDocument/didOpen", "params": {
            "textDocument": {"uri": null_uri, "languageId": "gsx", "version": 1,
                             "text": "struct Profile { count:i64 } fn App() { signal profile=Profile { count:1 }; return <p>{profile}</p>; }\n"}
        }})
        null_diagnostic = wait_diagnostics(process, null_uri)["diagnostics"][0]
        assert "render a scalar record field" in null_diagnostic["message"], null_diagnostic
        assert null_diagnostic["range"] == {
            "start": {"line": 0, "character": 0}, "end": {"line": 0, "character": 0},
        }, null_diagnostic
        assert "relatedInformation" not in null_diagnostic
        assert "data" not in null_diagnostic, null_diagnostic

        send(process.stdin, {"jsonrpc": "2.0", "id": 2, "method": "shutdown"})
        assert receive(process)["id"] == 2
        send(process.stdin, {"jsonrpc": "2.0", "method": "exit", "params": {}})
        assert process.wait(timeout=5) == 0
    finally:
        if process.poll() is None:
            process.kill()
            process.wait()

print("LSP diagnostic provenance parity passed")

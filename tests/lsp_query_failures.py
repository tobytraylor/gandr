#!/usr/bin/env python3
"""Query requests return empty results when compiler analysis reports failure."""
from pathlib import Path
import json
import os
import select
import subprocess

ROOT = Path(__file__).resolve().parents[1]
OUT = ROOT / "build/lsp-query-guards"
OUT.mkdir(parents=True, exist_ok=True)
URI = (OUT / "query.gsx").as_uri()
checks = []


def send(stream, message):
    body = json.dumps(message, ensure_ascii=False).encode()
    stream.write(f"Content-Length: {len(body)}\r\n\r\n".encode() + body)
    stream.flush()


def receive(process):
    assert select.select([process.stdout], [], [], 8)[0], "LSP response timeout"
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


def wait_diagnostics(process, uri=URI):
    while True:
        message = receive(process)
        if message.get("method") == "textDocument/publishDiagnostics" and message["params"]["uri"] == uri:
            return message["params"]


def query(process, ident, method, character=0, line=0, uri=URI):
    send(process.stdin, {
        "jsonrpc": "2.0", "id": ident, "method": method,
        "params": {"textDocument": {"uri": uri}, "position": {"line": line, "character": character}},
    })
    while True:
        response = receive(process)
        if response.get("id") == ident:
            return response


def check_sync_owned_profile(extra_args, check_unsupported=False):
    source = ('fn Card(value: i64) { return <p>{value}</p>; }\n'
              'fn App() { signal count = 0; return <Show when={count == 0}><Card value={count} /></Show>; }\n')
    if extra_args:
        source = source.replace('signal count = 0;', 'signal count = 0; effect(count) { value => marker(value); }')
    path = OUT / ('sync-owned-support.gsx' if extra_args else 'sync-owned-no-support.gsx')
    path.write_text(source)
    before_files = {p.relative_to(OUT): p.read_bytes() for p in OUT.iterdir() if p.is_file()}
    uri = path.as_uri()
    process = subprocess.Popen([str(ROOT / 'build/gsxc'), '--lsp', '--async-view', *extra_args], cwd=OUT, stdin=subprocess.PIPE, stdout=subprocess.PIPE, stderr=subprocess.PIPE, bufsize=0)
    try:
        send(process.stdin, {'jsonrpc': '2.0', 'id': 'sync-init', 'method': 'initialize', 'params': {}})
        assert receive(process)['id'] == 'sync-init'
        send(process.stdin, {'jsonrpc': '2.0', 'method': 'textDocument/didOpen', 'params': {'textDocument': {'uri': uri, 'languageId': 'gsx', 'version': 1, 'text': source}}})
        assert wait_diagnostics(process, uri)['diagnostics'] == []
        line_number = 1
        line = source.splitlines()[line_number]
        card_start = line.index('<Card') + 1
        completion = query(process, 101, 'textDocument/completion', card_start + 2, line_number, uri)['result']
        assert any(item['label'] == 'Card' for item in completion['items']), completion
        definition = query(process, 102, 'textDocument/definition', card_start + 1, line_number, uri)['result']
        assert definition and definition[0]['uri'] == uri, definition
        if check_unsupported:
            invalid = source.replace('signal count = 0;', 'signal count = 0; signal label = "ready";')
            send(process.stdin, {'jsonrpc': '2.0', 'method': 'textDocument/didChange', 'params': {'textDocument': {'uri': uri, 'version': 2}, 'contentChanges': [{'text': invalid}]}})
            diagnostics = wait_diagnostics(process, uri)['diagnostics']
            assert any('unsupported type string' in item['message'] for item in diagnostics), diagnostics
            keyed = source.replace('<Show when={count == 0}>', '<Show when={count == 0} keyed={true}>')
            send(process.stdin, {'jsonrpc': '2.0', 'method': 'textDocument/didChange', 'params': {'textDocument': {'uri': uri, 'version': 3}, 'contentChanges': [{'text': keyed}]}})
            diagnostics = wait_diagnostics(process, uri)['diagnostics']
            assert len(diagnostics) == 1, diagnostics
            diagnostic = diagnostics[0]
            assert diagnostic['message'].startswith('job-free conditional views require unkeyed Show'), diagnostic
            assert diagnostic['range']['start'] == {'line': 1, 'character': keyed.splitlines()[1].index('keyed')}, diagnostic
        send(process.stdin, {'jsonrpc': '2.0', 'id': 'sync-shutdown', 'method': 'shutdown'})
        assert receive(process)['result'] is None
        send(process.stdin, {'jsonrpc': '2.0', 'method': 'exit', 'params': {}})
        assert process.wait(timeout=5) == 0
        after_files = {p.relative_to(OUT): p.read_bytes() for p in OUT.iterdir() if p.is_file()}
        assert after_files == before_files, (before_files.keys(), after_files.keys())
    finally:
        if process.poll() is None:
            process.kill(); process.wait()


env = dict(os.environ)
env["GANDR_TEST_RESULTS_DIR"] = str(ROOT / "build")
subprocess.run(
    [str(ROOT / "scripts/gsxc"), "--help"], cwd=ROOT, env=env,
    check=True, stdout=subprocess.DEVNULL,
)
with (OUT / "stderr.log").open("wb") as log:
    process = subprocess.Popen(
        [str(ROOT / "build/gsxc"), "--lsp"], cwd=OUT, env=env,
        stdin=subprocess.PIPE, stdout=subprocess.PIPE, stderr=log, bufsize=0,
    )
    try:
        send(process.stdin, {"jsonrpc": "2.0", "id": "init", "method": "initialize", "params": {}})
        assert receive(process)["id"] == "init"
        send(process.stdin, {"jsonrpc": "2.0", "method": "did-not-exist", "params": {}})

        syntax = "fn App( { return <p>broken</p>; }\n"
        send(process.stdin, {"jsonrpc": "2.0", "method": "textDocument/didOpen", "params": {"textDocument": {"uri": URI, "languageId": "gsx", "version": 1, "text": syntax}}})
        assert wait_diagnostics(process)["diagnostics"]
        for ident, method in ((1, "textDocument/completion"), (2, "textDocument/hover"), (3, "textDocument/definition")):
            result = query(process, ident, method)["result"]
            assert result == ([] if method.endswith("definition") else {"isIncomplete": False, "items": []} if method.endswith("completion") else None), (method, result)
        checks.append("syntax-error analysis returns protocol-correct empty completion, hover and definition results")

        semantic = "fn App() { return <Missing />; }\n"
        send(process.stdin, {"jsonrpc": "2.0", "method": "textDocument/didChange", "params": {"textDocument": {"uri": URI, "version": 2}, "contentChanges": [{"text": semantic}]}})
        assert wait_diagnostics(process)["diagnostics"]
        for ident, method in ((4, "textDocument/completion"), (5, "textDocument/hover"), (6, "textDocument/definition")):
            result = query(process, ident, method)["result"]
            assert result == ([] if method.endswith("definition") else {"isIncomplete": False, "items": []} if method.endswith("completion") else None), (method, result)
        checks.append("semantic-error analysis does not forward diagnostic JSON as query results")

        valid = (ROOT / "examples/tooling/lsp/Correct.gsx").read_text()
        send(process.stdin, {"jsonrpc": "2.0", "method": "textDocument/didChange", "params": {"textDocument": {"uri": URI, "version": 3}, "contentChanges": [{"text": valid}]}})
        assert wait_diagnostics(process)["diagnostics"] == []
        prefix = valid[:valid.index("<") + 1]
        completion = query(process, 7, "textDocument/completion", len(prefix.rsplit("\n", 1)[-1].encode("utf-16-le")) // 2, prefix.count("\n"))["result"]
        assert any(item["label"] == "App" for item in completion["items"]), completion
        hover = query(process, 8, "textDocument/hover", 4)["result"]
        assert "App" in hover["contents"]["value"], hover
        definition = query(process, 9, "textDocument/definition", 4)["result"]
        assert definition and definition[0]["uri"] == URI, definition
        checks.append("valid repair restores completion, hover and definition after failed analysis")

        send(process.stdin, {"jsonrpc": "2.0", "id": "shutdown", "method": "shutdown"})
        assert receive(process)["result"] is None
        send(process.stdin, {"jsonrpc": "2.0", "method": "exit", "params": {}})
        assert process.wait(timeout=5) == 0
    finally:
        if process.poll() is None:
            process.kill()
            process.wait()

support = OUT / 'sync-owned-support.goose'
support.write_text('namespace lsp_async_support;\nfn marker(value: i64) { }\n')
check_sync_owned_profile([], check_unsupported=True)
checks.append('job-free async-view LSP works without functions or support')
check_sync_owned_profile(['--support', str(support)])
checks.append('job-free async-view LSP works with support-only profile')

(OUT / "report.json").write_text(json.dumps({"checks": checks, "fullSuiteRun": False, "listenersStarted": False}, indent=2) + "\n")
print(len(checks), "LSP query-failure checks passed")

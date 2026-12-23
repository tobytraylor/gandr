#!/usr/bin/env python3
"""Imported member completion on valid async profile input documents."""
from pathlib import Path
import json
import select
import subprocess
import tempfile

ROOT = Path(__file__).resolve().parents[1]
SUPPORT = ROOT / "examples/async/capabilities.goose"

def check(args, filename):
    source = 'import helpers from "./helpers";\nasync fn Main(id: i64) -> i64 { let label = "π 🪿"; let value = helpers::adjust(1); return value; }\n'
    with tempfile.TemporaryDirectory(prefix="gandr-lsp-imported-profile-completion-") as raw:
        root = Path(raw); package = root / "helpers"; package.mkdir(); (package / "helpers.goose").write_text("namespace helpers;\nfn adjust(value: i64) -> i64 { return value + 1; }\n")
        document = root / filename; document.write_text(source); uri = document.as_uri()
        process = subprocess.Popen([str(ROOT / "build/gsxc"), "--lsp", *args], cwd=root, stdin=subprocess.PIPE, stdout=subprocess.PIPE, stderr=subprocess.PIPE, bufsize=0)
        def send(message):
            payload = json.dumps(message, ensure_ascii=False).encode(); process.stdin.write(f"Content-Length: {len(payload)}\r\n\r\n".encode() + payload); process.stdin.flush()
        def receive():
            assert select.select([process.stdout], [], [], 10)[0], "LSP response timeout"
            headers = {}
            while True:
                line = process.stdout.readline(); assert line, process.stderr.read().decode()
                if line in (b"\r\n", b"\n"): break
                key, value = line.decode().split(":", 1); headers[key.lower()] = value.strip()
            return json.loads(process.stdout.read(int(headers["content-length"])))
        try:
            send({"jsonrpc":"2.0", "id":1, "method":"initialize", "params":{}})
            while receive().get("id") != 1: pass
            send({"jsonrpc":"2.0", "method":"textDocument/didOpen", "params":{"textDocument":{"uri":uri,"languageId":"gsx","version":1,"text":source}}})
            line = source.splitlines()[1]; prefix = line.index("helpers::adjust") + len("helpers::ad"); character = len(line[:prefix].encode("utf-16-le")) // 2
            send({"jsonrpc":"2.0", "id":2, "method":"textDocument/completion", "params":{"textDocument":{"uri":uri},"position":{"line":1,"character":character}}})
            while True:
                result = receive()
                if result.get("id") == 2: break
            labels = {item["label"] for item in result["result"]["items"]}; assert labels == {"adjust"}, result
            item = result["result"]["items"][0]; assert item["textEdit"]["range"]["start"]["character"] == character - 2, result
            send({"jsonrpc":"2.0", "id":3, "method":"shutdown"})
            while receive().get("id") != 3: pass
            send({"jsonrpc":"2.0", "method":"exit", "params":{}}); assert process.wait(timeout=5) == 0
        finally:
            if process.poll() is None: process.kill(); process.wait()

def check_async_view_component():
    source = 'fn Card() { return <p>Card</p>; } fn App() { signal input = 1; signal value = load(input); return <Card />; }\n'
    source = source[:source.index("<Card") + len("<Ca")]
    with tempfile.TemporaryDirectory(prefix="gandr-lsp-async-component-completion-") as raw:
        root = Path(raw); functions = root / "Functions.gsx"; support = root / "support.goose"; document = root / "App.gsx"
        functions.write_text("async fn load(id: i64) -> i64 { return id; }\n"); support.write_text(SUPPORT.read_text()); document.write_text(source); uri = document.as_uri()
        process = subprocess.Popen([str(ROOT / "build/gsxc"), "--lsp", "--async-view", "--functions", str(functions), "--support", str(support), "--support-namespace", "async_support"], cwd=root, stdin=subprocess.PIPE, stdout=subprocess.PIPE, stderr=subprocess.PIPE, bufsize=0)
        def send(message):
            payload = json.dumps(message).encode(); process.stdin.write(f"Content-Length: {len(payload)}\r\n\r\n".encode() + payload); process.stdin.flush()
        def receive():
            assert select.select([process.stdout], [], [], 10)[0], "LSP response timeout"
            headers = {}
            while True:
                line = process.stdout.readline(); assert line, process.stderr.read().decode()
                if line in (b"\r\n", b"\n"): break
                key, value = line.decode().split(":", 1); headers[key.lower()] = value.strip()
            return json.loads(process.stdout.read(int(headers["content-length"])))
        try:
            send({"jsonrpc":"2.0", "id":1, "method":"initialize", "params":{}})
            while receive().get("id") != 1: pass
            send({"jsonrpc":"2.0", "method":"textDocument/didOpen", "params":{"textDocument":{"uri":uri,"languageId":"gsx","version":1,"text":source}}})
            character = len(source.encode("utf-16-le")) // 2
            send({"jsonrpc":"2.0", "id":2, "method":"textDocument/completion", "params":{"textDocument":{"uri":uri},"position":{"line":0,"character":character}}})
            while True:
                result = receive()
                if result.get("id") == 2: break
            assert any(item["label"] == "Card" for item in result["result"]["items"]), result
            send({"jsonrpc":"2.0", "id":3, "method":"shutdown"})
            while receive().get("id") != 3: pass
            send({"jsonrpc":"2.0", "method":"exit", "params":{}}); assert process.wait(timeout=5) == 0
        finally:
            if process.poll() is None: process.kill(); process.wait()

check(["--async", "--support", str(SUPPORT)], "Main.gsx")
check(["--async-view", "--functions", "Functions.gsx", "--support", str(SUPPORT), "--support-namespace", "async_support"], "Functions.gsx")
check_async_view_component()
print("PASS imported helper completion on standalone and async-view profile inputs")

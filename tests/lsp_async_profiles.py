#!/usr/bin/env python3
"""Profile-aware LSP uses the real async parser without emitting artifacts."""
from pathlib import Path
import json, os, select, subprocess, tempfile

ROOT = Path(__file__).resolve().parents[1]

def send(stream, value):
    body = json.dumps(value, ensure_ascii=False).encode()
    stream.write(f"Content-Length: {len(body)}\r\n\r\n".encode() + body)
    stream.flush()

def receive(stream, process):
    assert select.select([stream], [], [], 10)[0], "LSP response timeout"
    headers = {}
    while True:
        line = stream.readline(); assert line, f"LSP exited: {process.poll()}"
        if line in (b"\r\n", b"\n"): break
        key, value = line.decode().split(":", 1); headers[key.lower()] = value.strip()
    size = int(headers["content-length"]); return json.loads(stream.read(size))

def diagnostics(stream, process, uri):
    while True:
        message = receive(stream, process)
        if message.get("method") == "textDocument/publishDiagnostics" and message["params"]["uri"] == uri:
            return message["params"]

def run_profile(functions, support, source, changed_functions=None):
    with tempfile.TemporaryDirectory(prefix="gandr-lsp-profile-") as raw:
        work = Path(raw); main = work / "App.gsx"; main.write_text(source)
        function_path = work / "Functions.gsx"; function_path.write_text(functions)
        support_path = work / "support.goose"; support_path.write_text(support)
        before_files = {p.relative_to(work): p.read_bytes() for p in work.rglob("*") if p.is_file()}
        command = [str(ROOT / "build/gsxc"), "--lsp", "--async-view", "--functions", str(work / "scratch/../Functions.gsx"), "--support", str(work / "./support.goose")]
        process = subprocess.Popen(command, cwd=work, stdin=subprocess.PIPE, stdout=subprocess.PIPE, stderr=subprocess.PIPE, bufsize=0, env=dict(os.environ, GANDR_PROJECT_ROOT=str(ROOT)))
        uri = main.as_uri()
        try:
            send(process.stdin, {"jsonrpc":"2.0", "id":1, "method":"initialize", "params":{}})
            assert receive(process.stdout, process)["id"] == 1
            # Function overlays are deliberately unsaved and must feed the same
            # profile parser as the main source.
            overlay = changed_functions if changed_functions is not None else functions
            furi = function_path.as_uri()
            send(process.stdin, {"jsonrpc":"2.0", "method":"textDocument/didOpen", "params":{"textDocument":{"uri":furi,"version":1,"text":overlay}}})
            # The overlay is also a document, so its own diagnostics are not
            # the profile assertion; the following App analysis must consume
            # the unsaved function body through the shared overlay table.
            function_result = diagnostics(process.stdout, process, furi)
            send(process.stdin, {"jsonrpc":"2.0", "method":"textDocument/didOpen", "params":{"textDocument":{"uri":uri,"version":1,"text":source}}})
            result = diagnostics(process.stdout, process, uri)
            send(process.stdin, {"jsonrpc":"2.0", "id":2, "method":"shutdown"})
            assert receive(process.stdout, process)["id"] == 2
            send(process.stdin, {"jsonrpc":"2.0", "method":"exit", "params":{}}); assert process.wait(5) == 0
            assert {p.relative_to(work): p.read_bytes() for p in work.rglob("*") if p.is_file()} == before_files
            return result, function_result
        finally:
            if process.poll() is None: process.kill(); process.wait()

def run_standalone(functions, support):
    with tempfile.TemporaryDirectory(prefix="gandr-lsp-standalone-") as raw:
        work = Path(raw); source = work / "Functions.gsx"; source.write_text(functions)
        support_path = work / "support.goose"; support_path.write_text(support)
        before = {p.relative_to(work): p.read_bytes() for p in work.rglob("*") if p.is_file()}
        process = subprocess.Popen([str(ROOT / "build/gsxc"), "--lsp", "--async", "--support", str(support_path)], cwd=work, stdin=subprocess.PIPE, stdout=subprocess.PIPE, stderr=subprocess.PIPE, bufsize=0, env=dict(os.environ, GANDR_PROJECT_ROOT=str(ROOT)))
        uri = source.as_uri()
        try:
            send(process.stdin, {"jsonrpc":"2.0", "id":1, "method":"initialize", "params":{}}); assert receive(process.stdout, process)["id"] == 1
            send(process.stdin, {"jsonrpc":"2.0", "method":"textDocument/didOpen", "params":{"textDocument":{"uri":uri,"version":1,"text":functions}}})
            result = diagnostics(process.stdout, process, uri)
            assert result["diagnostics"] == [], result
            send(process.stdin, {"jsonrpc":"2.0", "id":2, "method":"shutdown"}); assert receive(process.stdout, process)["id"] == 2
            send(process.stdin, {"jsonrpc":"2.0", "method":"exit", "params":{}}); assert process.wait(5) == 0
            assert {p.relative_to(work): p.read_bytes() for p in work.rglob("*") if p.is_file()} == before
        finally:
            if process.poll() is None: process.kill(); process.wait()

def run_actions():
    with tempfile.TemporaryDirectory(prefix="gandr-lsp-actions-") as raw:
        work = Path(raw); component = work / "Component.gsx"; component.write_text((ROOT / "examples/actions/Component.gsx").read_text())
        functions = work / "Functions.gsx"; functions.write_text((ROOT / "examples/actions/Functions.gsx").read_text())
        server = work / "Server.gsx"; server.write_text((ROOT / "examples/actions/Server.gsx").read_text())
        support = work / "Backend.goose"; support.write_text((ROOT / "examples/actions/Backend.goose").read_text())
        before = {p.relative_to(work): p.read_bytes() for p in work.rglob("*") if p.is_file()}
        command = [str(ROOT / "build/gsxc"), "--lsp", "--actions", "--root", "ActionPreferences", "--functions", str(functions), "--server-functions", str(server), "--support", str(support)]
        process = subprocess.Popen(command, cwd=work, stdin=subprocess.PIPE, stdout=subprocess.PIPE, stderr=subprocess.PIPE, bufsize=0, env=dict(os.environ, GANDR_PROJECT_ROOT=str(ROOT)))
        try:
            send(process.stdin, {"jsonrpc":"2.0", "id":1, "method":"initialize", "params":{}}); assert receive(process.stdout, process)["id"] == 1
            bad_server = server.read_text().replace("return persistPreferences(name, plan, contact);", "return true;")
            send(process.stdin, {"jsonrpc":"2.0", "method":"textDocument/didOpen", "params":{"textDocument":{"uri":server.as_uri(),"version":1,"text":bad_server}}})
            server_result = diagnostics(process.stdout, process, server.as_uri())
            assert server_result["diagnostics"], server_result
            send(process.stdin, {"jsonrpc":"2.0", "method":"textDocument/didClose", "params":{"textDocument":{"uri":server.as_uri()}}})
            send(process.stdin, {"jsonrpc":"2.0", "method":"textDocument/didOpen", "params":{"textDocument":{"uri":component.as_uri(),"version":1,"text":component.read_text()}}})
            assert diagnostics(process.stdout, process, component.as_uri())["diagnostics"] == []
            send(process.stdin, {"jsonrpc":"2.0", "id":2, "method":"shutdown"}); assert receive(process.stdout, process)["id"] == 2
            send(process.stdin, {"jsonrpc":"2.0", "method":"exit", "params":{}}); assert process.wait(5) == 0
            assert {p.relative_to(work): p.read_bytes() for p in work.rglob("*") if p.is_file()} == before
        finally:
            if process.poll() is None: process.kill(); process.wait()

def run_missing_inputs():
    with tempfile.TemporaryDirectory(prefix="gandr-lsp-missing-") as raw:
        work = Path(raw); main = work / "App.gsx"; main.write_text("fn App() { return <p>ok</p>; }\n")
        process = subprocess.Popen([str(ROOT / "build/gsxc"), "--lsp", "--async-view", "--functions", str(work / "Missing.gsx"), "--support", str(work / "Missing.goose")], cwd=work, stdin=subprocess.PIPE, stdout=subprocess.PIPE, stderr=subprocess.PIPE, bufsize=0, env=dict(os.environ, GANDR_PROJECT_ROOT=str(ROOT)))
        try:
            send(process.stdin, {"jsonrpc":"2.0", "id":1, "method":"initialize", "params":{}}); assert receive(process.stdout, process)["id"] == 1
            send(process.stdin, {"jsonrpc":"2.0", "method":"textDocument/didOpen", "params":{"textDocument":{"uri":main.as_uri(),"version":1,"text":main.read_text()}}})
            assert diagnostics(process.stdout, process, main.as_uri())["diagnostics"]
            send(process.stdin, {"jsonrpc":"2.0", "id":2, "method":"shutdown"}); assert receive(process.stdout, process)["id"] == 2
            send(process.stdin, {"jsonrpc":"2.0", "method":"exit", "params":{}}); assert process.wait(5) == 0
        finally:
            if process.poll() is None: process.kill(); process.wait()

def run_import_privacy(component=False):
    import shutil
    with tempfile.TemporaryDirectory(prefix="gandr-lsp-import-privacy-") as raw:
        work = Path(raw)
        shutil.copytree(ROOT / "tests/fixtures/async-imports/privacy", work, dirs_exist_ok=True)
        if component:
            (work / "App.gsx").write_text((work / "ComponentImplicit.gsx").read_text())
        else:
            (work / "Functions.gsx").write_text((work / "SharedImplicit.gsx").read_text())
        main = work / "App.gsx"
        before = {p.relative_to(work): p.read_bytes() for p in work.rglob("*") if p.is_file()}
        command = [str(ROOT / "build/gsxc"), "--lsp", "--async-view",
                   "--functions", str(work / "Functions.gsx"),
                   "--server-functions", str(work / "Server.gsx"),
                   "--support", str(ROOT / "examples/server_functions/capabilities.goose")]
        process = subprocess.Popen(command, cwd=work, stdin=subprocess.PIPE,
                                   stdout=subprocess.PIPE, stderr=subprocess.PIPE, bufsize=0,
                                   env=dict(os.environ, GANDR_PROJECT_ROOT=str(ROOT)))
        try:
            send(process.stdin, {"jsonrpc":"2.0", "id":1, "method":"initialize", "params":{}})
            assert receive(process.stdout, process)["id"] == 1
            send(process.stdin, {"jsonrpc":"2.0", "method":"textDocument/didOpen",
                                "params":{"textDocument":{"uri":main.as_uri(), "version":1,
                                                          "text":main.read_text()}}})
            result = diagnostics(process.stdout, process, main.as_uri())
            assert any("private server helper imports" in item["message"]
                       for item in result["diagnostics"]), result
            send(process.stdin, {"jsonrpc":"2.0", "id":2, "method":"shutdown"})
            assert receive(process.stdout, process)["id"] == 2
            send(process.stdin, {"jsonrpc":"2.0", "method":"exit", "params":{}})
            assert process.wait(5) == 0
            assert before == {p.relative_to(work): p.read_bytes() for p in work.rglob("*") if p.is_file()}
        finally:
            if process.poll() is None:
                process.kill(); process.wait()

def run_gandr_launcher():
    with tempfile.TemporaryDirectory(prefix="gandr-lsp-launcher-") as raw:
        work = Path(raw); main = work / "App.gsx"; main.write_text(valid)
        functions_path = ROOT / "examples/async/Parallel.gsx"; support_path = ROOT / "examples/async/signal-capabilities.goose"
        source_bytes = {functions_path: functions_path.read_bytes(), support_path: support_path.read_bytes()}
        process = subprocess.Popen([str(ROOT / "scripts/gandr"), "lsp", "--async-view", "--functions", "examples/async/Parallel.gsx", "--support", "examples/async/signal-capabilities.goose"], cwd=ROOT, stdin=subprocess.PIPE, stdout=subprocess.PIPE, stderr=subprocess.PIPE, bufsize=0, env=dict(os.environ))
        uri = main.as_uri()
        try:
            send(process.stdin, {"jsonrpc":"2.0", "id":1, "method":"initialize", "params":{}}); assert receive(process.stdout, process)["id"] == 1
            function_uri = functions_path.as_uri(); changed = functions.replace("return twice(first + second);", "return missing(first);")
            send(process.stdin, {"jsonrpc":"2.0", "method":"textDocument/didOpen", "params":{"textDocument":{"uri":function_uri,"version":1,"text":changed}}})
            assert diagnostics(process.stdout, process, function_uri)["diagnostics"]
            send(process.stdin, {"jsonrpc":"2.0", "method":"textDocument/didClose", "params":{"textDocument":{"uri":function_uri}}})
            send(process.stdin, {"jsonrpc":"2.0", "method":"textDocument/didOpen", "params":{"textDocument":{"uri":uri,"version":1,"text":valid}}})
            assert diagnostics(process.stdout, process, uri)["diagnostics"] == []
            send(process.stdin, {"jsonrpc":"2.0", "id":2, "method":"shutdown"}); assert receive(process.stdout, process)["id"] == 2
            send(process.stdin, {"jsonrpc":"2.0", "method":"exit", "params":{}}); assert process.wait(5) == 0
            assert {path: path.read_bytes() for path in source_bytes} == source_bytes
        finally:
            if process.poll() is None: process.kill(); process.wait()

subprocess.run([str(ROOT / "scripts/gsxc"), "--help"], cwd=ROOT, check=True, stdout=subprocess.DEVNULL)
functions = (ROOT / "examples/async/Parallel.gsx").read_text()
support = (ROOT / "examples/async/signal-capabilities.goose").read_text()
valid = "fn App() { signal id = 17; signal value = loadPair(id); return (<p>{value}</p>); }\n"
main_result, function_result = run_profile(functions, support, valid)
assert main_result["diagnostics"] == [] and function_result["diagnostics"] == []
overlay = functions.replace("loadPair(id: i64) -> i64", "loadPair(id: i64, extra: i64) -> i64")
main_result, function_result = run_profile(functions, support, valid, overlay)
assert any("argument count" in item["message"] for item in function_result["diagnostics"] + main_result["diagnostics"]), (function_result, main_result)
bad_functions = functions.replace("return twice(first + second);", "return missing(first);")
main_result, function_result = run_profile(functions, support, valid, bad_functions)
assert function_result["diagnostics"] and any("unknown" in item["message"] for item in function_result["diagnostics"]), function_result
broken = "fn App() { signal id = true; signal value = loadPair(id); return (<p>{value}</p>); }\n"
failure = run_profile(functions, support, broken)[0]["diagnostics"]
assert failure and any("argument type" in item["message"] for item in failure), failure
run_standalone(functions, support)
run_actions()
run_missing_inputs()
run_import_privacy()
run_import_privacy(component=True)
run_gandr_launcher()
bad = subprocess.run([str(ROOT / "build/gsxc"), "--lsp", "--async-view", "--unknown"], cwd=ROOT, text=True, capture_output=True)
assert bad.returncode == 2 and "accepts" in bad.stderr
def expect_bad(args, text):
    result = subprocess.run([str(ROOT / "build/gsxc"), "--lsp", *args], cwd=ROOT, text=True, capture_output=True)
    assert result.returncode == 2 and text in result.stderr, (args, result.stderr)
expect_bad(["--async", "--async-view"], "choose one")
expect_bad(["--async-view", "--actions"], "choose one")
expect_bad(["--actions", "--include", "shared.gsx"], "cannot combine")
expect_bad(["--async-timeout-ms", "50"], "requires an async profile")
expect_bad(["--functions", "Functions.gsx"], "function declarations require")
print("PASS profile-aware LSP parses async overlays, reports typed diagnostics, and emits no application artifacts")

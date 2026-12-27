#!/usr/bin/env python3
"""Verify LSP preflight reports multiple definite component-prop errors."""
from pathlib import Path
import json
import os
import select
import subprocess
import tempfile

ROOT = Path(__file__).resolve().parents[1]
subprocess.run([str(ROOT / "scripts/gsxc"), "--help"], cwd=ROOT,
               stdout=subprocess.DEVNULL, check=True)


def send(stream, message):
    body = json.dumps(message).encode()
    stream.write(f"Content-Length: {len(body)}\r\n\r\n".encode() + body)
    stream.flush()


def receive(process):
    assert select.select([process.stdout], [], [], 10)[0]
    headers = {}
    while True:
        line = process.stdout.readline()
        assert line, process.stderr.read().decode()
        if line in (b"\r\n", b"\n"):
            break
        key, value = line.decode().split(":", 1)
        headers[key.lower()] = value.strip()
    return json.loads(process.stdout.read(int(headers["content-length"])))


def wait_diagnostics(process, uri):
    while True:
        message = receive(process)
        if message.get("method") == "textDocument/publishDiagnostics" and message["params"]["uri"] == uri:
            return message["params"]["diagnostics"]


with tempfile.TemporaryDirectory(prefix="gandr-lsp-props-") as raw:
    root = Path(raw)
    main = root / "main.gsx"
    shared = root / "shared.gsx"
    shared.write_text(
        "fn Grand(value: i64) { return <p>{value}</p>; }\n"
        "fn Child<onSave: fn(i64)>(seed: i64, children: Children) {\n"
        "    return <section>{children}<Grand wrongSharedA={1} wrongSharedB={2} value={seed} /></section>;\n"
        "}\n",
        encoding="utf-8",
    )
    main.write_text(
        "fn App() {\n"
        "    signal saved = 0;\n"
        "    fn save(value: i64) { saved = value; }\n"
        "    return <Child seed={1} children={<span>ok</span>}\n"
        "        onSave={save} wrongLocalA={1} wrongLocalB={2} />;\n"
        "}\n",
        encoding="utf-8",
    )
    uri = main.as_uri()
    env = dict(os.environ, GANDR_PROJECT_ROOT=str(ROOT), GANDR_REPO_ROOT=str(ROOT))
    process = subprocess.Popen(
        [str(ROOT / "build/gsxc"), "--lsp", "--include", str(shared)],
        cwd=root, env=env, stdin=subprocess.PIPE, stdout=subprocess.PIPE,
        stderr=subprocess.PIPE, bufsize=0,
    )
    try:
        send(process.stdin, {"jsonrpc": "2.0", "id": 1, "method": "initialize", "params": {}})
        assert receive(process)["id"] == 1
        send(process.stdin, {"jsonrpc": "2.0", "method": "textDocument/didOpen", "params": {
            "textDocument": {"uri": uri, "languageId": "gsx", "version": 1, "text": main.read_text()}
        }})
        diagnostics = wait_diagnostics(process, uri)
        first_lines = [item["message"].split("\n", 1)[0] for item in diagnostics]
        assert first_lines[:2] == [
            "unknown prop wrongLocalA on Child",
            "unknown prop wrongLocalB on Child",
        ], diagnostics
        assert first_lines[2].startswith("unknown prop wrongSharedA on Grand (in "), diagnostics
        assert first_lines[3].startswith("unknown prop wrongSharedB on Grand (in "), diagnostics
        assert all(item["code"] == "GSX002" for item in diagnostics)
        assert all(item["data"]["help"] == {"path": "docs/diagnostics/GSX002.md"} for item in diagnostics)
        assert diagnostics[0]["range"]["start"]["line"] == 4
        assert diagnostics[1]["range"]["start"]["line"] == 4
        assert all("relatedInformation" in item for item in diagnostics[2:])
        assert all(str(shared) in item["message"] for item in diagnostics[2:])

        # Repair both source files: named Children and the callback remain
        # valid, and the same normal lowering path should become clean.
        shared.write_text(
            "fn Grand(value: i64) { return <p>{value}</p>; }\n"
            "fn Child<onSave: fn(i64)>(seed: i64, children: Children) {\n"
            "    return <section>{children}<Grand value={seed} /></section>;\n"
            "}\n",
            encoding="utf-8",
        )
        repaired = "fn App() { signal saved = 0; fn save(value: i64) { saved = value; } return <Child seed={1} children={<span>ok</span>} onSave={save} />; }\n"
        send(process.stdin, {"jsonrpc": "2.0", "method": "textDocument/didChange", "params": {
            "textDocument": {"uri": uri, "version": 2}, "contentChanges": [{"text": repaired}]
        }})
        diagnostics = wait_diagnostics(process, uri)
        assert diagnostics == [], diagnostics

        # Built-in boundaries and intrinsic HTML attributes do not use
        # component declaration metadata and must not produce GSX002.
        valid = "fn App() { return <><Meta name=\"description\" content=\"ok\" /><p class=\"x\">ok</p></>; }\n"
        send(process.stdin, {"jsonrpc": "2.0", "method": "textDocument/didChange", "params": {
            "textDocument": {"uri": uri, "version": 3}, "contentChanges": [{"text": valid}]
        }})
        diagnostics = wait_diagnostics(process, uri)
        assert diagnostics == [], diagnostics

        # One source edit reports both literal mismatches and the reachable
        # included-file mismatch; an unused declaration must not contribute.
        shared.write_text('fn Card(label:string) { return <p>{label}</p>; }\n'
                          'fn SharedTyped() { return <Card label={true} />; }\n')
        typed_invalid = ('fn Unused() { return <Card label={false} />; }\n'
                         'fn App() { return <section title="π 🪿"><Card label={123} /><Card label={false} /><SharedTyped /></section>; }\n')
        send(process.stdin, {"jsonrpc": "2.0", "method": "textDocument/didChange", "params": {
            "textDocument": {"uri": uri, "version": 4}, "contentChanges": [{"text": typed_invalid}]
        }})
        typed_diagnostics = wait_diagnostics(process, uri)
        expected = "component prop type does not match its declaration: Card.label expects string, received "
        assert len(typed_diagnostics) == 3, typed_diagnostics
        assert [item["message"].split("\n", 1)[0] for item in typed_diagnostics[:2]] == [expected + "i64", expected + "bool"], typed_diagnostics
        assert typed_diagnostics[2]["message"].startswith(expected + "bool (in "), typed_diagnostics
        assert all(item.get("code") is None for item in typed_diagnostics), typed_diagnostics
        line = typed_invalid.splitlines()[1]
        for item, literal in zip(typed_diagnostics[:2], ("123", "false")):
            assert item["range"]["start"] == {"line": 1, "character": len(line[:line.index(literal)].encode("utf-16-le")) // 2}, item
        assert shared.as_uri() == typed_diagnostics[2]["relatedInformation"][0]["location"]["uri"], typed_diagnostics[2]

        shared.write_text('fn Card(label:string) { return <p>{label}</p>; }\n'
                          'fn SharedTyped() { return <Card label="shared" />; }\n')
        repaired = 'fn App() { signal label="live"; return <><Card label={label} /><SharedTyped /></>; }\n'
        send(process.stdin, {"jsonrpc": "2.0", "method": "textDocument/didChange", "params": {
            "textDocument": {"uri": uri, "version": 5}, "contentChanges": [{"text": repaired}]
        }})
        diagnostics = wait_diagnostics(process, uri)
        assert diagnostics == [], diagnostics

        with shared.open("a") as handle:
            handle.write('fn Panel<onSave:fn()>(label:string, children:Children, footer:Children=<></>) { '
                         'return <section><p>{label}</p>{children}{footer}<button onClick={() => onSave()}>Save</button></section>; }\n')
        missing_invalid = ('fn App() { return <><Panel />'
                           '<Panel label="present"><span>body</span></Panel></>; }\n')
        send(process.stdin, {"jsonrpc": "2.0", "method": "textDocument/didChange", "params": {
            "textDocument": {"uri": uri, "version": 6}, "contentChanges": [{"text": missing_invalid}]
        }})
        missing_diagnostics = wait_diagnostics(process, uri)
        missing_message = "Panel expects props matching its declaration; missing "
        assert [item["message"].split("\n", 1)[0] for item in missing_diagnostics] == [
            missing_message + "label", missing_message + "children", missing_message + "onSave", missing_message + "onSave"
        ], missing_diagnostics
        assert all(item["range"]["start"]["line"] == 0 for item in missing_diagnostics)
        missing_fixed = ('fn App() { signal saved=0; fn save() { saved++; } return <main><p>{saved}</p>'
                         '<Panel label="body" onSave={save}><span>body</span></Panel>'
                         '<Panel label="named" children={<span>named</span>} onSave={save} /></main>; }\n')
        send(process.stdin, {"jsonrpc": "2.0", "method": "textDocument/didChange", "params": {
            "textDocument": {"uri": uri, "version": 7}, "contentChanges": [{"text": missing_fixed}]
        }})
        diagnostics = wait_diagnostics(process, uri)
        assert diagnostics == [], diagnostics

        send(process.stdin, {"jsonrpc": "2.0", "id": 2, "method": "shutdown"})
        assert receive(process)["id"] == 2
        send(process.stdin, {"jsonrpc": "2.0", "method": "exit", "params": {}})
        assert process.wait(timeout=5) == 0
    finally:
        if process.poll() is None:
            process.kill()
            process.wait()

    # The repaired source must also pass the ordinary CLI, not only LSP.
    # The ordinary CLI still emits one error and preserves a valid output tree.
    main.write_text(repaired, encoding="utf-8")
    cli = subprocess.run(
        [str(ROOT / "build/gsxc"), str(main), "--include", str(shared),
         "--out", str(root / "cli-out"), "--namespace", "lsp_props_model"],
        cwd=root, env=env, text=True, capture_output=True,
    )
    assert cli.returncode == 0, (cli.stdout, cli.stderr)
    output = root / "cli-out"
    before = {str(p.relative_to(output)): p.read_bytes() for p in output.rglob("*") if p.is_file()}
    for invalid_source, first_error in ((typed_invalid, expected + "i64"), (missing_invalid, "component requires nested Children content or a markup-valued Children prop")):
        main.write_text(invalid_source)
        rejected = subprocess.run([str(ROOT / "build/gsxc"), str(main), "--include", str(shared),
                                   "--out", str(output), "--namespace", "lsp_props_model", "--diagnostics", "json"],
                                  cwd=root, env=env, text=True, capture_output=True)
        assert rejected.returncode == 1, rejected.stdout + rejected.stderr
        assert json.loads(rejected.stdout)["message"] == first_error, rejected.stdout
        assert before == {str(p.relative_to(output)): p.read_bytes() for p in output.rglob("*") if p.is_file()}
        assert main.read_text() == invalid_source

print("LSP multiple component-prop diagnostics passed")

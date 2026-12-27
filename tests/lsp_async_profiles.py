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

def run_profile(functions, support, source, changed_functions=None, server_functions=None):
    with tempfile.TemporaryDirectory(prefix="gandr-lsp-profile-") as raw:
        work = Path(raw); main = work / "App.gsx"; main.write_text(source)
        function_path = work / "Functions.gsx"; function_path.write_text(functions)
        support_path = work / "support.goose"; support_path.write_text(support)
        server_path = work / "Server.gsx"
        if server_functions is not None: server_path.write_text(server_functions)
        before_files = {p.relative_to(work): p.read_bytes() for p in work.rglob("*") if p.is_file()}
        command = [str(ROOT / "build/gsxc"), "--lsp", "--async-view", "--functions", str(work / "scratch/../Functions.gsx"), "--support", str(work / "./support.goose")]
        if server_functions is not None: command += ["--server-functions", str(server_path)]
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
            if server_functions is not None:
                assert function_result["diagnostics"] == [], function_result
                usage_line = next(i for i, line in enumerate(functions.splitlines()) if "Mode.warm" in line)
                usage = functions.splitlines()[usage_line]
                for request_id, column, expected in [(4, usage.index("Mode.warm"), "**enum Mode**"), (5, usage.index("Mode.warm")+5, "**enum member Mode.warm**")]:
                    send(process.stdin, {"jsonrpc":"2.0", "id":request_id, "method":"textDocument/hover", "params":{"textDocument":{"uri":furi},"position":{"line":usage_line,"character":column}}})
                    response = receive(process.stdout, process)["result"]
                    assert response["contents"]["value"] == expected, response
                send(process.stdin, {"jsonrpc":"2.0", "id":6, "method":"textDocument/definition", "params":{"textDocument":{"uri":furi},"position":{"line":usage_line,"character":usage.index("Mode.warm")}}})
                assert receive(process.stdout, process)["result"] == [{"uri":furi,"range":{"start":{"line":0,"character":5},"end":{"line":0,"character":9}}}]
                send(process.stdin, {"jsonrpc":"2.0", "id":7, "method":"textDocument/completion", "params":{"textDocument":{"uri":furi},"position":{"line":usage_line,"character":usage.index("Mode.warm")+len("Mode.wa")}}})
                completion = receive(process.stdout, process)["result"]
                assert [(item["label"],item["kind"]) for item in completion["items"]] == [("warm",20)], completion
            send(process.stdin, {"jsonrpc":"2.0", "method":"textDocument/didOpen", "params":{"textDocument":{"uri":uri,"version":1,"text":source}}})
            result = diagnostics(process.stdout, process, uri)
            if changed_functions is None:
                send(process.stdin, {"jsonrpc":"2.0", "id":3, "method":"textDocument/documentSymbol", "params":{"textDocument":{"uri":uri}}})
                main_symbols = receive(process.stdout, process)["result"]
                assert all(item["name"] not in {"fetchNumber", "twice", "loadPair"} for item in main_symbols), main_symbols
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
            send(process.stdin, {"jsonrpc":"2.0", "id":3, "method":"textDocument/documentSymbol", "params":{"textDocument":{"uri":uri}}})
            all_symbols = receive(process.stdout, process)["result"]
            symbols = [item for item in all_symbols if item["kind"] == 12]
            assert [item["name"] for item in symbols] == ["fetchNumber", "twice", "loadPair", "App", "inspectLocal", "identity", "chooseMode", "chooseAgain", "shadow"], symbols
            assert [item["kind"] for item in symbols] == [12, 12, 12, 12, 12, 12, 12, 12, 12], symbols
            local_outline = {(item["name"],item["kind"],item.get("containerName")) for item in all_symbols}
            assert {("item",14,"inspectLocal"),("local",13,"shadow"),("note",14,"shadow"),("Mode",14,"shadow")} <= local_outline, local_outline
            parameter_row = next(i for i, line in enumerate(functions.splitlines()) if line.startswith("async fn identity"))
            parameter_start = functions.splitlines()[parameter_row].index("value:")
            parameter_symbol = next(item for item in all_symbols if item["name"] == "value" and item.get("containerName") == "identity")
            assert parameter_symbol["kind"] == 13 and parameter_symbol["location"] == {"uri":uri,"range":{"start":{"line":parameter_row,"character":parameter_start},"end":{"line":parameter_row,"character":parameter_start+5}}}, parameter_symbol
            shadow_row = next(i for i, line in enumerate(functions.splitlines()) if line.startswith("async fn shadow"))
            note_start = functions.splitlines()[shadow_row].index("note=")
            note_symbol = next(item for item in all_symbols if item["name"] == "note" and item.get("containerName") == "shadow")
            assert note_symbol["location"] == {"uri":uri,"range":{"start":{"line":shadow_row,"character":note_start},"end":{"line":shadow_row,"character":note_start+4}}}, note_symbol
            loop_column = functions.splitlines()[shadow_row].index("turn in")
            loop_units = len(functions.splitlines()[shadow_row][:loop_column].encode("utf-16-le")) // 2
            loop_symbol = next(item for item in all_symbols if item["name"] == "turn" and item.get("containerName") == "shadow")
            assert loop_symbol["kind"] == 13 and loop_symbol["location"] == {"uri":uri,"range":{"start":{"line":shadow_row,"character":loop_units},"end":{"line":shadow_row,"character":loop_units+4}}}, loop_symbol
            assert symbols[0]["location"]["range"] == {"start":{"line":1,"character":16},"end":{"line":1,"character":27}}, symbols[0]
            assert symbols[1]["location"]["range"] == {"start":{"line":3,"character":3},"end":{"line":3,"character":8}}, symbols[1]
            assert symbols[2]["location"]["range"] == {"start":{"line":7,"character":9},"end":{"line":7,"character":17}}, symbols[2]
            assert symbols[3]["location"]["range"] == {"start":{"line":13,"character":9},"end":{"line":13,"character":12}}, symbols[3]
            send(process.stdin, {"jsonrpc":"2.0", "id":4, "method":"textDocument/hover", "params":{"textDocument":{"uri":uri},"position":{"line":14,"character":15}}})
            hover = receive(process.stdout, process)["result"]
            assert hover["contents"]["value"] == "**async fn loadPair(id: i64) -> i64**", hover
            send(process.stdin, {"jsonrpc":"2.0", "id":5, "method":"textDocument/definition", "params":{"textDocument":{"uri":uri},"position":{"line":14,"character":15}}})
            definition = receive(process.stdout, process)["result"]
            assert len(definition) == 1 and definition[0]["uri"] == uri, definition
            assert definition[0]["range"] == {"start":{"line":7,"character":9},"end":{"line":7,"character":17}}, definition
            for request_id, line, column in [(11, 14, 24), (12, 14, 15), (13, 7, 9)]:
                send(process.stdin, {"jsonrpc":"2.0", "id":request_id, "method":"textDocument/signatureHelp", "params":{"textDocument":{"uri":uri},"position":{"line":line,"character":column}}})
                signature = receive(process.stdout, process)["result"]
                if request_id == 11:
                    item = signature["signatures"][0]
                    assert item["label"] == "loadPair(id: i64) -> i64" and signature["activeParameter"] == 0, signature
                    begin, end = item["parameters"][0]["label"]
                    assert item["label"][begin:end] == "id: i64", signature
                else:
                    assert signature is None
            send(process.stdin, {"jsonrpc":"2.0", "id":6, "method":"textDocument/hover", "params":{"textDocument":{"uri":uri},"position":{"line":14,"character":24}}})
            assert receive(process.stdout, process)["result"] is None
            type_line = next(i for i, line in enumerate(functions.splitlines()) if "let item: Local" in line)
            type_column = functions.splitlines()[type_line].index(": Local") + 3
            for request_id, method in [(7, "hover"), (8, "definition")]:
                send(process.stdin, {"jsonrpc":"2.0", "id":request_id, "method":"textDocument/"+method, "params":{"textDocument":{"uri":uri},"position":{"line":type_line,"character":type_column}}})
                local_result = receive(process.stdout, process)["result"]
                if method == "hover":
                    assert local_result["contents"]["value"] == "**struct Local { count: i64, label: string }**", local_result
                else:
                    declaration = next(i for i, line in enumerate(functions.splitlines()) if line.startswith("struct Local"))
                    local_definition_expected = [{"uri":uri,"range":{"start":{"line":declaration,"character":7},"end":{"line":declaration,"character":12}}}]
                    assert local_result == local_definition_expected, local_result
            declaration_position = local_definition_expected[0]["range"]["start"]
            for request_id, method in [(34, "hover"), (35, "definition")]:
                send(process.stdin, {"jsonrpc":"2.0", "id":request_id, "method":"textDocument/"+method, "params":{"textDocument":{"uri":uri},"position":declaration_position}})
                declared = receive(process.stdout, process)["result"]
                if method == "hover":
                    assert declared["contents"]["value"] == "**struct Local { count: i64, label: string }**", declared
                else:
                    assert declared == local_definition_expected, declared
            for request_id, column in [(9, functions.splitlines()[type_line].index("item:")), (10, functions.splitlines()[type_line].index("i64"))]:
                send(process.stdin, {"jsonrpc":"2.0", "id":request_id, "method":"textDocument/hover", "params":{"textDocument":{"uri":uri},"position":{"line":type_line,"character":column}}})
                declaration_hover = receive(process.stdout, process)["result"]
                if request_id == 9:
                    assert declaration_hover["contents"]["value"] == "**let item: Local**", declaration_hover
                else:
                    assert declaration_hover is None
            send(process.stdin, {"jsonrpc":"2.0", "id":37, "method":"textDocument/hover", "params":{"textDocument":{"uri":uri},"position":{"line":parameter_row,"character":parameter_start}}})
            assert receive(process.stdout, process)["result"]["contents"]["value"] == "**parameter identity.value: Local**"
            member_line = next(i for i, line in enumerate(functions.splitlines()) if "return item.count" in line)
            member_column = functions.splitlines()[member_line].index("item.count") + len("item.")
            send(process.stdin, {"jsonrpc":"2.0", "id":31, "method":"textDocument/hover", "params":{"textDocument":{"uri":uri},"position":{"line":member_line,"character":member_column}}})
            assert receive(process.stdout, process)["result"]["contents"]["value"] == "**field Local.count: i64**"
            send(process.stdin, {"jsonrpc":"2.0", "id":32, "method":"textDocument/definition", "params":{"textDocument":{"uri":uri},"position":{"line":member_line,"character":member_column}}})
            field_row = next(i for i, line in enumerate(functions.splitlines()) if line.startswith("struct Local"))
            field_column = functions.splitlines()[field_row].index("count")
            assert receive(process.stdout, process)["result"] == [{"uri":uri,"range":{"start":{"line":field_row,"character":field_column},"end":{"line":field_row,"character":field_column+5}}}]
            send(process.stdin, {"jsonrpc":"2.0", "id":36, "method":"textDocument/hover", "params":{"textDocument":{"uri":uri},"position":{"line":field_row,"character":field_column}}})
            assert receive(process.stdout, process)["result"]["contents"]["value"] == "**field Local.count: i64**"
            send(process.stdin, {"jsonrpc":"2.0", "id":33, "method":"textDocument/hover", "params":{"textDocument":{"uri":uri},"position":{"line":member_line,"character":member_column-len("item.")}}})
            assert receive(process.stdout, process)["result"]["contents"]["value"] == "**value item: Local**"
            identity_line = next(i for i, line in enumerate(functions.splitlines()) if line.startswith("async fn identity"))
            annotation = functions.splitlines()[identity_line]
            bare_value = annotation.index("return value") + len("return ")
            send(process.stdin, {"jsonrpc":"2.0", "id":71, "method":"textDocument/hover", "params":{"textDocument":{"uri":uri},"position":{"line":identity_line,"character":bare_value}}})
            assert receive(process.stdout, process)["result"] is None
            for request_id, column in [(14, annotation.index(": Local") + 3), (16, annotation.index("-> Local") + 4)]:
                for method in ["hover", "definition"]:
                    send(process.stdin, {"jsonrpc":"2.0", "id":request_id, "method":"textDocument/"+method, "params":{"textDocument":{"uri":uri},"position":{"line":identity_line,"character":column}}})
                    typed = receive(process.stdout, process)["result"]
                    if method == "hover":
                        assert typed["contents"]["value"] == "**struct Local { count: i64, label: string }**", typed
                    else:
                        assert typed == local_definition_expected, typed
            call = {"uri":uri,"range":{"start":{"line":14,"character":15},"end":{"line":14,"character":23}}}
            declaration = {"uri":uri,"range":{"start":{"line":7,"character":9},"end":{"line":7,"character":17}}}
            for request_id, line, column, include, expected in [(18, 7, 10, True, [declaration, call]), (19, 14, 16, False, [call]), (20, 14, 24, True, [])]:
                send(process.stdin, {"jsonrpc":"2.0", "id":request_id, "method":"textDocument/references", "params":{"textDocument":{"uri":uri},"position":{"line":line,"character":column},"context":{"includeDeclaration":include}}})
                references = receive(process.stdout, process)["result"]
                assert references == expected, references
            enum_line = next(i for i, line in enumerate(functions.splitlines()) if line.startswith("enum "))
            usage_line = next(i for i, line in enumerate(functions.splitlines()) if "return Mode.cold" in line)
            usage = functions.splitlines()[usage_line]
            choose_line = next(i for i, line in enumerate(functions.splitlines()) if line.startswith("async fn chooseMode"))
            choose_text = functions.splitlines()[choose_line]
            choose_mode = choose_text.index("-> Mode") + len("-> ")
            send(process.stdin, {"jsonrpc":"2.0", "id":53, "method":"textDocument/hover", "params":{"textDocument":{"uri":uri},"position":{"line":choose_line,"character":len(choose_text[:choose_mode].encode("utf-16-le")) // 2 + 2}}})
            assert receive(process.stdout, process)["result"]["contents"]["value"] == "**enum Mode**"
            send(process.stdin, {"jsonrpc":"2.0", "id":54, "method":"textDocument/definition", "params":{"textDocument":{"uri":uri},"position":{"line":choose_line,"character":len(choose_text[:choose_mode].encode("utf-16-le")) // 2 + 2}}})
            assert receive(process.stdout, process)["result"] == [{"uri":uri,"range":{"start":{"line":enum_line,"character":len(functions.splitlines()[enum_line][:functions.splitlines()[enum_line].index("Mode")].encode("utf-16-le")) // 2},"end":{"line":enum_line,"character":len(functions.splitlines()[enum_line][:functions.splitlines()[enum_line].index("Mode")].encode("utf-16-le")) // 2 + 4}}}]
            mode_column = usage.index("Mode.cold")
            cold_column = usage.index("cold")
            send(process.stdin, {"jsonrpc":"2.0", "id":21, "method":"textDocument/hover", "params":{"textDocument":{"uri":uri},"position":{"line":usage_line,"character":mode_column}}})
            assert receive(process.stdout, process)["result"]["contents"]["value"] == "**enum Mode**"
            send(process.stdin, {"jsonrpc":"2.0", "id":22, "method":"textDocument/definition", "params":{"textDocument":{"uri":uri},"position":{"line":usage_line,"character":mode_column}}})
            enum_text = functions.splitlines()[enum_line]
            enum_column = len(enum_text[:enum_text.index("Mode")].encode("utf-16-le")) // 2
            assert receive(process.stdout, process)["result"] == [{"uri":uri,"range":{"start":{"line":enum_line,"character":enum_column},"end":{"line":enum_line,"character":enum_column+4}}}]
            send(process.stdin, {"jsonrpc":"2.0", "id":27, "method":"textDocument/hover", "params":{"textDocument":{"uri":uri},"position":{"line":enum_line,"character":enum_column}}})
            assert receive(process.stdout, process)["result"]["contents"]["value"] == "**enum Mode**"
            send(process.stdin, {"jsonrpc":"2.0", "id":23, "method":"textDocument/hover", "params":{"textDocument":{"uri":uri},"position":{"line":usage_line,"character":cold_column}}})
            assert receive(process.stdout, process)["result"]["contents"]["value"] == "**enum member Mode.cold**"
            send(process.stdin, {"jsonrpc":"2.0", "id":24, "method":"textDocument/references", "params":{"textDocument":{"uri":uri},"position":{"line":usage_line,"character":cold_column},"context":{"includeDeclaration":True}}})
            cold_declaration = len(enum_text[:enum_text.index("cold")].encode("utf-16-le")) // 2
            expected_references = [{"uri":uri,"range":{"start":{"line":enum_line,"character":cold_declaration},"end":{"line":enum_line,"character":cold_declaration+4}}}]
            for line_number, line in enumerate(functions.splitlines()):
                if "return Mode.cold" in line:
                    start = line.index("Mode.cold") + len("Mode.")
                    expected_references.append({"uri":uri,"range":{"start":{"line":line_number,"character":start},"end":{"line":line_number,"character":start+4}}})
            assert receive(process.stdout, process)["result"] == expected_references
            send(process.stdin, {"jsonrpc":"2.0", "id":28, "method":"textDocument/references", "params":{"textDocument":{"uri":uri},"position":{"line":enum_line,"character":cold_declaration},"context":{"includeDeclaration":False}}})
            assert receive(process.stdout, process)["result"] == expected_references[1:]
            send(process.stdin, {"jsonrpc":"2.0", "id":25, "method":"textDocument/definition", "params":{"textDocument":{"uri":uri},"position":{"line":usage_line,"character":cold_column}}})
            assert receive(process.stdout, process)["result"] == expected_references[:1]
            enum_symbols = [item for item in all_symbols if item["kind"] in (10,22)]
            assert [(item["name"],item["kind"],item.get("containerName","")) for item in enum_symbols] == [("Mode",10,""),("cold",22,"Mode"),("warm",22,"Mode")], enum_symbols
            assert enum_symbols[0]["location"] == {"uri":uri,"range":{"start":{"line":enum_line,"character":enum_column},"end":{"line":enum_line,"character":enum_column+4}}}, enum_symbols
            assert enum_symbols[1]["location"] == expected_references[0], enum_symbols
            shadow_line = next(i for i, line in enumerate(functions.splitlines()) if line.startswith("async fn shadow"))
            shadow_column = functions.splitlines()[shadow_line].index("return Mode") + len("return ")
            shadow_column = len(functions.splitlines()[shadow_line][:shadow_column].encode("utf-16-le")) // 2
            send(process.stdin, {"jsonrpc":"2.0", "id":29, "method":"textDocument/hover", "params":{"textDocument":{"uri":uri},"position":{"line":shadow_line,"character":shadow_column}}})
            assert receive(process.stdout, process)["result"] is None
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
run_standalone(functions + '\nstruct Local { count: i64, label: string }\nasync fn inspectLocal(id: i64) -> i64 { let item: Local = Local { count: id, label: "x" }; return item.count; }\nasync fn identity(value: Local) -> Local { return value; }\nenum /* π 🪿 */ Mode { cold, warm }\nasync fn chooseMode(id: i64) -> Mode { return Mode.cold; }\nasync fn chooseAgain(id: i64) -> Mode { return Mode.cold; }\nasync fn shadow(id:i64)->i64 { var local=id; if id>0 { let note=local; local=note; } for /* π 🪿 */ turn in 2 { let turnValue=turn; } let Mode=local; return Mode; }\n', support)
server_enum_result = run_profile(
    "enum Mode { cold, warm }\nasync fn loadPair(id:i64)->i64 { let mode=Mode.warm; return echo(id); }\n", support, valid,
    server_functions="enum PrivateMode { hidden }\nserver async fn echo(id:i64)->i64 { let mode=PrivateMode.hidden; return id; }\n")
assert server_enum_result[0]["diagnostics"] == [], server_enum_result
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

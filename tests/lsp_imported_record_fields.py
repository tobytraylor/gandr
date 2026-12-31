#!/usr/bin/env python3
"""B312 imported record field hover/definition proof."""
from pathlib import Path
import json
import os
import select
import subprocess
import tempfile

ROOT = Path(__file__).resolve().parents[1]

def frame(message):
    payload = json.dumps(message, ensure_ascii=False).encode()
    return f"Content-Length: {len(payload)}\r\n\r\n".encode() + payload

def receive(stream):
    assert select.select([stream], [], [], 10)[0], "LSP response timeout"
    headers = {}
    while True:
        line = stream.readline()
        assert line
        if line in (b"\r\n", b"\n"):
            break
        key, value = line.decode().split(":", 1)
        headers[key.lower()] = value.strip()
    size = int(headers["content-length"]); body = b""
    while len(body) < size: body += stream.read(size - len(body))
    return json.loads(body)

def units(text):
    return len(text.encode("utf-16-le")) // 2

with tempfile.TemporaryDirectory(prefix="gandr-lsp-imported-fields-", dir=ROOT / "build") as raw:
    root = Path(raw); package = root / "helpers"; package.mkdir()
    helper = package / "helpers.goose"
    helper.write_bytes(("namespace helpers;\r\n\r\n"
                        "struct Profile { count: i64,\r\n// 🪿\r\n"
                        "label: u8[..16] }\r\n"
                        "enum Mode { cold, warm }\r\n").encode())
    body = ('// 🪿\r\nimport helpers from "helpers";\r\nfn App() {\r\n'
            '    let prefix: string = "π 🪿"; let value = helpers::Profile { label: prefix, count: 1 }; let typedLocal: Local = Local { label: "typed", count: 3 }; signal typedImported: helpers // π 🪿\r\n    :: Profile = helpers::Profile { label: prefix, count: 4 }; let mode = helpers::Mode.cold;\r\n'
            '    let comment = "helpers::Profile.count"; // helpers::Profile.label\r\n'
            '    let note="π 🪿"; let read = value.label; let localRead = typedLocal.label;\r\n'
            '    let local = Local { label: "x", count: 2 }; signal localCount = 1; signal localMemo = localCount + 1; let fixed = 7;\r\n'
            '    fn bumpLocalCount() { localCount++; }\r\n'
            '    return <><p>{value.count}{local.count}{comment}{typedImported.label}{local.label}{localMemo}{fixed}<Shadow /></p><button id="direct" onClick={() => localCount++}>Direct</button><button id="named" onClick={() => bumpLocalCount()}>Named</button></>;\r\n}\r\n'
            'fn Shadow() { let fixed = true; return <span>{fixed}</span>; }\r\n'
            'fn Annotated(local: Local, remote: helpers // π 🪿\r\n'
            '    :: Profile, mode: helpers::Mode) { return <p>{local.count}</p>; }\r\n')
    shared = root / "Shared.gsx"
    shared_body = '// π 🪿\r\nstruct Local { count: i64, label: string }\r\n'
    shared.write_bytes(shared_body.encode())
    body = body.replace('fn App() {', 'import .Shared;\r\nfn App() {')
    source = root / "Main.gsx"; source.write_bytes(body.encode()); uri = source.as_uri()
    before = {p.relative_to(root): p.read_bytes() for p in root.rglob("*") if p.is_file()}
    process = subprocess.Popen([str(ROOT / "build/gsxc"), "--lsp"], cwd=root,
                               stdin=subprocess.PIPE, stdout=subprocess.PIPE,
                               stderr=subprocess.PIPE, bufsize=0)
    try:
        def send(message): process.stdin.write(frame(message)); process.stdin.flush()
        def notification(method, params): send({"jsonrpc":"2.0", "method":method, "params":params})
        def diagnostics():
            while True:
                result = receive(process.stdout)
                if result.get("method") == "textDocument/publishDiagnostics" and result["params"]["uri"] == uri:
                    return result["params"]
        send({"jsonrpc":"2.0", "id":1, "method":"initialize", "params":{"capabilities":{}, "rootUri":root.as_uri()}})
        assert receive(process.stdout)["result"]["capabilities"]["hoverProvider"]
        notification("textDocument/didOpen", {"textDocument":{"uri":uri,"languageId":"gsx","version":1,"text":body}})
        initial_diagnostics = diagnostics(); assert initial_diagnostics["diagnostics"] == [], initial_diagnostics
        signal_row = next(i for i, value in enumerate(body.splitlines()) if "signal localCount" in value)
        signal_line = body.splitlines()[signal_row]
        signal_start = signal_line.index("localCount")
        send({"jsonrpc":"2.0", "id":160, "method":"textDocument/hover", "params":{"textDocument":{"uri":uri},"position":{"line":signal_row,"character":units(signal_line[:signal_start + 2])}}})
        signal_hover = receive(process.stdout)
        assert signal_hover["result"]["contents"]["value"] == "**signal localCount: i64**", signal_hover
        send({"jsonrpc":"2.0", "id":161, "method":"textDocument/definition", "params":{"textDocument":{"uri":uri},"position":{"line":signal_row,"character":units(signal_line[:signal_start + 2])}}})
        signal_definition = receive(process.stdout)["result"]
        assert signal_definition == [{"uri":uri,"range":{"start":{"line":signal_row,"character":units(signal_line[:signal_start])},"end":{"line":signal_row,"character":units(signal_line[:signal_start]) + len("localCount")}}}], signal_definition
        direct_row = next(i for i, value in enumerate(body.splitlines()) if 'onClick={() => localCount++}' in value)
        direct_line = body.splitlines()[direct_row]
        direct_start = direct_line.index("localCount")
        send({"jsonrpc":"2.0", "id":170, "method":"textDocument/hover", "params":{"textDocument":{"uri":uri},"position":{"line":direct_row,"character":units(direct_line[:direct_start + 2])}}})
        direct_hover = receive(process.stdout)
        assert direct_hover["result"]["contents"]["value"] == "**signal localCount: i64**", direct_hover
        send({"jsonrpc":"2.0", "id":171, "method":"textDocument/definition", "params":{"textDocument":{"uri":uri},"position":{"line":direct_row,"character":units(direct_line[:direct_start + 2])}}})
        assert receive(process.stdout)["result"] == [{"uri":uri,"range":{"start":{"line":signal_row,"character":units(signal_line[:signal_start])},"end":{"line":signal_row,"character":units(signal_line[:signal_start]) + len("localCount")}}}]
        callback_row = next(i for i, value in enumerate(body.splitlines()) if "fn bumpLocalCount()" in value)
        callback_line = body.splitlines()[callback_row]
        callback_start = callback_line.index("localCount")
        send({"jsonrpc":"2.0", "id":172, "method":"textDocument/hover", "params":{"textDocument":{"uri":uri},"position":{"line":callback_row,"character":units(callback_line[:callback_start + 2])}}})
        callback_hover = receive(process.stdout)
        assert callback_hover["result"]["contents"]["value"] == "**signal localCount: i64**", callback_hover
        send({"jsonrpc":"2.0", "id":173, "method":"textDocument/definition", "params":{"textDocument":{"uri":uri},"position":{"line":callback_row,"character":units(callback_line[:callback_start + 2])}}})
        assert receive(process.stdout)["result"] == [{"uri":uri,"range":{"start":{"line":signal_row,"character":units(signal_line[:signal_start])},"end":{"line":signal_row,"character":units(signal_line[:signal_start]) + len("localCount")}}}]
        memo_start = signal_line.index("localMemo")
        send({"jsonrpc":"2.0", "id":162, "method":"textDocument/hover", "params":{"textDocument":{"uri":uri},"position":{"line":signal_row,"character":units(signal_line[:memo_start + 2])}}})
        memo_hover = receive(process.stdout)
        assert memo_hover["result"]["contents"]["value"] == "**signal localMemo: i64**", memo_hover
        return_row = next(i for i, value in enumerate(body.splitlines()) if "{value.count}{local.count}" in value)
        return_line = body.splitlines()[return_row]
        read_start = return_line.index("localMemo")
        send({"jsonrpc":"2.0", "id":163, "method":"textDocument/hover", "params":{"textDocument":{"uri":uri},"position":{"line":return_row,"character":units(return_line[:read_start + 2])}}})
        memo_read_hover = receive(process.stdout)
        assert memo_read_hover["result"]["contents"]["value"] == "**signal localMemo: i64**", memo_read_hover
        send({"jsonrpc":"2.0", "id":165, "method":"textDocument/definition", "params":{"textDocument":{"uri":uri},"position":{"line":return_row,"character":units(return_line[:read_start + 2])}}})
        assert receive(process.stdout)["result"] == [{"uri":uri,"range":{"start":{"line":signal_row,"character":units(signal_line[:memo_start])},"end":{"line":signal_row,"character":units(signal_line[:memo_start]) + len("localMemo")}}}]
        fixed_start = return_line.index("fixed")
        fixed_decl_start = signal_line.index("fixed")
        send({"jsonrpc":"2.0", "id":166, "method":"textDocument/hover", "params":{"textDocument":{"uri":uri},"position":{"line":return_row,"character":units(return_line[:fixed_start + 2])}}})
        fixed_hover = receive(process.stdout)
        assert fixed_hover["result"]["contents"]["value"] == "**let fixed: i64**", fixed_hover
        send({"jsonrpc":"2.0", "id":167, "method":"textDocument/definition", "params":{"textDocument":{"uri":uri},"position":{"line":return_row,"character":units(return_line[:fixed_start + 2])}}})
        assert receive(process.stdout)["result"] == [{"uri":uri,"range":{"start":{"line":signal_row,"character":units(signal_line[:fixed_decl_start])},"end":{"line":signal_row,"character":units(signal_line[:fixed_decl_start]) + len("fixed")}}}]
        local_count_decl = {"uri":uri,"range":{"start":{"line":signal_row,"character":units(signal_line[:signal_start])},"end":{"line":signal_row,"character":units(signal_line[:signal_start]) + len("localCount")}}}
        local_count_reads = []
        memo_read_start = signal_line.index("localCount", signal_line.index("localMemo"))
        local_count_reads.append({"uri":uri,"range":{"start":{"line":signal_row,"character":units(signal_line[:memo_read_start])},"end":{"line":signal_row,"character":units(signal_line[:memo_read_start]) + len("localCount")}}})
        callback_count_start = callback_line.index("localCount")
        local_count_reads.append({"uri":uri,"range":{"start":{"line":callback_row,"character":units(callback_line[:callback_count_start])},"end":{"line":callback_row,"character":units(callback_line[:callback_count_start]) + len("localCount")}}})
        local_count_reads.append({"uri":uri,"range":{"start":{"line":direct_row,"character":units(direct_line[:direct_start])},"end":{"line":direct_row,"character":units(direct_line[:direct_start]) + len("localCount")}}})
        local_count_position = {"line":signal_row,"character":units(signal_line[:signal_start + 2])}
        for request_id, position, include, expected in ((174, local_count_position, False, local_count_reads), (175, local_count_position, True, [local_count_decl] + local_count_reads), (178, {"line":direct_row,"character":units(direct_line[:direct_start + 2])}, False, local_count_reads)):
            send({"jsonrpc":"2.0", "id":request_id, "method":"textDocument/references", "params":{"textDocument":{"uri":uri},"position":position,"context":{"includeDeclaration":include}}})
            assert receive(process.stdout)["result"] == expected
        comment_row = next(i for i, value in enumerate(body.splitlines()) if 'let comment = "helpers::Profile.count"' in value)
        comment_line = body.splitlines()[comment_row]
        comment_start = comment_line.index("helpers::Profile") + 2
        send({"jsonrpc":"2.0", "id":164, "method":"textDocument/hover", "params":{"textDocument":{"uri":uri},"position":{"line":comment_row,"character":units(comment_line[:comment_start])}}})
        assert receive(process.stdout)["result"] is None
        shadow_row = next(i for i, text in enumerate(body.splitlines()) if text.startswith("fn Shadow"))
        shadow_line = body.splitlines()[shadow_row]
        shadow_read = shadow_line.index("{fixed}") + 1
        shadow_decl = shadow_line.index("fixed")
        send({"jsonrpc":"2.0", "id":168, "method":"textDocument/hover", "params":{"textDocument":{"uri":uri},"position":{"line":shadow_row,"character":shadow_read + 2}}})
        assert receive(process.stdout)["result"]["contents"]["value"] == "**let fixed: bool**"
        send({"jsonrpc":"2.0", "id":169, "method":"textDocument/definition", "params":{"textDocument":{"uri":uri},"position":{"line":shadow_row,"character":shadow_read + 2}}})
        assert receive(process.stdout)["result"] == [{"uri":uri,"range":{"start":{"line":shadow_row,"character":shadow_decl},"end":{"line":shadow_row,"character":shadow_decl + 5}}}]
        app_fixed_reference = {"uri":uri,"range":{"start":{"line":return_row,"character":units(return_line[:fixed_start])},"end":{"line":return_row,"character":units(return_line[:fixed_start]) + len("fixed")}}}
        shadow_fixed_reference = {"uri":uri,"range":{"start":{"line":shadow_row,"character":units(shadow_line[:shadow_read])},"end":{"line":shadow_row,"character":units(shadow_line[:shadow_read]) + len("fixed")}}}
        send({"jsonrpc":"2.0", "id":176, "method":"textDocument/references", "params":{"textDocument":{"uri":uri},"position":{"line":return_row,"character":units(return_line[:fixed_start + 2])},"context":{"includeDeclaration":False}}})
        assert receive(process.stdout)["result"] == [app_fixed_reference]
        send({"jsonrpc":"2.0", "id":177, "method":"textDocument/references", "params":{"textDocument":{"uri":uri},"position":{"line":shadow_row,"character":shadow_read + 2},"context":{"includeDeclaration":False}}})
        assert receive(process.stdout)["result"] == [shadow_fixed_reference]
        line_no = next(i for i, value in enumerate(body.splitlines()) if "helpers::Profile" in value)
        line = body.splitlines()[line_no]
        count = line.index("count", line.index("Profile"))
        position = {"line": line_no, "character": units(line[:count + 2])}
        send({"jsonrpc":"2.0", "id":2, "method":"textDocument/hover", "params":{"textDocument":{"uri":uri},"position":position}})
        hover = receive(process.stdout)
        assert hover["result"]["contents"]["value"] == "**field helpers::Profile.count: i64**", hover
        annotation_row = next(i for i, value in enumerate(body.splitlines()) if "typedLocal: Local" in value)
        annotation_line = body.splitlines()[annotation_row]
        local_annotation = annotation_line.index("Local", annotation_line.index("typedLocal:") + len("typedLocal:"))
        send({"jsonrpc":"2.0", "id":32, "method":"textDocument/hover", "params":{"textDocument":{"uri":uri},"position":{"line":annotation_row,"character":units(annotation_line[:local_annotation + 2])}}})
        local_annotation_hover = receive(process.stdout)
        assert local_annotation_hover["result"]["contents"]["value"] == "**struct Local { count: i64, label: string }**", local_annotation_hover
        send({"jsonrpc":"2.0", "id":33, "method":"textDocument/definition", "params":{"textDocument":{"uri":uri},"position":{"line":annotation_row,"character":units(annotation_line[:local_annotation + 2])}}})
        local_annotation_definition = receive(process.stdout)["result"]
        assert local_annotation_definition == [{"uri":shared.as_uri(),"range":{"start":{"line":1,"character":7},"end":{"line":1,"character":12}}}], local_annotation_definition
        annotated_row = next(i for i, value in enumerate(body.splitlines()) if value.startswith("fn Annotated"))
        annotated_line = body.splitlines()[annotated_row]
        annotated_local = annotated_line.index("Local", annotated_line.index("local:"))
        send({"jsonrpc":"2.0", "id":41, "method":"textDocument/hover", "params":{"textDocument":{"uri":uri},"position":{"line":annotated_row,"character":units(annotated_line[:annotated_local + 2])}}})
        annotated_local_hover = receive(process.stdout)
        assert annotated_local_hover["result"]["contents"]["value"] == "**struct Local { count: i64, label: string }**", annotated_local_hover
        send({"jsonrpc":"2.0", "id":42, "method":"textDocument/definition", "params":{"textDocument":{"uri":uri},"position":{"line":annotated_row,"character":units(annotated_line[:annotated_local + 2])}}})
        annotated_local_definition = receive(process.stdout)["result"]
        assert annotated_local_definition == [{"uri":shared.as_uri(),"range":{"start":{"line":1,"character":7},"end":{"line":1,"character":12}}}], annotated_local_definition
        annotated_import_row = next(i for i, value in enumerate(body.splitlines()) if ":: Profile," in value)
        annotated_import_line = body.splitlines()[annotated_import_row]
        annotated_import = annotated_import_line.index("Profile")
        send({"jsonrpc":"2.0", "id":43, "method":"textDocument/hover", "params":{"textDocument":{"uri":uri},"position":{"line":annotated_import_row,"character":units(annotated_import_line[:annotated_import + 2])}}})
        annotated_import_hover = receive(process.stdout)
        assert annotated_import_hover["result"]["contents"]["value"] == "**struct helpers::Profile { count: i64, label: string }**", annotated_import_hover
        send({"jsonrpc":"2.0", "id":44, "method":"textDocument/definition", "params":{"textDocument":{"uri":uri},"position":{"line":annotated_import_row,"character":units(annotated_import_line[:annotated_import + 2])}}})
        annotated_import_definition = receive(process.stdout)["result"]
        helper_annotation_lines = helper.read_text().splitlines()
        helper_annotation_row = next(i for i, value in enumerate(helper_annotation_lines) if "struct Profile" in value)
        helper_annotation_line = helper_annotation_lines[helper_annotation_row]
        helper_annotation_start = helper_annotation_line.index("Profile")
        assert annotated_import_definition == [{"uri":helper.as_uri(),"range":{"start":{"line":helper_annotation_row,"character":helper_annotation_start},"end":{"line":helper_annotation_row,"character":helper_annotation_start + len("Profile")}}}], annotated_import_definition
        annotated_mode = annotated_import_line.index("Mode")
        send({"jsonrpc":"2.0","id":51,"method":"textDocument/hover","params":{"textDocument":{"uri":uri},"position":{"line":annotated_import_row,"character":units(annotated_import_line[:annotated_mode + 2])}}})
        assert receive(process.stdout)["result"]["contents"]["value"] == "**enum helpers::Mode**"
        send({"jsonrpc":"2.0","id":52,"method":"textDocument/definition","params":{"textDocument":{"uri":uri},"position":{"line":annotated_import_row,"character":units(annotated_import_line[:annotated_mode + 2])}}})
        annotated_mode_definition = receive(process.stdout)["result"]
        helper_enum_lines = helper.read_text().splitlines()
        helper_enum_row = next(i for i, value in enumerate(helper_enum_lines) if "enum Mode" in value)
        helper_enum_start = helper_enum_lines[helper_enum_row].index("Mode")
        assert annotated_mode_definition == [{"uri":helper.as_uri(),"range":{"start":{"line":helper_enum_row,"character":helper_enum_start},"end":{"line":helper_enum_row,"character":helper_enum_start + len("Mode")}}}], annotated_mode_definition
        imported_alias = annotation_line.index("helpers", annotation_line.index("typedImported:"))
        imported_type_row = next(i for i, value in enumerate(body.splitlines()) if ":: Profile =" in value)
        imported_type_line = body.splitlines()[imported_type_row]
        imported_annotation = imported_type_line.index("Profile")
        send({"jsonrpc":"2.0", "id":34, "method":"textDocument/hover", "params":{"textDocument":{"uri":uri},"position":{"line":imported_type_row,"character":units(imported_type_line[:imported_annotation + 2])}}})
        imported_annotation_hover = receive(process.stdout)
        assert imported_annotation_hover["result"]["contents"]["value"] == "**struct helpers::Profile { count: i64, label: string }**", imported_annotation_hover
        send({"jsonrpc":"2.0", "id":35, "method":"textDocument/definition", "params":{"textDocument":{"uri":uri},"position":{"line":imported_type_row,"character":units(imported_type_line[:imported_annotation + 2])}}})
        imported_annotation_definition = receive(process.stdout)["result"]
        helper_profile_line = next(i for i, value in enumerate(helper.read_text().splitlines()) if "struct Profile" in value)
        helper_profile = helper.read_text().splitlines()[helper_profile_line]; helper_profile_start = helper_profile.index("Profile")
        assert imported_annotation_definition == [{"uri":helper.as_uri(),"range":{"start":{"line":helper_profile_line,"character":helper_profile_start},"end":{"line":helper_profile_line,"character":helper_profile_start + len("Profile")}}}], imported_annotation_definition
        for ident, offset in ((36, imported_alias + 1), (37, annotation_line.index("string") + 1)):
            send({"jsonrpc":"2.0", "id":ident, "method":"textDocument/hover", "params":{"textDocument":{"uri":uri},"position":{"line":annotation_row,"character":units(annotation_line[:offset])}}})
            assert receive(process.stdout)["result"] is None
        send({"jsonrpc":"2.0", "id":3, "method":"textDocument/definition", "params":{"textDocument":{"uri":uri},"position":position}})
        definition = receive(process.stdout)["result"]
        helper_lines = helper.read_text().splitlines()
        helper_line_no = next(i for i, value in enumerate(helper_lines) if "count:" in value)
        helper_line = helper_lines[helper_line_no]
        start = helper_line.index("count")
        assert definition == [{"uri":helper.as_uri(),"range":{"start":{"line":helper_line_no,"character":start},"end":{"line":helper_line_no,"character":start + len("count")}}}], definition
        label = line.index("label")
        send({"jsonrpc":"2.0", "id":4, "method":"textDocument/hover", "params":{"textDocument":{"uri":uri},"position":{"line":line_no,"character":units(line[:label + 2])}}})
        label_hover = receive(process.stdout)
        assert label_hover["result"]["contents"]["value"] == "**field helpers::Profile.label: string**", label_hover
        send({"jsonrpc":"2.0", "id":14, "method":"textDocument/definition", "params":{"textDocument":{"uri":uri},"position":{"line":line_no,"character":units(line[:label + 2])}}})
        label_definition = receive(process.stdout)["result"]
        helper_lines = helper.read_text().splitlines(); label_line_no = next(i for i, value in enumerate(helper_lines) if "label:" in value)
        helper_line = helper_lines[label_line_no]; label_start = helper_line.index("label")
        assert label_definition == [{"uri":helper.as_uri(),"range":{"start":{"line":label_line_no,"character":units(helper_line[:label_start])},"end":{"line":label_line_no,"character":units(helper_line[:label_start]) + len("label")}}}], label_definition
        local_row = next(i for i, value in enumerate(body.splitlines()) if "let local = Local" in value)
        local_line = body.splitlines()[local_row]; local_name_start = local_line.index("Local")
        send({"jsonrpc":"2.0","id":28,"method":"textDocument/hover","params":{"textDocument":{"uri":uri},"position":{"line":local_row,"character":units(local_line[:local_name_start + 2])}}})
        local_hover = receive(process.stdout)
        assert local_hover["result"]["contents"]["value"] == "**struct Local { count: i64, label: string }**", local_hover
        send({"jsonrpc":"2.0","id":29,"method":"textDocument/definition","params":{"textDocument":{"uri":uri},"position":{"line":local_row,"character":units(local_line[:local_name_start + 2])}}})
        local_definition = receive(process.stdout)["result"]
        declaration_line_no = next(i for i, value in enumerate(shared_body.splitlines()) if value.startswith("struct Local"))
        declaration_line = shared_body.splitlines()[declaration_line_no]; declaration_start = declaration_line.index("Local")
        assert local_definition == [{"uri":shared.as_uri(),"range":{"start":{"line":declaration_line_no,"character":units(declaration_line[:declaration_start])},"end":{"line":declaration_line_no,"character":units(declaration_line[:declaration_start]) + len("Local")}}}], local_definition
        local_field_start = local_line.index("count", local_name_start)
        send({"jsonrpc":"2.0","id":30,"method":"textDocument/hover","params":{"textDocument":{"uri":uri},"position":{"line":local_row,"character":units(local_line[:local_field_start + 2])}}})
        local_field_hover = receive(process.stdout)
        assert local_field_hover["result"]["contents"]["value"] == "**field Local.count: i64**", local_field_hover
        send({"jsonrpc":"2.0","id":31,"method":"textDocument/definition","params":{"textDocument":{"uri":uri},"position":{"line":local_row,"character":units(local_line[:local_field_start + 2])}}})
        local_field_definition = receive(process.stdout)["result"]
        field_start = declaration_line.index("count")
        assert local_field_definition == [{"uri":shared.as_uri(),"range":{"start":{"line":declaration_line_no,"character":units(declaration_line[:field_start])},"end":{"line":declaration_line_no,"character":units(declaration_line[:field_start]) + len("count")}}}], local_field_definition
        read_row = next(i for i, value in enumerate(body.splitlines()) if "let read = value.label" in value)
        read_line = body.splitlines()[read_row]
        return_row = next(i for i, value in enumerate(body.splitlines()) if "typedImported.label" in value)
        return_line = body.splitlines()[return_row]
        for request_id, expression, expected_hover, expected_uri, expected_source, expected_name in (
            (38, "value.label", "**field helpers::Profile.label: string**", helper.as_uri(), helper_lines[label_line_no], "label"),
            (40, "typedLocal.label", "**field Local.label: string**", shared.as_uri(), declaration_line, "label"),
        ):
            member_start = read_line.index(expression) + expression.rfind(".") + 1
            receiver_start = read_line.index(expression)
            receiver_name = expression.split(".", 1)[0]
            send({"jsonrpc":"2.0","id":request_id + 7,"method":"textDocument/hover","params":{"textDocument":{"uri":uri},"position":{"line":read_row,"character":units(read_line[:receiver_start + 2])}}})
            receiver_hover = receive(process.stdout)
            expected_receiver = "**value %s: %s**" % (receiver_name, "helpers::Profile" if receiver_name == "value" else "Local")
            assert receiver_hover["result"]["contents"]["value"] == expected_receiver, receiver_hover
            send({"jsonrpc":"2.0","id":request_id + 8,"method":"textDocument/definition","params":{"textDocument":{"uri":uri},"position":{"line":read_row,"character":units(read_line[:receiver_start + 2])}}})
            assert receive(process.stdout)["result"] == []
            send({"jsonrpc":"2.0","id":request_id,"method":"textDocument/hover","params":{"textDocument":{"uri":uri},"position":{"line":read_row,"character":units(read_line[:member_start + 2])}}})
            assert receive(process.stdout)["result"]["contents"]["value"] == expected_hover
            send({"jsonrpc":"2.0","id":request_id + 1,"method":"textDocument/definition","params":{"textDocument":{"uri":uri},"position":{"line":read_row,"character":units(read_line[:member_start + 2])}}})
            member_origin = expected_source.index(expected_name)
            assert receive(process.stdout)["result"] == [{"uri":expected_uri,"range":{"start":{"line":label_line_no if expected_uri == helper.as_uri() else declaration_line_no,"character":units(expected_source[:member_origin])},"end":{"line":label_line_no if expected_uri == helper.as_uri() else declaration_line_no,"character":units(expected_source[:member_origin]) + len(expected_name)}}}]
        imported_reads = []
        for row, text, expression in ((read_row, read_line, "value.label"), (return_row, return_line, "typedImported.label")):
            start = text.index(expression) + expression.index("label")
            imported_reads.append({"uri":uri,"range":{"start":{"line":row,"character":units(text[:start])},"end":{"line":row,"character":units(text[:start]) + len("label")}}})
        label_decl = {"uri":helper.as_uri(),"range":{"start":{"line":label_line_no,"character":units(helper_line[:label_start])},"end":{"line":label_line_no,"character":units(helper_line[:label_start]) + len("label")}}}
        imported_position = read_line.index("value.label") + len("value.")
        for request_id, include, expected in ((55, True, [label_decl] + imported_reads), (56, False, imported_reads)):
            send({"jsonrpc":"2.0","id":request_id,"method":"textDocument/references","params":{"textDocument":{"uri":uri},"position":{"line":read_row,"character":units(read_line[:imported_position + 2])},"context":{"includeDeclaration":include}}})
            assert receive(process.stdout)["result"] == expected
        local_reads = []
        for row, text, expression in ((read_row, read_line, "typedLocal.label"), (return_row, return_line, "local.label")):
            start = text.index(expression) + expression.index("label")
            local_reads.append({"uri":uri,"range":{"start":{"line":row,"character":units(text[:start])},"end":{"line":row,"character":units(text[:start]) + len("label")}}})
        local_position = read_line.index("typedLocal.label") + len("typedLocal.")
        send({"jsonrpc":"2.0","id":57,"method":"textDocument/references","params":{"textDocument":{"uri":uri},"position":{"line":read_row,"character":units(read_line[:local_position + 2])},"context":{"includeDeclaration":False}}})
        assert receive(process.stdout)["result"] == local_reads
        enum_row = next(i for i, value in enumerate(body.splitlines()) if "helpers::Mode.cold" in value)
        enum_line = body.splitlines()[enum_row]; enum_start = enum_line.index("cold")
        enum_position = {"line": enum_row, "character": units(enum_line[:enum_start + 2])}
        send({"jsonrpc":"2.0","id":24,"method":"textDocument/hover","params":{"textDocument":{"uri":uri},"position":enum_position}})
        enum_hover = receive(process.stdout)
        assert enum_hover["result"]["contents"]["value"] == "**enum member helpers::Mode.cold**", enum_hover
        send({"jsonrpc":"2.0","id":25,"method":"textDocument/definition","params":{"textDocument":{"uri":uri},"position":enum_position}})
        enum_definition = receive(process.stdout)["result"]
        helper_lines = helper.read_text().splitlines(); enum_line_no = next(i for i, value in enumerate(helper_lines) if "enum Mode" in value)
        enum_member_start = helper_lines[enum_line_no].index("cold")
        assert enum_definition == [{"uri":helper.as_uri(),"range":{"start":{"line":enum_line_no,"character":enum_member_start},"end":{"line":enum_line_no,"character":enum_member_start + len("cold")}}}], enum_definition
        enum_type_start = enum_line.index("Mode")
        enum_type_position = {"line": enum_row, "character": units(enum_line[:enum_type_start + 2])}
        send({"jsonrpc":"2.0","id":26,"method":"textDocument/hover","params":{"textDocument":{"uri":uri},"position":enum_type_position}})
        enum_type_hover = receive(process.stdout)
        assert enum_type_hover["result"]["contents"]["value"] == "**enum helpers::Mode**", enum_type_hover
        send({"jsonrpc":"2.0","id":27,"method":"textDocument/definition","params":{"textDocument":{"uri":uri},"position":enum_type_position}})
        enum_type_definition = receive(process.stdout)["result"]
        enum_name_start = helper_lines[enum_line_no].index("Mode")
        assert enum_type_definition == [{"uri":helper.as_uri(),"range":{"start":{"line":enum_line_no,"character":enum_name_start},"end":{"line":enum_line_no,"character":enum_name_start + len("Mode")}}}], enum_type_definition
        comment_row = next(i for i, value in enumerate(body.splitlines()) if '"helpers::Profile.count"' in value)
        comment_line = body.splitlines()[comment_row]
        string_field = comment_line.index("count", comment_line.index('"helpers::Profile'))
        comment_field = comment_line.index("label", comment_line.index("// helpers"))
        local_row = next(i for i, value in enumerate(body.splitlines()) if "local.count" in value)
        local_line = body.splitlines()[local_row]
        # Quoted/comment text remains inert; typed member receivers now expose their record type.
        negative_positions = ((5, comment_row, string_field + 1), (6, comment_row, comment_field + 1))
        local_receiver = local_line.index("local.count")
        send({"jsonrpc":"2.0","id":49,"method":"textDocument/hover","params":{"textDocument":{"uri":uri},"position":{"line":local_row,"character":units(local_line[:local_receiver + 2])}}})
        local_receiver_hover = receive(process.stdout)
        assert local_receiver_hover["result"]["contents"]["value"] == "**value local: Local**", local_receiver_hover
        send({"jsonrpc":"2.0","id":50,"method":"textDocument/definition","params":{"textDocument":{"uri":uri},"position":{"line":local_row,"character":units(local_line[:local_receiver + 2])}}})
        assert receive(process.stdout)["result"] == []
        for request_id, row, column in negative_positions:
            send({"jsonrpc":"2.0","id":request_id,"method":"textDocument/hover",
                  "params":{"textDocument":{"uri":uri},"position":{"line":row,"character":units(body.splitlines()[row][:column])}}})
            assert receive(process.stdout)["result"] is None
            send({"jsonrpc":"2.0","id":request_id + 10,"method":"textDocument/definition",
                  "params":{"textDocument":{"uri":uri},"position":{"line":row,"character":units(body.splitlines()[row][:column])}}})
            assert receive(process.stdout)["result"] == []
        missing = line.index("count") + len("count")
        send({"jsonrpc":"2.0","id":7,"method":"textDocument/hover",
              "params":{"textDocument":{"uri":uri},"position":{"line":line_no,"character":units(line[:missing])}}})
        assert receive(process.stdout)["result"] is None
        send({"jsonrpc":"2.0","id":8,"method":"textDocument/hover",
              "params":{"textDocument":{"uri":uri},"position":{"line":line_no,"character":units(line[:line.index("1")])}}})
        assert receive(process.stdout)["result"] is None
        send({"jsonrpc":"2.0","id":9,"method":"shutdown"}); assert receive(process.stdout)["result"] is None
        notification("exit", {}); assert process.wait(timeout=5) == 0
    finally:
        if process.poll() is None: process.kill(); process.wait()
    assert {p.relative_to(root): p.read_bytes() for p in root.rglob("*") if p.is_file()} == before

def run_canonical_example():
    source = ROOT / "examples/tooling/lsp/Records.gsx"
    helper = ROOT / "examples/tooling/lsp/helpers/helpers.goose"
    body = source.read_text()
    uri = source.as_uri()
    process = subprocess.Popen([str(ROOT / "build/gsxc"), "--lsp"], cwd=ROOT,
                               stdin=subprocess.PIPE, stdout=subprocess.PIPE,
                               stderr=subprocess.PIPE, bufsize=0)
    try:
        def send(message): process.stdin.write(frame(message)); process.stdin.flush()
        def notification(method, params): send({"jsonrpc":"2.0", "method":method, "params":params})
        def diagnostics():
            while True:
                result = receive(process.stdout)
                if result.get("method") == "textDocument/publishDiagnostics" and result["params"]["uri"] == uri:
                    return result["params"]
        send({"jsonrpc":"2.0", "id":20, "method":"initialize", "params":{"capabilities":{}, "rootUri":ROOT.as_uri()}})
        assert receive(process.stdout)["result"]["capabilities"]["hoverProvider"]
        notification("textDocument/didOpen", {"textDocument":{"uri":uri,"languageId":"gsx","version":1,"text":body}})
        assert diagnostics()["diagnostics"] == []
        line_no = next(i for i, line in enumerate(body.splitlines()) if "profile.count" in line)
        line = body.splitlines()[line_no]; index = line.index("profile.count") + len("profile.")
        position = {"line":line_no, "character":len(line[:index + 2].encode("utf-16-le")) // 2}
        send({"jsonrpc":"2.0", "id":21, "method":"textDocument/hover", "params":{"textDocument":{"uri":uri},"position":position}})
        hover = receive(process.stdout)
        assert hover["result"]["contents"]["value"] == "**field helpers::Profile.count: i64**", hover
        send({"jsonrpc":"2.0", "id":22, "method":"textDocument/definition", "params":{"textDocument":{"uri":uri},"position":position}})
        definition = receive(process.stdout)["result"]
        helper_line = helper.read_text().splitlines()[6]; start = helper_line.index("count")
        assert definition == [{"uri":helper.as_uri(),"range":{"start":{"line":6,"character":start},"end":{"line":6,"character":start + len("count")}}}], definition
        send({"jsonrpc":"2.0", "id":23, "method":"shutdown"}); assert receive(process.stdout)["result"] is None
        notification("exit", {}); assert process.wait(timeout=5) == 0
    finally:
        if process.poll() is None: process.kill(); process.wait()

run_canonical_example()
print("PASS imported record field hover/definition and canonical Records.gsx")

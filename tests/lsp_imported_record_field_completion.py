#!/usr/bin/env python3
"""B312 imported record-constructor field completion proof."""
from pathlib import Path
import json
import select
import subprocess
import tempfile

ROOT = Path(__file__).resolve().parents[1]

def completion(body, line_number, character, arguments=(), helper_body=None):
    with tempfile.TemporaryDirectory(prefix="gandr-lsp-record-field-", dir=ROOT / "build") as raw:
        root = Path(raw); package = root / "helpers"; package.mkdir()
        (package / "helpers.goose").write_text(helper_body if helper_body is not None else
            "namespace helpers;\r\n\r\nstruct Profile { count: i64, title: u8[..16], label: u8[..16] }\r\n")
        source = root / ("Functions.gsx" if "--async-view" in arguments else "App.gsx")
        source.write_text(body); uri = source.as_uri()
        resolved = []
        for argument in arguments:
            if argument == str(ROOT / "examples/async/capabilities.goose"):
                support = root / "support.goose"; support.write_text((ROOT / "examples/async/capabilities.goose").read_text()); resolved.append(str(support))
            elif argument == "Functions.gsx": resolved.append(str(source))
            else: resolved.append(argument)
        process = subprocess.Popen([str(ROOT / "build/gsxc"), "--lsp", *resolved], cwd=root, stdin=subprocess.PIPE,
                                   stdout=subprocess.PIPE, stderr=subprocess.PIPE, bufsize=0)
        def send(message):
            payload = json.dumps(message, ensure_ascii=False).encode()
            process.stdin.write(f"Content-Length: {len(payload)}\r\n\r\n".encode() + payload); process.stdin.flush()
        def receive():
            assert select.select([process.stdout], [], [], 10)[0], "LSP response timeout"
            headers = {}
            while True:
                part = process.stdout.readline(); assert part, process.stderr.read().decode()
                if part in (b"\r\n", b"\n"): break
                key, value = part.decode().split(":", 1); headers[key.lower()] = value.strip()
            return json.loads(process.stdout.read(int(headers["content-length"])))
        try:
            send({"jsonrpc": "2.0", "id": 1, "method": "initialize", "params": {}})
            while receive().get("id") != 1: pass
            send({"jsonrpc": "2.0", "method": "textDocument/didOpen", "params": {"textDocument": {"uri": uri, "languageId": "gsx", "version": 1, "text": body}}})
            send({"jsonrpc": "2.0", "id": 2, "method": "textDocument/completion", "params": {"textDocument": {"uri": uri}, "position": {"line": line_number, "character": character}}})
            while True:
                result = receive()
                if result.get("id") == 2: break
            send({"jsonrpc": "2.0", "id": 3, "method": "shutdown"})
            while receive().get("id") != 3: pass
            send({"jsonrpc": "2.0", "method": "exit", "params": {}}); assert process.wait(timeout=5) == 0
            return result["result"]
        finally:
            if process.poll() is None: process.kill(); process.wait()

body = ('// 🪿\r\nimport helpers from "helpers";\r\nfn App() { let value = helpers::Profile { count: 1, title: "prior", label: "π 🪿" }; return <p>{value.count}</p>; }\r\n')
line = body.splitlines()[2]
field_start = line.index("label")
cursor = len(line[:field_start + 2].encode("utf-16-le")) // 2
result = completion(body, 2, cursor)
items = [item for item in result["items"] if item["label"] == "label"]
assert len(items) == 1 and items[0]["kind"] == 5, result
item = items[0]; assert item["detail"] == "helpers::Profile.label: string", result
edit = item["textEdit"]
assert edit["newText"] == "label", result
assert edit["range"] == {"start": {"line": 2, "character": len(line[:field_start].encode("utf-16-le")) // 2},
                          "end": {"line": 2, "character": len(line[:field_start + 5].encode("utf-16-le")) // 2}}, result

local_body = ('// 🪿\r\nstruct Local { count: i64, label: string, title: string }\r\n'
              'fn App() { let prefix = "π 🪿"; let value = Local { count: 1, laxxx }; return <p>{value.count}</p>; }\r\n')
local_line = local_body.splitlines()[2]; local_at = local_line.index("laxxx") + 2
local_result = completion(local_body, 2, len(local_line[:local_at].encode("utf-16-le")) // 2)
local_items = [item for item in local_result["items"] if item["label"] == "label"]
assert len(local_items) == 1 and local_items[0]["detail"] == "Local.label: string", local_result
assert local_items[0]["textEdit"]["range"] == {
    "start": {"line": 2, "character": len(local_line[:local_line.index("laxxx")].encode("utf-16-le")) // 2},
    "end": {"line": 2, "character": len(local_line[:local_line.index("laxxx") + 5].encode("utf-16-le")) // 2}}, local_result
local_done = local_body.replace("count: 1, laxxx", 'count: 1, label: "done", ti')
local_done_line = local_done.splitlines()[2]; local_done_at = local_done_line.index("ti") + 2
local_done_result = completion(local_done, 2, len(local_done_line[:local_done_at].encode("utf-16-le")) // 2)
assert any(item["label"] == "title" for item in local_done_result["items"])
assert not any(item["label"] == "label" for item in local_done_result["items"]), local_done_result
declaration = "struct Local { count: i64, la"
assert completion(declaration, 0, len(declaration.encode("utf-16-le")) // 2)["items"] == [], "declarations must not fabricate fields"

for profile_args in (("--async", "--support", str(ROOT / "examples/async/capabilities.goose")),
                     ("--async-view", "--functions", "Functions.gsx", "--support", str(ROOT / "examples/async/capabilities.goose"), "--support-namespace", "async_support")):
    profile_body = ('import helpers from "helpers";\n'
                    'async fn Main(value: i64) -> i64 { let record = helpers::Profile { count: value, title: "prior", label: "π" }; return record.count; }\n')
    profile_line = profile_body.splitlines()[1]; start = profile_line.index("label")
    profile_result = completion(profile_body, 1, len(profile_line[:start + 2].encode("utf-16-le")) // 2, profile_args)
    assert any(item["label"] == "label" and item["kind"] == 5 for item in profile_result["items"]), profile_result

commented = body.replace('label: "π 🪿"', '/* label */: "π 🪿"')
comment_line = commented.splitlines()[2]; comment_at = comment_line.index("/* label */") + len("/* label */")
commented_result = completion(commented, 2, len(comment_line[:comment_at].encode("utf-16-le")) // 2)
assert not any(item["label"] == "label" and item["kind"] == 5 for item in commented_result["items"]), "comments must not fabricate field candidates"
unknown = body.replace("helpers::Profile", "other::Profile")
unknown_line = unknown.splitlines()[2]; unknown_at = unknown_line.index("label") + 2
assert completion(unknown, 2, len(unknown_line[:unknown_at].encode("utf-16-le")) // 2)["items"] == [], "unknown aliases must not fabricate fields"
quoted = body.replace('let value = helpers::Profile { count: 1, title: "prior", label: "π 🪿" };', 'let text = "helpers::Profile { la";')
quoted_line = quoted.splitlines()[2]; quoted_at = quoted_line.index("helpers::Profile") + len("helpers::Profile { la")
assert completion(quoted, 2, len(quoted_line[:quoted_at].encode("utf-16-le")) // 2)["items"] == [], "quoted text must not fabricate fields"
commented_outer = body.replace('let value = helpers::Profile { count: 1, title: "prior", label: "π 🪿" };', '/* helpers::Profile { la */ let value = 1;')
commented_outer_line = commented_outer.splitlines()[2]; commented_outer_at = commented_outer_line.index("helpers::Profile") + len("helpers::Profile { la")
assert not any(item["label"] == "label" and item["kind"] == 5 for item in completion(commented_outer, 2, len(commented_outer_line[:commented_outer_at].encode("utf-16-le")) // 2)["items"]), "comments must not fabricate fields"
rhs = body.replace('count: 1, title:', 'count: la')
rhs_line = rhs.splitlines()[2]; rhs_at = rhs_line.index("count: la") + len("count: la")
assert completion(rhs, 2, len(rhs_line[:rhs_at].encode("utf-16-le")) // 2)["items"] == [], "record values must not be treated as field keys"
later = body.replace('title: "prior", label:', 'title: "prior", la')
later_line = later.splitlines()[2]; later_at = later_line.index("title: \"prior\", la") + len('title: "prior", la')
later_result = completion(later, 2, len(later_line[:later_at].encode("utf-16-le")) // 2)
assert any(item["label"] == "label" and item["kind"] == 5 for item in later_result["items"]), later_result
comment_later = body.replace('title: "prior", label:', 'title: "prior", /* between fields */ la')
comment_later_line = comment_later.splitlines()[2]; comment_later_at = comment_later_line.index("/* between fields */ la") + len("/* between fields */ la")
comment_later_result = completion(comment_later, 2, len(comment_later_line[:comment_later_at].encode("utf-16-le")) // 2)
assert any(item["label"] == "label" and item["kind"] == 5 for item in comment_later_result["items"]), comment_later_result
outside = body.replace('let value = helpers::Profile { count: 1, title: "prior", label: "π 🪿" };', 'let value = helpers::Profile { count: 1, title: "prior", label: "π 🪿" }; let other = call(1, la')
outside_line = outside.splitlines()[2]; outside_at = outside_line.index("call(1, la") + len("call(1, la")
assert completion(outside, 2, len(outside_line[:outside_at].encode("utf-16-le")) // 2)["items"] == [], "closed constructors must not leak fields"
rhs_call = body.replace('count: 1, title:', 'count: call(1, la')
rhs_call_line = rhs_call.splitlines()[2]; rhs_call_at = rhs_call_line.index("call(1, la") + len("call(1, la")
assert completion(rhs_call, 2, len(rhs_call_line[:rhs_call_at].encode("utf-16-le")) // 2)["items"] == [], "nested calls must not fabricate fields"
closing = body.replace('count: 1, label: "π 🪿"', 'count: 1, label: "π 🪿"')
closing_line = closing.splitlines()[2]; closing_at = closing_line.index('};') + 1
assert completion(closing, 2, len(closing_line[:closing_at].encode("utf-16-le")) // 2)["items"] == [], "closing braces must not fabricate fields"
authored = ROOT / "examples/tooling/lsp"
canonical = (authored / "Records.gsx").read_text()
canonical_line, canonical_text = next((i, line) for i, line in enumerate(canonical.splitlines()) if line.lstrip().startswith("label:"))
canonical_cursor = len(canonical_text[:canonical_text.index("label") + 2].encode("utf-16-le")) // 2
canonical_result = completion(canonical, canonical_line, canonical_cursor,
                              helper_body=(authored / "helpers/helpers.goose").read_text())
assert any(item["label"] == "label" and item["kind"] == 5 and item["detail"] == "helpers::Profile.label: string"
           for item in canonical_result["items"]), canonical_result

# Explicit record-typed component props survive completion projection even
# though their bodies are replaced. This does not infer arbitrary locals.
prop_body = ('import helpers from "helpers";\n'
             'struct Local { count: i64, label: string }\n'
             'fn Earlier() { let render = (value) => value; return <p>{render}</p>; }\n'
             'fn ImportedPanel<render:fn()> (profile: helpers::Profile) { let note = "π 🪿"; return <p>{profile.laxxx}</p>; }\n'
             'fn LocalPanel(profile: Local) { let note = "π 🪿"; return <p>{profile.coxxx}</p>; }\n'
             'fn Wrong(profile: i64) { return <p>{profile.laxxx}</p>; }\n'
             'fn App() { return <ImportedPanel profile={helpers::Profile { count: 1, title: "x", label: "x" }} />; }\n')
imported_row = next(i for i, value in enumerate(prop_body.splitlines()) if "ImportedPanel" in value)
imported_line = prop_body.splitlines()[imported_row]
imported_member = imported_line.index("profile.laxxx") + len("profile.la")
imported_at = imported_member
imported_result = completion(prop_body, imported_row, len(imported_line[:imported_at].encode("utf-16-le")) // 2)
imported_items = [item for item in imported_result["items"] if item["label"] == "label"]
assert len(imported_items) == 1 and imported_items[0]["kind"] == 5 and imported_items[0]["detail"] == "helpers::Profile.label: string", imported_result
assert imported_items[0]["textEdit"] == {"range": {"start": {"line": imported_row, "character": len(imported_line[:imported_member - 2].encode("utf-16-le")) // 2}, "end": {"line": imported_row, "character": len(imported_line[:imported_member + 3].encode("utf-16-le")) // 2}}, "newText": "label"}, imported_result

local_row = next(i for i, value in enumerate(prop_body.splitlines()) if "LocalPanel" in value)
local_line = prop_body.splitlines()[local_row]
local_member = local_line.index("profile.coxxx") + len("profile.co")
local_at = local_member
local_result = completion(prop_body, local_row, len(local_line[:local_at].encode("utf-16-le")) // 2)
local_items = [item for item in local_result["items"] if item["label"] == "count"]
assert len(local_items) == 1 and local_items[0]["kind"] == 5 and local_items[0]["detail"] == "Local.count: i64", local_result
assert local_items[0]["textEdit"] == {"range": {"start": {"line": local_row, "character": len(local_line[:local_member - 2].encode("utf-16-le")) // 2}, "end": {"line": local_row, "character": len(local_line[:local_member + 3].encode("utf-16-le")) // 2}}, "newText": "count"}, local_result

for expression in ("missing.la", "profile.child.la"):
    negative = prop_body.replace("profile.laxxx", expression, 1)
    negative_row = next(i for i, value in enumerate(negative.splitlines()) if "ImportedPanel" in value)
    negative_line = negative.splitlines()[negative_row]
    negative_at = negative_line.index(expression) + len(expression)
    negative_result = completion(negative, negative_row, len(negative_line[:negative_at].encode("utf-16-le")) // 2)
    assert negative_result["items"] == [], (expression, negative_result)

wrong_row = next(i for i, value in enumerate(prop_body.splitlines()) if "fn Wrong" in value)
wrong_line = prop_body.splitlines()[wrong_row]
wrong_at = wrong_line.index("profile.laxxx") + len("profile.la")
assert completion(prop_body, wrong_row, len(wrong_line[:wrong_at].encode("utf-16-le")) // 2)["items"] == []

# Callback parameters can shadow a prop; the conservative helper rejects this
# unresolved scope rather than suggesting the prop fields.
shadow = prop_body.replace(
    'fn ImportedPanel<render:fn()> (profile: helpers::Profile) { let note = "π 🪿"; return <p>{profile.laxxx}</p>; }',
    'fn ImportedPanel<render:fn()> (profile: helpers::Profile) { let render = (profile) => profile.la; return <p>{render}</p>; }')
assert shadow != prop_body
shadow_row = next(i for i, value in enumerate(shadow.splitlines()) if "ImportedPanel" in value)
shadow_line = shadow.splitlines()[shadow_row]
shadow_at = shadow_line.index("profile.la") + len("profile.la")
assert completion(shadow, shadow_row, len(shadow_line[:shadow_at].encode("utf-16-le")) // 2)["items"] == []

enum_helper = "namespace helpers;\nenum Mode { cold, warm }\n"
enum_body = ('// 🪿\nimport helpers from "helpers";\n'
             'fn App() { let prefix = "π 🪿"; let mode = helpers::Mode.co; return <p>{mode}</p>; }\n')
enum_line = enum_body.splitlines()[2]; enum_start = enum_line.index("co")
enum_result = completion(enum_body, 2, len(enum_line[:enum_start + 2].encode("utf-16-le")) // 2,
                         helper_body=enum_helper)
enum_items = [item for item in enum_result["items"] if item["label"] == "cold"]
assert len(enum_items) == 1 and enum_items[0]["kind"] == 20 and enum_items[0]["detail"] == "helpers::Mode.cold", enum_result
assert enum_items[0]["textEdit"]["range"] == {
    "start": {"line": 2, "character": len(enum_line[:enum_start].encode("utf-16-le")) // 2},
    "end": {"line": 2, "character": len(enum_line[:enum_start + 2].encode("utf-16-le")) // 2}}, enum_result
unknown_enum = enum_body.replace("helpers::Mode.co", "other::Mode.co")
unknown_line = unknown_enum.splitlines()[2]; unknown_start = unknown_line.index("co")
assert completion(unknown_enum, 2, len(unknown_line[:unknown_start + 2].encode("utf-16-le")) // 2,
                  helper_body=enum_helper)["items"] == []
local_enum_body = 'enum Mode { cold, warm }\nasync fn App(id:i64)->i64 { let prefix="π 🪿"; let mode=Mode.cold; return id; }\n'
local_enum_line = local_enum_body.splitlines()[1]; local_enum_start = local_enum_line.index("cold")
local_enum_args = ("--async", "--support", str(ROOT / "examples/async/capabilities.goose"))
local_enum_result = completion(local_enum_body, 1, len(local_enum_line[:local_enum_start + 2].encode("utf-16-le")) // 2, local_enum_args)
assert len(local_enum_result["items"]) == 1 and local_enum_result["items"][0]["label"] == "cold", local_enum_result
local_enum_item = local_enum_result["items"][0]
assert local_enum_item["kind"] == 20 and local_enum_item["detail"] == "Mode.cold", local_enum_item
assert local_enum_item["textEdit"]["range"] == {
    "start": {"line": 1, "character": len(local_enum_line[:local_enum_start].encode("utf-16-le")) // 2},
    "end": {"line": 1, "character": len(local_enum_line[:local_enum_start+4].encode("utf-16-le")) // 2}}, local_enum_item
unknown_local = local_enum_body.replace("Mode.cold", "Unknown.cold")
unknown_local_line = unknown_local.splitlines()[1]; unknown_local_at = unknown_local_line.index("cold") + 2
assert completion(unknown_local, 1, len(unknown_local_line[:unknown_local_at].encode("utf-16-le")) // 2, local_enum_args)["items"] == []
print("PASS record field and known enum completion: default, async, async-view, local/imported UTF-16 and negative contexts")

#!/usr/bin/env python3
"""Callback and record type feedback uses authored types and source positions."""
from pathlib import Path
import hashlib
import json
import os
import subprocess

ROOT = Path(__file__).resolve().parents[1]
OUT = Path(os.environ.get("GANDR_CALLBACK_DIAGNOSTICS_OUT", ROOT / "build/callback-diagnostics"))
OUT.mkdir(parents=True, exist_ok=True)
COMPILER = ROOT / "scripts/gsxc"
GENERATED = OUT / "generated"

VOID = '''fn Child<onChange: fn(bool)>() { return <button title="é 🪿" onClick={() => onChange(true)}>Go</button>; }
fn App() { signal active = false; fn assign(value:bool) { active = value; } return <Child onChange={assign} />; }
'''
RETURNING = '''fn Child<format: fn(i64) -> bool>() { return <p title="é 🪿">{format(1)}</p>; }
fn App() { fn format(value:i64) -> bool { return value > 0; } return <Child format={format} />; }
'''


def snapshot():
    return {str(p.relative_to(GENERATED)): hashlib.sha256(p.read_bytes()).hexdigest()
            for p in GENERATED.rglob("*") if p.is_file()}


def compile_case(name, text, include=None, extra=(), machine=True):
    source = OUT / f"{name}.gsx"
    source.write_bytes(text.replace("\n", "\r\n").encode())
    command = [str(COMPILER), str(source.resolve()), "--out", str(GENERATED.resolve()),
               "--namespace", "callback_diagnostics_model"]
    if machine:
        command.extend(["--diagnostics", "json"])
    command.extend(extra)
    if include:
        command.extend(["--include", str(include.resolve())])
    result = subprocess.run(command, cwd=ROOT, text=True, capture_output=True, timeout=90,
                            env={**os.environ, "GANDR_REPO_ROOT": str(ROOT), "GANDR_PROJECT_ROOT": str(ROOT)})
    return source, result


_, valid = compile_case("valid", VOID)
assert valid.returncode == 0, valid.stdout + valid.stderr
# Prepare once, then exercise the same compiler without launcher work.
COMPILER = ROOT / "build/gsxc"
_, returning = compile_case("returning-valid", RETURNING)
assert returning.returncode == 0, returning.stdout + returning.stderr
before = snapshot()
ordinary_callback = 'fn Child(onChange: fn()) { return <button onClick={() => onChange()}>Go</button>; }\nfn App() { return <Child onChange={() => {}} />; }\n'
_, ordinary = compile_case("ordinary-callback-prop", ordinary_callback)
assert ordinary.returncode != 0
ordinary_diagnostic = json.loads(ordinary.stdout)
assert ordinary_diagnostic["message"] == "component callback props use angle-bracket syntax: fn Child<onChange: fn()>() (see docs/reference/callbacks.md)"
assert ordinary_diagnostic["location"]["line"] == 1
assert ordinary_diagnostic["location"]["column"] == ordinary_callback.splitlines()[0].index("fn()") + 1
assert ordinary_diagnostic["excerpt"]["caretColumn"] == ordinary_diagnostic["location"]["column"]
assert snapshot() == before
cases = [
    ("argument", VOID.replace("onChange(true)", "onChange(1)"), "1)",
     "callback argument type does not match its fn signature: onChange expects bool, received i64"),
    ("assignment", VOID.replace("active = value", "active = 1"), "active = 1",
     "callback assignment type does not match its signal: active expects bool, received i64"),
    ("text-assignment", VOID.replace("active = value", 'active = "bad"'), 'active = "bad"',
     "callback assignment type does not match its signal: active expects bool, received string"),
    ("return-argument", RETURNING.replace("format(1)", "format(true)"), "true)",
     "callback argument type does not match its fn signature: format expects i64, received bool"),
    ("return-result", RETURNING.replace("return value > 0", "return value"), "value;",
     "returning callback result does not match its fn signature: format expects bool, received i64"),
    ("flush-result", VOID.replace("active = value", "active = flush() { 1 }"), "1 }",
     "flush result type does not match its callback signal: active expects bool, received i64"),
]
cases.extend([
    ("missing-void-argument", VOID.replace("onChange(true)", "onChange()"), "onChange()",
     "callback onChange expects 1 argument, received 0"),
    ("missing-return-argument", RETURNING.replace("format(1)", "format()"), "format()",
     "callback format expects 1 argument, received 0"),
    ("extra-return-argument", RETURNING.replace("format(1)", "format(1, 2)"), "format(1, 2)",
     "callback format expects 1 argument, received 2"),
    ("extra-void-zero-argument", VOID.replace("fn(bool)", "fn()").replace("onChange(true)", "onChange(1)").replace("fn assign(value:bool) { active = value; }", "fn assign() { active = true; }"), "onChange(1)",
     "callback onChange expects 0 arguments, received 1"),
    ("extra-return-zero-argument", RETURNING.replace("fn(i64)", "fn()").replace("fn format(value:i64)", "fn format()").replace("return value > 0", "return true"), "format(1)",
     "callback format expects 0 arguments, received 1"),
])
PROPS = """struct Profile { active: bool }
struct Other { active: bool }
fn Card(active:bool, profile:Profile) { return <p>{active}:{profile.active}</p>; }
fn App() { signal active=false; signal profile=Profile { active:true }; return <Card active={active} profile={profile}/>; }
"""
_, valid_props = compile_case("valid-props", PROPS)
assert valid_props.returncode == 0, valid_props.stdout + valid_props.stderr
before = snapshot()
cases.extend([
    ("prop-type", PROPS.replace("active={active}", "active={1}"), "1}",
     "component prop type does not match its declaration: Card.active expects bool, received i64"),
    ("prop-record", PROPS.replace("profile={profile}", "profile={Other { active:true }}"), "Other { active:true }",
     "component prop type does not match its declaration: Card.profile expects Profile, received Other"),
    ("prop-missing", PROPS.replace(" profile={profile}", ""), "Card active={active}",
     "Card expects props matching its declaration; missing profile"),
    ("callback-signature", VOID.replace("fn assign(value:bool)", "fn assign(value:i64)").replace("active = value", "active = true"), "assign}",
     "callback signature does not match the component declaration: Child.onChange expects fn(bool), received fn(i64)"),
    ("callback-result-signature", RETURNING.replace("fn(i64) -> bool", "fn(i64) -> i64"), "format} />;",
     "callback result signature does not match the component declaration: Child.format expects fn(i64) -> i64, received fn(i64) -> bool"),
    ("duplicate-callback-value-prop",
     'fn Child<value: fn()>(value: i64) { return <p>{value}</p>; }\n'
     'fn App() { return <p>ok</p>; }\n',
     "value: i64", "value prop duplicates callback prop value"),
])
CONTEXT = """fn Consumer() from(active:bool) { return <p>{active}</p>; }
fn Provider(active:i64) { return <Consumer/>; }
fn App() { return <Provider active={1}/>; }
"""
CONTEXT_CALLBACK = """fn Provider<format: fn(bool) -> i64>(children: Children) { return <>{children}</>; }
fn Consumer() from(format: fn(i64) -> i64) { return <p>{format(3)}</p>; }
fn App() { fn project(value:bool) -> i64 { return 1; } return <Provider format={project}><Consumer/></Provider>; }
"""
cases.extend([
    ("context-type", CONTEXT, "active:bool",
     "context value type does not match its declaration: Consumer.active expects bool, received i64"),
    ("context-missing", 'fn Consumer() from(active:bool) { return <p>{active}</p>; }\nfn App() { return <Consumer/>; }\n', "active:bool",
     "missing context value active required by Consumer"),
    ("context-signature", CONTEXT_CALLBACK, "format: fn(i64)",
     "context callback signature does not match its declaration: Consumer.format expects fn(i64) -> i64, received fn(bool) -> i64"),
])
cases.extend([
    ("duplicate-signal", 'fn App() { signal count=0; let title="é 🪿"; signal count=1; return <p>{count}</p>; }\n', "1; return",
     "duplicate binding in App: count"),
    ("duplicate-prop", 'fn Card(active:bool) { signal active=false; return <p>{active}</p>; }\nfn App() { return <Card active={true}/>; }\n', "false;",
     "duplicate binding in Card: active"),
    ("record-field-type", PROPS.replace("signal profile=", 'let note="é 🪿"; signal profile=').replace("active:true", "active:1"), "1 }",
     "record field initializer type mismatch: Profile.active expects bool, received i64"),
    ("record-field-nominal", 'struct Inner { active:bool }\nstruct Other { active:bool }\nstruct Wrapper { profile:Inner }\nfn App() { signal value=Wrapper { profile:Other { active:true } }; return <p>{value.profile.active}</p>; }\n', "Other { active:true }",
     "record field initializer type mismatch: Wrapper.profile expects Inner, received Other"),
    ("record-field-count", 'struct Profile { active:bool, count:i64 }\nfn App() { signal value=Profile { active:true }; return <p>{value.active}</p>; }\n', "Profile { active:true }",
     "record literal must initialize every declared field exactly once: Profile expects 2 fields, received 1"),
    ("record-field-duplicate", 'struct Profile { active:bool, count:i64 }\nfn App() { signal value=Profile { active:true, active:false }; return <p>{value.active}</p>; }\n', "active:false",
     "duplicate field in record literal: Profile.active"),
])
# Field lookup reports the declared record and exact member token, not the root.
RECORD = 'struct Profile { name:string, active:bool }\nfn App() { signal profile=Profile { name:"Ada", active:true }; return <p title="é 🪿">{profile.name}</p>; }\n'
_, valid_record = compile_case("valid-record-reads", RECORD)
assert valid_record.returncode == 0, valid_record.stdout + valid_record.stderr
before = snapshot()
cases.extend([
    ("record-read-name", RECORD.replace("{profile.name}", "{profile.naem}"), "naem}",
     "unknown record field Profile.naem; available fields: name, active"),
    ("record-read-nested", 'struct Profile { name:string, active:bool }\nstruct Wrapper { profile:Profile }\nfn App() { signal value=Wrapper { profile:Profile { name:"Ada", active:true } }; return <p title="é 🪿">{value.profile.naem}</p>; }\n', "naem}",
     "unknown record field Profile.naem; available fields: name, active"),
    ("record-initializer-name", RECORD.replace("active:true", "actiev:true"), "actiev:true",
     "unknown record field Profile.actiev; available fields: name, active"),
])
# Imported records must use their authored qualified type, not a generated name.
package = OUT / "member_data"
package.mkdir(exist_ok=True)
(package / "member_data.goose").write_text("namespace data; enum Mode { cold, warm } struct Profile { count:i64, active:bool }\n")
IMPORTED = 'import data from "./member_data/member_data.goose";\nfn App() { signal profile=data::Profile { count:1, active:true }; return <p title="é 🪿">{profile.count}</p>; }\n'
_, imported_control = compile_case("valid-imported-record", IMPORTED)
assert imported_control.returncode == 0, imported_control.stdout + imported_control.stderr
before = snapshot()
cases.append(("imported-record-read-name", IMPORTED.replace("{profile.count}", "{profile.coutn}"), "coutn}",
              "unknown record field data::Profile.coutn; available fields: count, active"))
cases.append(("unknown-enum-member", 'import data from "./member_data/member_data.goose";\nfn App() { return <p title="é 🪿">{data::Mode.wram}</p>; }\n', "wram}",
              "unknown fieldless enum member data::Mode.wram; available members: data::Mode.cold, data::Mode.warm"))
cases.extend([
    ("duplicate-record-type", 'struct Profile { count:i64 }\nstruct Profile { active:bool }\nfn App() { return <p/>; }\n', "Profile { active",
     "duplicate record type Profile"),
    ("duplicate-record-declaration-field", 'struct Profile { count:i64, count:bool }\nfn App() { return <p/>; }\n', "count:bool",
     "duplicate record field Profile.count"),
    ("record-declaration-field-type", 'struct Profile { count:integer }\nfn App() { return <p/>; }\n', "integer",
     "record fields require i64, bool, string, a fieldless imported enum or a previously declared record; Profile.count received integer"),
])
cases.append(("unknown-callback-handler", VOID.replace("onChange={assign}", "onChange={missing}"), "missing}",
              "unknown callback handler missing"))
cases.append(("duplicate-local-callback", 'fn App() { signal active=false; fn assign(value:bool) { active=value; } fn assign(value:bool) { active=value; } return <p>{active}</p>; }', "assign(value:bool) { active=value; } return", "duplicate local callback assign"))
reports = {}
for name, text, anchor, message in cases:
    source, result = compile_case(name, text)
    assert result.returncode == 1 and not result.stderr, result.stdout + result.stderr
    record = json.loads(result.stdout)
    assert record["message"] == message, record
    expected_code = "GANDR-R005" if name == "context-missing" else None
    assert record["code"] == expected_code, record
    assert anchor in text, (name, anchor)
    offset = text.index(anchor)
    line = text[:offset].count("\n") + 1
    column = len(text[:offset].rsplit("\n", 1)[-1]) + 1
    assert record["location"] == {"file": str(source.resolve()), "line": line,
                                  "column": column, "columnUnit": "unicode-codepoint"}, record
    assert record["excerpt"] == {"text": text.splitlines()[line - 1],
                                 "caretColumn": column, "columnUnit": "unicode-codepoint"}, record
    assert snapshot() == before, "rejection changed the previous valid output"
    assert source.read_bytes() == text.replace("\n", "\r\n").encode()
    if name == "record-read-name":
        _, human = compile_case(name, text, machine=False)
        assert human.returncode == 1 and not human.stdout, human
        assert human.stderr == f"{source.resolve()}:{line}:{column}: {message}\n", human.stderr
        assert snapshot() == before
    reports[name] = record

# A child supplied separately must still point at its own argument expression.
child_text, owner_text = cases[0][1].split("\n", 1)
owner = OUT / "owner.gsx"
owner.write_text(owner_text)
child, result = compile_case("included-child", child_text + "\n", include=owner)
assert result.returncode == 1 and not result.stderr, result.stdout + result.stderr
record = json.loads(result.stdout)
assert record["message"] == cases[0][3], record
assert record["location"]["file"] == str(child.resolve()), record
assert record["location"]["column"] == child_text.index("1)") + 1, record
assert snapshot() == before
reports["included-child"] = record
# Member provenance survives an included component and an async function read.
child_text = 'struct Profile { name:string, active:bool }\nfn Card() { signal profile=Profile { name:"Ada", active:true }; return <p title="é 🪿">{profile.naem}</p>; }\n'
owner.write_text("fn App() { return <Card/>; }\n")
child, result = compile_case("included-record-child", child_text, include=owner)
record = json.loads(result.stdout)
assert result.returncode == 1 and not result.stderr, record
assert record["message"] == "unknown record field Profile.naem; available fields: name, active", record
assert record["location"] == {"file": str(child.resolve()), "line": 2,
                              "column": child_text.splitlines()[1].index("naem}") + 1,
                              "columnUnit": "unicode-codepoint"}, record
assert snapshot() == before
reports["included-record-child"] = record
child_text = '// 🦢\nfn Card() { return <p title="é 🪿" className="x">ok</p>; }\n'
owner.write_text("fn App() { return <Card/>; }\n")
child, result = compile_case("included-class-name", child_text, include=owner)
record = json.loads(result.stdout)
assert result.returncode == 1 and not result.stderr, record
assert record["message"] == "unsupported attribute className", record
assert record["code"] is None, record
assert record["hint"] == "use class for CSS class names", record
assert record["location"] == {"file": str(child.resolve()), "line": 2,
                              "column": child_text.splitlines()[1].index("className") + 1,
                              "columnUnit": "unicode-codepoint"}, record
assert snapshot() == before
assert child.read_bytes() == child_text.replace("\n", "\r\n").encode()
reports["included-class-name"] = record
async_source = 'struct Profile { count:i64, active:bool }\nasync fn App() -> i64 { let profile=Profile { count:1, active:true }; return profile.coutn; }\n'
source, result = compile_case("async-record-read", async_source,
                              extra=("--async", "--support", str(ROOT / "examples/async/capabilities.goose")))
record = json.loads(result.stdout)
assert result.returncode == 1 and not result.stderr, record
assert record["message"] == "unknown record field Profile.coutn; available fields: count, active", record
assert record["location"] == {"file": str(source.resolve()), "line": 2,
                              "column": async_source.splitlines()[1].index("coutn;") + 1,
                              "columnUnit": "unicode-codepoint"}, record
assert snapshot() == before
reports["async-record-read"] = record
(OUT / "diagnostics.json").write_text(json.dumps(reports, indent=2) + "\n")
print("PASS callback/record feedback, unknown members, CRLF/Unicode positions and retained outputs")

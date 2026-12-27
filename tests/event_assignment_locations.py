#!/usr/bin/env python3
"""B084 R003 assignment diagnostics retain the action source location."""
from pathlib import Path
import hashlib
import json
import os
import shutil
import subprocess

ROOT = Path(__file__).resolve().parents[1]
OUT = Path(os.environ.get("GANDR_EVENT_ASSIGNMENT_LOCATIONS_OUT", ROOT / "build/event-assignment-locations"))
COMPILER = ROOT / "scripts/gsxc"
OUT.mkdir(parents=True, exist_ok=True)


def snapshot(path):
    return {
        str(p.relative_to(path)): hashlib.sha256(p.read_bytes()).hexdigest()
        for p in path.rglob("*") if p.is_file()
    }


def compile_source(name, text, out, include=None):
    source = OUT / name
    source.parent.mkdir(parents=True, exist_ok=True)
    source.write_bytes(text.encode("utf-8"))
    args = [str(COMPILER), str(source.resolve()), "--diagnostics", "json", "--out", str(out.resolve())]
    if include is not None:
        args.extend(["--include", str(include.resolve())])
    env = {**os.environ, "GANDR_PROJECT_ROOT": str(ROOT)}
    return source, subprocess.run(args, text=True, capture_output=True, env=env)


def assert_location(result, source, message, code, out, target):
    assert result.returncode == 1 and result.stderr == "", result.stdout + result.stderr
    record = json.loads(result.stdout)
    assert record["message"] == message, record
    assert record["code"] == code, record
    assert record["location"]["file"] == str(source.resolve()), record
    assert record["location"]["columnUnit"] == "unicode-codepoint", record
    text=source.read_bytes().decode("utf-8"); offset=text.index(target); prefix=text[:offset]
    line=prefix.count("\n")+1; expected=len(prefix.rsplit("\n",1)[-1])+1
    assert record["location"]["line"] == line, record
    assert record["location"]["column"] == expected, record
    assert record["excerpt"] == {
        "text": text.splitlines()[line-1],
        "caretColumn": expected,
        "columnUnit": "unicode-codepoint",
    }, record
    assert snapshot(out) == before, "failed compilation changed the prior output tree"


valid = """struct Profile { count: i64 }
fn App() {
    signal value = 0;
    signal profile = Profile { count: 1 };
    ref field: HTMLElement;
    return <>
        <input ref={field}/>
        <button onClick={() => { value++; update(profile) { draft => draft.count += 1; } }}>Go</button>
        <button onClick={() => field.focus()}>Focus</button>
        <button onClick={() => field.blur()}>Blur</button>
    </>;
}
"""
valid_out = OUT / "valid"
valid_source, valid_result = compile_source("valid.gsx", valid, valid_out)
assert valid_result.returncode == 0, valid_result.stdout + valid_result.stderr
COMPILER = ROOT / "build/gsxc"
before = snapshot(valid_out)
assert before, "the valid control must produce compiler artifacts"

readonly = "fn App() { signal value = 0; signal doubled = value * 2; return (<button title=\"é 🦆\" onClick={() => doubled++}>Go</button>); }\n"
readonly_source, readonly_result = compile_source("readonly.gsx", readonly, valid_out)
assert readonly_result.returncode == 1 and readonly_result.stderr == "", readonly_result.stdout + readonly_result.stderr
readonly_record = json.loads(readonly_result.stdout)
assert readonly_record["code"] == "GANDR-R003", readonly_record
assert readonly_record["location"]["file"] == str(readonly_source.resolve()), readonly_record
assert readonly_record["location"]["line"] == 1, readonly_record
assert readonly_record["location"]["columnUnit"] == "unicode-codepoint", readonly_record
readonly_col = readonly.index("doubled++") + 1
assert readonly_record["location"]["column"] == readonly_col, readonly_record
assert readonly_record["excerpt"] == {
    "text": readonly.splitlines()[0],
    "caretColumn": readonly_col,
    "columnUnit": "unicode-codepoint",
}, readonly_record
assert snapshot(valid_out) == before, "readonly compilation changed the prior output tree"
assert readonly_source.read_bytes()==readonly.encode("utf-8")

child = "// Included child\r\nfn Child(value: i64) { return (<button title=\"é 🦆\" onClick={() => value = true}>Go</button>); }\r\n"
caller = "fn App() { return (<Child value={1} />); }\n"
caller_source = OUT / "caller.gsx"
caller_source.write_bytes(caller.encode("utf-8"))
child_source, child_result = compile_source("includedChild.gsx", child, valid_out, include=caller_source)
assert_location(child_result, child_source, "value is not a writable signal; props and memos are read-only", "GANDR-R003", valid_out, "value = true")
assert caller_source.read_bytes() == caller.encode("utf-8"), "caller source changed during compilation"
assert child_source.read_bytes() == child.encode("utf-8"), "included source changed during compilation"

type_bad = "fn App() { signal value = 0; return (<button onClick={() => value = true}>Go</button>); }\n"
type_source, type_result = compile_source("type-mismatch.gsx", type_bad, valid_out)
assert_location(type_result, type_source, "value requires an i64 value", None, valid_out, "value = true")
assert type_source.read_bytes()==type_bad.encode("utf-8")

setter_bad = "fn App() { signal value = 0; return (<button onClick={() => missing()}>Go</button>); }\n"
setter_source, setter_result = compile_source("setter-mismatch.gsx", setter_bad, valid_out)
assert_location(setter_result, setter_source, "missing is not a signal setter in this component", None, valid_out, "missing()")
assert setter_source.read_bytes()==setter_bad.encode("utf-8")

member_message = "direct member writes are not supported in event handlers; for record state use update(source) { draft => ... } on its writable owner where supported; props and derived values are read-only"
for name, action in [("member-assign", "value.count = 2"),
                     ("member-compound", "value.count += 2"),
                     ("member-increment", "value.count++"),
                     ("member-nested", "value.address.city = 2")]:
    text = child.replace("value: i64", "value: Profile").replace("value = true", action)
    member_caller = "struct Address { city: i64 }\nstruct Profile { count: i64, address: Address }\nfn App() { return <Child value={Profile { count: 1, address: Address { city: 1 } }}/>; }\n"
    caller_source.write_text(member_caller)
    source, result = compile_source(name + ".gsx", text, valid_out, include=caller_source)
    assert_location(result, source, member_message, None, valid_out, action)
    assert source.read_bytes() == text.encode("utf-8")
    assert caller_source.read_text() == member_caller

# Unsupported method calls keep their existing ref-operation feedback.
method = 'fn App() { ref field: HTMLElement; return <input ref={field} onFocus={() => field.select()}/>; }\n'
method_source, method_result = compile_source("unsupported-method.gsx", method, valid_out)
assert method_result.returncode == 1 and "supported ref operations are focus() and blur()" in method_result.stdout
assert snapshot(valid_out) == before

print("B084 event assignment locations passed")

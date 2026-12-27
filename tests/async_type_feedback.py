#!/usr/bin/env python3
"""Expected/received feedback for scalar and nominal record mutations."""
from pathlib import Path
import hashlib
import json
import os
import subprocess

ROOT = Path(__file__).resolve().parents[1]
OUT = Path(os.environ.get("GANDR_ASYNC_TYPE_FEEDBACK_OUT", ROOT / "build/async-type-feedback")).resolve()
OUT.mkdir(parents=True, exist_ok=True)
GENERATED = OUT / "generated"
ENV = {**os.environ, "GANDR_REPO_ROOT": str(ROOT), "GANDR_PROJECT_ROOT": str(ROOT)}
COMPILER = ROOT / "scripts/gsxc"
VALID = '''enum Mode { cold, warm }
struct Profile { active:bool }
async fn App(id:i64) -> i64 {
 let mode=Mode.cold; var count=0; var profile=Profile { active:true };
 let label="π 🪿"; let bytes=label.len;
 if true { count = id; } while false { count += 1; }
 for turn in 2 { count += turn; } for turn in 0..2 { count += turn; }
 count = id; profile.active = false; return count;
}
'''


def compile_case(name, text):
    path = OUT / (name + ".gsx")
    path.write_bytes(text.replace("\n", "\r\n").encode())
    result = subprocess.run([str(COMPILER), str(path), "--async", "--support",
                             str(ROOT / "examples/async/capabilities.goose"),
                             "--out", str(GENERATED), "--namespace", "async_type_feedback",
                             "--diagnostics", "json"], cwd=ROOT, env=ENV,
                            capture_output=True, text=True, timeout=120)
    return path, result


def snapshot():
    return {str(p.relative_to(GENERATED)): hashlib.sha256(p.read_bytes()).hexdigest()
            for p in GENERATED.rglob("*") if p.is_file()}


_, result = compile_case("valid", VALID)
assert result.returncode == 0, result.stdout + result.stderr
COMPILER = ROOT / "build/gsxc"
before = snapshot()
assert before
records = {}
for name, text, anchor, message in [
    ("if-condition", VALID.replace("if true", "if mode"), "mode { count",
     "async if condition requires bool, received Mode"),
    ("while-condition", VALID.replace("while false", "while id"), "id { count +=",
     "async while condition requires bool, received i64"),
    ("loop-count", VALID.replace("turn in 2", "turn in true"), "true { count +=",
     "async for loop count requires i64, received bool"),
    ("range-start", VALID.replace("turn in 0..2", "turn in mode..2"), "mode..2",
     "async for range start requires i64, received Mode"),
    ("range-end", VALID.replace("turn in 0..2", "turn in 0..true"), "true { count +=",
     "async for range end requires i64, received bool"),
    ("helper-if-condition", VALID.replace("async fn App", "fn helper(value:i64)->i64 { if value { return 1; } return 0; }\nasync fn App"), "value { return",
     "synchronous helper if condition requires bool, received i64"),
    ("missing-async-return", 'enum Mode { cold, warm }\nasync fn App(id:i64)->Mode { if id>0 { return Mode.cold; } }\n', "App(id",
     "every async function path must return its declared type: App expects Mode"),
    ("missing-helper-return", 'fn helper(value:i64)->string { if value>0 { return "π 🪿"; } }\nasync fn App(id:i64)->i64 { return id; }\n', "helper(value",
     "every synchronous helper path must return its declared type: helper expects string"),
    ("unknown-binding", VALID.replace("return count;", "let value=missing; return value;"), "missing;",
     "unknown async binding; declarations must precede use"),
    ("unknown-function", VALID.replace("async fn App", "async fn helper(id:i64)->i64 { return id; }\nasync fn App").replace("return count;", "return missing(count);"), "missing(count)",
     "unknown async-profile function"),
    ("text-property", VALID.replace("return count;", "return label . length;"), "length;",
     "bounded strings expose len (UTF-8 bytes) only"),
    ("unary-operand", VALID.replace("return count;", "return !id;"), "!id",
     "async unary operator ! expects bool, received i64"),
    ("ordered-enum", VALID.replace("return count;", "return mode < Mode.warm;"), "mode < Mode.warm",
     "async binary operator < requires i64 operands, received Mode"),
    ("binary-operands", VALID.replace("return count;", "return id + true;"), "id + true",
     "async binary operator + requires matching operands: left i64, right bool"),
    ("conditional-test", VALID.replace("return count;", "return 1 ? id : id;"), "1 ?",
     "async conditional test requires bool, received i64"),
    ("conditional-branches", VALID.replace("return count;", "return true ? id : true;"), "true ? id : true",
     "async conditional branches must match: true branch i64, false branch bool"),
    ("unreachable", VALID.replace("return count;", "return count; let later=id;"), "let later",
     "unreachable statements after return"),
    ("scalar", VALID.replace("count = id", "count = true"), "count = true",
     "mutable local assignment type mismatch: count expects i64, received bool"),
    ("record", VALID.replace("profile.active = false", "profile.active = 1"), "profile.active = 1",
     "mutable record field assignment type mismatch: profile.active expects bool, received i64"),
    ("record-path", 'struct Child { count:i64 }\nstruct Profile { child:Child }\nasync fn App(id:i64)->i64 { var profile=Profile { child:Child { count:1 } }; let note="é 🪿"; profile . child   . coutn = id; return id; }\n', "coutn =",
     "unknown record field Child.coutn; available fields: count"),
    ("scalar-path", VALID.replace("profile.active = false", "profile . active . missing = false"), "active . missing",
     "nested record paths require record-valued intermediate fields; received bool"),
    ("duplicate-parameter", 'async fn App(id:i64, id:bool)->i64 { return 1; }\n', "id:bool",
     "duplicate async local or parameter: id in App"),
    ("duplicate-local", VALID.replace("count = id;", "let count = id;"), "count = id;",
     "duplicate async local or parameter: count"),
    ("unknown-write", VALID.replace("count = id;", "missing = id;"), "missing = id;",
     "unknown mutable local missing; declare var before assigning it"),
    ("initializer-type", VALID.replace("active:true", "active:1"), "1 };",
     "async record field initializer type mismatch: Profile.active expects bool, received i64"),
    ("initializer-count", VALID.replace("Profile { active:true }", "Profile {}"), "Profile {};",
     "record literal must initialize every declared field exactly once: Profile expects 1 field, received 0"),
    ("initializer-name", VALID.replace("active:true", "actiev:true"), "actiev:true",
     "unknown record field Profile.actiev; available fields: active"),
    ("initializer-duplicate", 'struct Profile { active:bool, count:i64 }\nasync fn App(id:i64)->i64 { let profile=Profile { active:true, active:false }; return id; }\n', "active:false",
     "duplicate field in async record literal: Profile.active"),
    ("enum-member", 'enum Mode { cold, warm }\nasync fn App(id:i64)->Mode { let note="é 🪿"; return Mode.wram; }\n', "wram;",
     "unknown fieldless enum member Mode.wram; available members: Mode.cold, Mode.warm"),
    ("duplicate-enum-type", 'enum Mode { cold }\nenum Mode { warm }\nasync fn App(id:i64)->Mode { return Mode.cold; }\n', "Mode { warm",
     "duplicate enum type Mode"),
    ("enum-record-collision", 'enum State { ready }\nstruct State { count:i64 }\nasync fn App(id:i64)->i64 { var value:State = State { count:id }; return value.count; }\n', "State { count", "duplicate record type State"),
    ("record-enum-collision", 'struct State { count:i64 }\nenum State { ready }\nasync fn App(id:i64)->i64 { var value:State = State { count:id }; return value.count; }\n', "State { ready", "duplicate enum type State"),
    ("duplicate-enum-member", 'enum Mode { cold, cold }\nasync fn App(id:i64)->Mode { return Mode.cold; }\n', "cold }",
     "duplicate enum member Mode.cold"),
]:
    path, result = compile_case(name, text)
    assert result.returncode == 1 and not result.stderr, result.stdout + result.stderr
    record = json.loads(result.stdout)
    assert record["message"] == message, record
    if name == "unknown-binding":
        assert record["hint"] == "available bindings: id, mode, count, profile, label, bytes", record
    if name == "unknown-function":
        assert record["hint"] == "declared callable functions: helper", record
    offset = text.index(anchor)
    line = text[:offset].count("\n") + 1
    column = len(text[:offset].rsplit("\n", 1)[-1]) + 1
    assert record["location"] == {"file": str(path), "line": line, "column": column,
                                  "columnUnit": "unicode-codepoint"}, record
    assert snapshot() == before
    assert path.read_bytes() == text.replace("\n", "\r\n").encode()
    records[name] = record
(OUT / "diagnostics.json").write_text(json.dumps(records, indent=2) + "\n")
print("PASS async scalar/record mutation expected/received diagnostics")

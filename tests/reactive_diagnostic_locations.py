#!/usr/bin/env python3
"""B084: reactive repair locations retain authored provenance and valid output."""
from pathlib import Path
import hashlib
import json
import os
import subprocess

ROOT = Path(__file__).resolve().parents[1]
COMPILER = ROOT / "scripts/gsxc"
OUT = Path(os.environ.get("GANDR_REACTIVE_DIAGNOSTICS_OUT", ROOT / "build/reactive-diagnostic-locations")).resolve()
OUT.mkdir(parents=True, exist_ok=True)
GENERATED = OUT / "generated"
ENV = dict(os.environ, GANDR_PROJECT_ROOT=str(ROOT))


def snapshot(directory):
    return {
        str(p.relative_to(directory)): hashlib.sha256(p.read_bytes()).hexdigest()
        for p in directory.rglob("*") if p.is_file()
    }


def compile_source(source, include=None, machine=True):
    command = [str(COMPILER), str(source), "--out", str(GENERATED),
               "--namespace", "reactive_diagnostic_model"]
    if machine:
        command += ["--diagnostics", "json"]
    if include:
        command += ["--include", str(include)]
    return subprocess.run(command, cwd=ROOT, env=ENV, text=True, capture_output=True)


valid = OUT / "valid.gsx"
valid.write_text('fn App() { /* π 🪿 */ signal label="π 🪿"; signal count = 1; signal doubled = count * 2; '
                 'let snapshot = untrack(count); return (<p class={["count", { active: count > 0 }]}>{count} {doubled} {snapshot} {count / (snapshot + 1)} {label.len} {count > 0 ? count : snapshot}</p>); }\n')
accepted = compile_source(valid)
assert accepted.returncode == 0, accepted.stdout + accepted.stderr
COMPILER = ROOT / "build/gsxc"
valid.write_text('fn Child<project: fn(i64) -> i64>(seed:i64) from(enabled:bool) { return <p>{seed} {enabled} {project(seed)}</p>; }\n'
                 'fn Provider(enabled:bool, children:Children) { return <>{children}</>; }\n'
                 'fn App() { signal count=1; fn project(value:i64)->i64 { return value+1; } '
                 'return <Provider enabled={true}><Child seed={count} project={project}/></Provider>; }\n')
accepted_values = compile_source(valid)
assert accepted_values.returncode == 0, accepted_values.stdout + accepted_values.stderr
comma_source = valid.read_text().replace("(seed:i64)", "(seed:i64,)").replace("children:Children)", "children:Children,)").replace("project(seed)", "project(seed,)")
valid.write_text(comma_source)
comma_values = compile_source(valid)
assert comma_values.returncode == 0, comma_values.stdout + comma_values.stderr
before = snapshot(GENERATED)
assert before and (GENERATED / "reactive_diagnostic_model.goose").is_file()

cases = [
    ("getter", False, "GANDR-R001", "count()",
     'fn App() { signal count = 0; return (<p title="é 🦢">{count()}</p>); }\r\n'),
    ("memo-getter", True, "GANDR-R001", "doubled(1)",
     '// included file\r\nfn Child() { signal count = 0; signal doubled = count * 2; '
     'return (<p title="é 🦢">{doubled(1)}</p>); }\r\n'),
    ("tracked-let", False, "GANDR-R002", "count * 2",
     'fn App() {\r\n signal count = 0; let title = "é 🦢"; let doubled =\r\n'
     ' count * 2; return (<p>{doubled}</p>);\r\n}\r\n'),
    ("included-tracked-let", True, "GANDR-R002", "untrack(count) + count",
     '// included file\r\nfn Child() { signal count = 0; let title = "é 🦢"; '
     'let doubled = untrack(count) + count; return (<p>{doubled}</p>); }\r\n'),
    ("prop-getter", True, None, "seed()",
     '// included value\r\nfn Child(seed:i64) { return <p title="é 🦢">{seed()}</p>; }\r\n'),
    ("prop-call-argument", False, None, "seed(1)",
     'fn Child(seed:i64) { return <p title="é 🦢">{seed(1)}</p>; }\r\n'
     'fn App() { return <Child seed={1}/>; }\r\n'),
    ("context-getter", True, None, "seed()",
     '// included context\r\nfn Child() from(seed:i64) { return <p title="é 🦢">{seed()}</p>; }\r\n'),
    ("context-call-argument", False, None, "seed(1)",
     'fn Child() from(seed:i64) { return <p title="é 🦢">{seed(1)}</p>; }\r\n'
     'fn Provider(seed:i64) { return <Child/>; }\r\n'
     'fn App() { return <Provider seed={1}/>; }\r\n'),
    ("unclosed-comment", False, None, "/* unfinished", 'fn App() { let label="π 🪿"; /* unfinished\r\n return <p>{label}</p>; }\r\n'),
    ("unknown-binding", False, None, "missing", 'fn App() { signal count = 0; return <p title="é 🦢">{missing}</p>; }\r\n'),
    ("text-property", True, None, "length}",
     '// included string\r\nfn Child() { signal label="π 🪿"; return <p title="é 🦢">{label . length}</p>; }\r\n'),
    ("list-property", False, None, "length}",
     'struct Row { count:i64 }\r\nfn App() { signal rows=[Row { count:1 }]; return <p title="é 🦢">{rows . length}</p>; }\r\n'),
    ("unary-bool", True, None, "!1",
     '// included operator\r\nfn Child() { return <p title="é 🦢">{!1}</p>; }\r\n'),
    ("unary-integer", False, None, "-true",
     'fn App() { return <p title="é 🦢">{-true}</p>; }\r\n'),
    ("binary-type", True, None, "1 + true",
     '// included binary\r\nfn Child() { return <p title="é 🦢">{1 + true}</p>; }\r\n'),
    ("logical-type", False, None, "1 && 2",
     'fn App() { return <p title="é 🦢">{1 && 2}</p>; }\r\n'),
    ("record-operator", False, None, "profile == profile",
     'struct Profile { active:bool }\r\nfn App() { signal profile=Profile { active:true }; return <p title="é 🦢">{profile == profile}</p>; }\r\n'),
    ("conditional-test", False, None, "1 ? 2 : 3",
     'fn App() { return <p title="é 🦢">{1 ? 2 : 3}</p>; }\r\n'),
    ("conditional-branches", True, None, "true ? 1 : false",
     '// included conditional\r\nfn Child() { return <p title="é 🦢">{true ? 1 : false}</p>; }\r\n'),
    ("class-condition", True, None, "1 }}",
     '// included class\r\nfn Child() { return <p title="é 🦢" class={{ active: 1 }}>Label</p>; }\r\n'),
    ("class-item", False, None, "1,",
     'fn App() { return <p title="é 🦢" class={[1, "label"]}>Label</p>; }\r\n'),
    ("required-type", True, None, "1}",
     '// included form\r\nfn Child() { return <input title="é 🦢" type="text" required={1}/>; }\r\n'),
    ("boolean-literal", False, None, '"false"',
     'fn App() { return <button title="é 🦢" disabled="false">Save</button>; }\r\n'),
    ("flush-result-bool", True, None, "true }",
     '// included flush\r\nfn Child() { signal seen=0; return <button title="é 🦢" onClick={() => { seen = flush() { true }; }}>Save</button>; }\r\n'),
    ("flush-result-text", False, None, "1 }",
     'fn App() { signal seen="prior"; return <button title="é 🦢" onClick={() => { seen = flush() { 1 }; }}>Save</button>; }\r\n'),
    ("zero-divisor", False, None, "0}",
     'fn App() { return <p title="é 🦢">{1 / 0}</p>; }\r\n'),
    ("negative-zero-divisor", True, None, "-0}",
     '// included divisor\r\nfn Child() { return <p title="é 🦢">{1 % -0}</p>; }\r\n'),
]
expected_messages = {
    "text-property": "bounded strings currently expose len (UTF-8 bytes) only",
    "list-property": "collection fields currently support len only",
    "unclosed-comment": "unterminated block comment",
    "unknown-binding": "unknown binding missing; declarations must precede their uses",
    "zero-divisor": "division or remainder by literal zero is not supported",
    "negative-zero-divisor": "division or remainder by literal zero is not supported",
    "unary-bool": "! requires bool, received i64",
    "unary-integer": "- requires i64, received bool",
    "binary-type": "incompatible operands for +: i64, bool",
    "logical-type": "incompatible operands for &&: i64, i64",
    "record-operator": "record/collection operators are not supported; read a scalar field",
    "conditional-test": "conditional test requires bool, received i64",
    "conditional-branches": "conditional branches must match: true branch i64, false branch bool",
    "class-condition": "conditional class values must be boolean: active expects bool, received i64",
    "class-item": "class arrays may contain strings and class objects",
    "required-type": "boolean attribute type mismatch: required expects bool, received i64",
    "boolean-literal": "boolean attribute type mismatch: disabled expects bool, received string",
    "flush-result-bool": "flush result type does not match its target signal: seen expects i64, received bool",
    "flush-result-text": "flush result type does not match its target signal: seen expects string, received i64",
}
callers = {
    "prop-getter": "fn App() { return <Child seed={1}/>; }\n",
    "context-getter": "fn Provider(seed:i64) { return <Child/>; }\nfn App() { return <Provider seed={1}/>; }\n",
}
records = {}
for name, included, code, target, body in cases:
    directory = OUT / name
    directory.mkdir(exist_ok=True)
    source = directory / ("shared space.gsx" if included else "main.gsx")
    source.write_bytes(body.encode("utf-8"))
    main = directory / "caller.gsx" if included else source
    if included:
        main.write_text(callers.get(name, "fn App() { return (<Child />); }\n"))
    sources_before = snapshot(directory)
    result = compile_source(main, source if included else None)
    assert result.returncode == 1 and result.stderr == "", (name, result.stdout, result.stderr)
    record = json.loads(result.stdout)
    prefix = body[:body.index(target)]
    line = prefix.count("\n") + 1
    column = len(prefix.rsplit("\n", 1)[-1]) + 1
    assert record["code"] == code, record
    assert record["location"] == {
        "file": str(source), "line": line, "column": column,
        "columnUnit": "unicode-codepoint",
    }, record
    assert record["excerpt"] == {
        "text": body.splitlines()[line - 1], "caretColumn": column,
        "columnUnit": "unicode-codepoint",
    }, record
    if code is not None:
        assert record["help"] == {"path": f"docs/diagnostics/{code}.md"}, record
    else:
        assert "help" not in record, record
        if name != "unknown-binding":
            assert "hint" not in record, record
    if code == "GANDR-R001":
        binding = target.split("(", 1)[0]
        assert record["message"] == f"reactive binding {binding} is not callable; use the bare name {binding}", record
        assert record["hint"] == "use the bare signal name; signals are first-class reads", record
    elif code == "GANDR-R002":
        assert record["message"] == "reactive let initializer requires signal; use untrack(...) for a constant snapshot", record
        assert record["hint"] == "use signal for a tracked value, or untrack(...) for an intentional snapshot", record
    else:
        assert record["message"] == expected_messages.get(name, "prop seed is a value, not a signal getter"), record
        if name == "unknown-binding":
            assert record["hint"] == "available bindings: count", record
    human = compile_source(main, source if included else None, machine=False)
    assert human.returncode == 1 and human.stdout == "", human
    hint = f" [{record['hint']}]" if record.get("hint") else ""
    assert human.stderr == f"{source}:{line}:{column}: {record['message']}{hint}\n", human.stderr
    assert snapshot(GENERATED) == before, f"{name}: rejected compilation changed generated output"
    assert snapshot(directory) == sources_before, f"{name}: compiler changed authored source"
    records[name] = record

(OUT / "diagnostics.json").write_text(json.dumps(records, indent=2, ensure_ascii=False) + "\n")
print("PASS reactive, value-call and typed-expression locations, text/JSON parity, included CRLF/Unicode and output preservation")

#!/usr/bin/env python3
"""Focused B084 structured diagnostic contract checks."""
from pathlib import Path
import json
import os
import subprocess
import shutil

ROOT = Path(__file__).resolve().parents[1]
COMPILER = ROOT / "scripts" / "gsxc"
SCRATCH = ROOT / "build" / "diagnostics"
SCRATCH.mkdir(parents=True, exist_ok=True)

def run(*args):
    env = dict(os.environ)
    env["GANDR_PROJECT_ROOT"] = str(ROOT)
    return subprocess.run([str(COMPILER), *map(str, args)], text=True,
                          capture_output=True, env=env)

def source(name, text):
    path = SCRATCH / name
    path.write_bytes(text.encode("utf-8"))
    return path

bad = source("unknown.gsx", "fn App() { return (<p>{missing}</p>); }\n")
plain = run(bad, "--out", SCRATCH / "plain")
assert plain.returncode == 1 and "unknown binding" in plain.stderr and plain.stdout == ""
machine = run(bad, "--diagnostics", "json", "--out", SCRATCH / "json")
assert machine.returncode == 1 and machine.stderr == ""
record = json.loads(machine.stdout)
assert record["format"] == 1 and record["severity"] == "error"
assert "unknown binding" in record["message"]
assert record["location"]["file"].endswith("unknown.gsx")
assert record["location"]["line"] == 1 and record["location"]["column"] == 24
assert record["location"]["columnUnit"] == "unicode-codepoint"
assert record["excerpt"]["caretColumn"] == 24
assert record["code"] is None

unknown_unicode = source("unknown-unicode.gsx", "fn App() {\r\n  return (<p>é 🦆 {missing}</p>);\r\n}\r\n")
unicode_record = json.loads(run(unknown_unicode, "--diagnostics", "json", "--out", SCRATCH / "unknown-unicode").stdout)
unknown_line = "  return (<p>é 🦆 {missing}</p>);"
assert unicode_record["location"]["line"] == 2
assert unicode_record["location"]["column"] == unknown_line.index("missing") + 1
assert unicode_record["location"]["columnUnit"] == "unicode-codepoint"
assert unicode_record["excerpt"] == {"text": unknown_line, "caretColumn": unknown_line.index("missing") + 1, "columnUnit": "unicode-codepoint"}

early = run(bad, "--unknown", "--diagnostics", "json", "--out", SCRATCH / "early")
assert early.returncode == 1 and early.stderr == "" and json.loads(early.stdout)["format"] == 1
duplicate = run(bad, "--diagnostics", "json", "--diagnostics", "text", "--out", SCRATCH)
assert duplicate.returncode == 1 and duplicate.stderr == "" and "diagnostics" in json.loads(duplicate.stdout)["message"]
for args in (("--diagnostics",), ("--diagnostics", "yaml")):
    invalid = run(bad, *args, "--out", SCRATCH)
    assert invalid.returncode == 1 and "diagnostics" in invalid.stderr
help_result = run("--help")
assert help_result.returncode == 0 and "--diagnostics text|json" in help_result.stdout

crlf = source("crlf.gsx", "fn App() {\r\n  return (<p></div>);\r\n}\r\n")
lf = source("lf.gsx", "fn App() {\n  return (<p></div>);\n}\n")
crlf_record = json.loads(run(crlf, "--diagnostics", "json", "--out", SCRATCH / "crlf").stdout)
lf_record = json.loads(run(lf, "--diagnostics", "json", "--out", SCRATCH / "lf").stdout)
assert crlf_record["location"]["line"] == lf_record["location"]["line"]
assert crlf_record["location"]["column"] == lf_record["location"]["column"]
assert crlf_record["location"]["columnUnit"] == "unicode-codepoint"
columns=[]
for label, glyph in [('ascii','x'),('accent','é'),('nonbmp','🦆')]:
    value=source(label+'.gsx', 'fn App() { return (<p>'+glyph+'</div>); }\n')
    result=run(value,'--diagnostics','json','--out',SCRATCH/label)
    assert result.returncode==1 and result.stderr==''
    location=json.loads(result.stdout)['location']
    assert location['columnUnit']=='unicode-codepoint'
    columns.append((location['line'],location['column']))
assert columns[0]==columns[1]==columns[2], columns

for label, body, fragment in [
    ('getter','signal count = 0; return (<p>{count()}</p>);','bare signal name'),
    ('tracked-let','signal count = 0; let twice = count * 2; return (<p>{twice}</p>);','untrack'),
    ('readonly','signal count = 0; signal twice = count * 2; return (<button onClick={() => twice++}>Go</button>);','writable signal'),
]:
    value=source(label+'.gsx','fn App() { '+body+' }\n')
    result=run(value,'--diagnostics','json','--out',SCRATCH/label)
    assert result.returncode==1 and result.stderr==''
    diagnostic=json.loads(result.stdout)
    assert fragment in diagnostic['hint'], diagnostic
    expected_codes = {'getter': 'GANDR-R001', 'tracked-let': 'GANDR-R002', 'readonly': 'GANDR-R003'}
    assert diagnostic['code'] == expected_codes[label], diagnostic

include = source("bad-include.gsx", "fn Broken( { return (<p>bad</p>); }\n")
main = source("include-main.gsx", "fn App() { return (<p>Hello</p>); }\n")
included = json.loads(run(main, "--include", include, "--diagnostics", "json", "--out", SCRATCH / "include").stdout)
assert included["location"]["file"].endswith("bad-include.gsx")

def successful(name, *args):
    out = SCRATCH / name
    if out.exists(): shutil.rmtree(out)
    result = run(*args, "--diagnostics", "json", "--out", out)
    assert result.returncode == 0 and result.stdout == "" and result.stderr == ""
    manifest = json.loads((out / "manifest.json").read_text())
    assert (out / "client.goose").is_file() and any(out.glob("*.goose"))
    return manifest
assert "fields" in successful("default", ROOT / "examples/reactivity/Minimal.gsx")
async_manifest = successful("async", ROOT / "examples/async/Parallel.gsx", "--async", "--support", ROOT / "examples/async/capabilities.goose")
assert async_manifest["profile"] == "scalar-async"
async_view_manifest = successful("async-view", ROOT / "examples/async/Signals.gsx", "--async-view", "--functions", ROOT / "examples/async/Parallel.gsx", "--support", ROOT / "examples/async/signal-capabilities.goose")
assert async_view_manifest["profile"] == "async-view-v1"
collection_manifest = successful("collections", ROOT / "tests/fixtures/collections/table/App.gsx", "--collections", "--support", ROOT / "tests/fixtures/collections/table/data.goose")
assert collection_manifest["profile"] == "client-collections"

for name, option in (("bad-functions.gsx", "--functions"), ("bad-server.gsx", "--server-functions")):
    bad_file = source(name, ("async" if name.startswith("bad-functions") else "server async") + " fn Broken( {\n")
    args = [ROOT / "examples/async/Signals.gsx", "--async-view", "--functions", ROOT / "examples/async/Parallel.gsx", option, bad_file, "--support", ROOT / "examples/async/signal-capabilities.goose"]
    attributed = json.loads(run(*args, "--diagnostics", "json", "--out", SCRATCH / name).stdout)
    assert attributed["location"]["file"].endswith(name)

print("B084 diagnostics checks passed")

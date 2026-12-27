#!/usr/bin/env python3
"""Focused B225 checks for located component/prop diagnostics."""
from pathlib import Path
import json
import os
import subprocess
import tempfile

ROOT = Path(__file__).resolve().parents[1]
COMPILER = ROOT / "scripts/gsxc"
ENV = {**os.environ, "GANDR_PROJECT_ROOT": str(ROOT), "GANDR_REPO_ROOT": str(ROOT)}


def run(source: str, mode: str | None = None, include: str | None = None):
    with tempfile.TemporaryDirectory(prefix="gandr-b225-") as directory:
        root = Path(directory)
        source_path = root / "case.gsx"
        source_path.write_text(source, encoding="utf-8")
        command = [str(COMPILER), str(source_path)]
        if include:
            include_path = root / "shared.gsx"
            include_path.write_text(include, encoding="utf-8")
            command += ["--include", str(include_path)]
        if mode:
            command += ["--diagnostics", mode]
        command += ["--out", str(root / "out")]
        return subprocess.run(command, cwd=ROOT, env=ENV, capture_output=True, text=True)


component = "fn App() {\n    return (<Missing value={1} />);\n}\n"
text = run(component)
assert text.returncode == 1
assert f"{text.args[1]}:2:14: unknown component Missing" in text.stderr
assert "supported components: App" in text.stderr
COMPILER = ROOT / "build/gsxc"  # Reuse the prepared compiler for remaining queries.

machine = run(component, "json")
assert machine.returncode == 1
diagnostic = json.loads(machine.stdout)
assert diagnostic["message"] == "unknown component Missing"
assert diagnostic["location"]["line"] == 2
assert diagnostic["location"]["column"] == 14
assert diagnostic["location"]["columnUnit"] == "unicode-codepoint"
assert diagnostic["hint"] == "supported components: App"
assert diagnostic["code"] == "GSX001"

prop = (
    "fn Child(seed: i64) { return (<p>{seed}</p>); }\n"
    "fn App() { return (<Child wrong={1} />); }\n"
)
machine = run(prop, "json")
assert machine.returncode == 1
diagnostic = json.loads(machine.stdout)
assert diagnostic["message"] == "unknown prop wrong on Child"
assert diagnostic["location"]["line"] == 2
assert diagnostic["location"]["column"] == prop.splitlines()[1].index("wrong") + 1
assert diagnostic["hint"] == "supported props: seed"
assert diagnostic["code"] == "GSX002"

# Trivia after '<' and before an attribute must not move the diagnostic onto
# whitespace or a comment; report the authored identifier token itself.
spaced_component = "fn App() { return (<  /* π 🪿 */ Missing value={1} />); }\n"
machine = run(spaced_component, "json")
assert machine.returncode == 1
diagnostic = json.loads(machine.stdout)
assert diagnostic["message"] == "unknown component Missing"
assert diagnostic["location"]["column"] == spaced_component.index("Missing") + 1

spaced_prop = (
    "fn Child(seed: i64) { return (<p>{seed}</p>); }\n"
    "fn App() { return (<Child   /* 🪿 */ wrong={1} />); }\n"
)
machine = run(spaced_prop, "json")
assert machine.returncode == 1
diagnostic = json.loads(machine.stdout)
assert diagnostic["message"] == "unknown prop wrong on Child"
assert diagnostic["location"]["column"] == spaced_prop.splitlines()[1].index("wrong") + 1

# Included component bodies retain their own filename and source coordinates;
# lowering must not reinterpret the included byte offset against App's file.
included = "fn Child(seed: i64) {\n    return (<Missing />);\n}\n"
machine = run("fn App() { return (<Child seed={1} />); }\n", "json", included)
assert machine.returncode == 1
diagnostic = json.loads(machine.stdout)
assert diagnostic["message"] == "unknown component Missing"
assert diagnostic["location"]["file"].endswith("/shared.gsx")
assert diagnostic["location"]["line"] == 2
assert diagnostic["location"]["column"] == 14

# Columns are Unicode code-point columns, not UTF-8 byte offsets.
unicode_source = "fn App() { return (<><div>😀</div><Missing /></>); }\n"
machine = run(unicode_source, "json")
assert machine.returncode == 1
diagnostic = json.loads(machine.stdout)
assert diagnostic["location"]["column"] == unicode_source.splitlines()[0].index("Missing") + 1
assert diagnostic["location"]["columnUnit"] == "unicode-codepoint"

duplicate_prop = (
    'fn Card(/* π 🪿 */ count: i64,\r\n'
    ' /* 🪿 */ count: bool) { return <p>{count}</p>; }\r\n'
    'fn App() { return <Card count={1}/>; }\r\n'
)
machine = run(duplicate_prop, "json")
assert machine.returncode == 1
diagnostic = json.loads(machine.stdout)
assert diagnostic["message"] == "duplicate prop count", diagnostic
assert diagnostic["location"] == {"file": machine.args[1], "line": 2,
                                  "column": duplicate_prop.splitlines()[1].index("count") + 1,
                                  "columnUnit": "unicode-codepoint"}, diagnostic
assert diagnostic["excerpt"]["text"] == duplicate_prop.splitlines()[1], diagnostic

print("B225 diagnostic hint checks passed")

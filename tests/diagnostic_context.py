#!/usr/bin/env python3
"""Focused B084 source excerpt and offline repair-guide checks."""
from pathlib import Path
import json
import os
import subprocess
import tempfile

ROOT = Path(__file__).resolve().parents[1]
COMPILER = ROOT / "scripts" / "gsxc"
OUT = ROOT / "build" / "six-worker" / "diagnostics"
OUT.mkdir(parents=True, exist_ok=True)


def run(source: str, name: str):
    directory = Path(tempfile.mkdtemp(prefix="gandr-diagnostic-context-", dir=OUT))
    path = directory / name
    path.write_text(source, encoding="utf-8", newline="")
    env = dict(os.environ)
    env["GANDR_PROJECT_ROOT"] = str(ROOT)
    result = subprocess.run(
        [str(COMPILER), str(path), "--diagnostics", "json", "--out", str(directory / "out")],
        text=True,
        capture_output=True,
        env=env,
    )
    assert result.returncode == 1, result
    assert result.stderr == "", result.stderr
    return json.loads(result.stdout), path


def run_bytes(source: bytes, name: str):
    directory = Path(tempfile.mkdtemp(prefix="gandr-diagnostic-context-", dir=OUT))
    path = directory / name
    path.write_bytes(source)
    env = dict(os.environ)
    env["GANDR_PROJECT_ROOT"] = str(ROOT)
    result = subprocess.run(
        [str(COMPILER), str(path), "--diagnostics", "json", "--out", str(directory / "out")],
        text=False,
        capture_output=True,
        env=env,
    )
    assert result.returncode == 1
    assert result.stderr == b"", result.stderr
    return json.loads(result.stdout.decode("utf-8")), path


component_source = "fn App() {\n    return (<Missing />);\n}\n"
record, path = run(component_source, "component.gsx")
assert record["code"] == "GSX001"
assert record["location"]["file"].endswith("component.gsx")
assert record["excerpt"] == {
    "text": "    return (<Missing />);",
    "caretColumn": 14,
    "columnUnit": "unicode-codepoint",
}
assert record["help"] == {"path": "docs/diagnostics/GSX001.md"}

# CRLF normalization and non-BMP characters must not change the excerpt's
# Unicode-codepoint caret, just as they do not change the location column.
unicode_source = "fn App() {\r\n  return (<🦆Missing />);\r\n}\r\n"
record, _ = run(unicode_source, "unicode-crlf.gsx")
assert record["excerpt"]["text"] == "  return (<🦆Missing />);"
assert record["excerpt"]["caretColumn"] == 12
assert record["excerpt"]["columnUnit"] == "unicode-codepoint"

prop_source = "fn Child(seed: i64) { return (<p>{seed}</p>); }\nfn App() { return (<Child wrong={1} />); }\n"
record, _ = run(prop_source, "prop.gsx")
assert record["code"] == "GSX002"
assert record["excerpt"]["text"].endswith("<Child wrong={1} />); }")
assert record["help"] == {"path": "docs/diagnostics/GSX002.md"}

for code, body, guide in (
    ("GANDR-R001", "signal count = 0; return (<p>{count()}</p>);", "GANDR-R001"),
    ("GANDR-R002", "signal count = 0; let twice = count * 2; return (<p>{twice}</p>);", "GANDR-R002"),
    ("GANDR-R003", "signal count = 0; signal twice = count * 2; return (<button onClick={() => twice++}>Go</button>);", "GANDR-R003"),
):
    record, _ = run("fn App() { " + body + " }\n", code + ".gsx")
    assert record["code"] == code, record
    # These legacy repair sites currently call error() without a source
    # position; keep the context conservative until their AST positions are
    # threaded through the lowering diagnostics.
    assert record["excerpt"] is None
    assert record["location"] is None
    assert record["help"] == {"path": "docs/diagnostics/" + guide + ".md"}

# Unknown binding names retain their parser-backed expression position, while
# the diagnostic code/help contract remains unchanged.
record, _ = run("fn App() { return (<p>{missing}</p>); }\n", "unknown.gsx")
assert record["code"] is None
assert record["location"]["line"] == 1
assert record["location"]["column"] == 24
assert record["location"]["columnUnit"] == "unicode-codepoint"
assert record["excerpt"] == {
    "text": "fn App() { return (<p>{missing}</p>); }",
    "caretColumn": 24,
    "columnUnit": "unicode-codepoint",
}
assert "help" not in record

# Invalid source bytes must never be copied into machine-readable JSON.
record, _ = run_bytes(b"fn App() { return (<\xE2\x82Missing />); }\n", "invalid-utf8.gsx")
assert record["location"] is not None
assert record["excerpt"] is None

# Included component nodes carry their own source snapshot and coordinates.
directory = Path(tempfile.mkdtemp(prefix="gandr-diagnostic-context-", dir=OUT))
main = directory / "main.gsx"
shared = directory / "shared.gsx"
main.write_text("fn App() { return (<Child seed={1} />); }\n", encoding="utf-8")
shared.write_text("fn Child(seed: i64) {\n    return (<Missing />);\n}\n", encoding="utf-8")
env = dict(os.environ)
env["GANDR_PROJECT_ROOT"] = str(ROOT)
result = subprocess.run(
    [str(COMPILER), str(main), "--include", str(shared), "--diagnostics", "json", "--out", str(directory / "out")],
    text=True,
    capture_output=True,
    env=env,
)
assert result.returncode == 1 and result.stderr == ""
record = json.loads(result.stdout)
assert record["location"]["file"].endswith("shared.gsx")
assert record["excerpt"]["text"] == "    return (<Missing />);"
assert record["excerpt"]["caretColumn"] == 14

# Imported component expressions preserve the imported file's authored
# provenance rather than attributing the unknown binding to the consumer.
directory = Path(tempfile.mkdtemp(prefix="gandr-diagnostic-context-", dir=OUT))
main = directory / "binding-main.gsx"
shared = directory / "binding_shared.gsx"
main.write_text("import.binding_shared;\nfn App() { return (<Child />); }\n", encoding="utf-8")
shared.write_text("fn Child() { return (<p>{missing}</p>); }\n", encoding="utf-8")
result = subprocess.run(
    [str(COMPILER), str(main), "--include", str(shared), "--diagnostics", "json", "--out", str(directory / "out")],
    text=True,
    capture_output=True,
    env=env,
)
assert result.returncode == 1 and result.stderr == ""
record = json.loads(result.stdout)
assert record["location"]["file"].endswith("binding_shared.gsx")
assert record["location"]["line"] == 1 and record["location"]["column"] == 26
assert record["excerpt"]["text"] == "fn Child() { return (<p>{missing}</p>); }"

print("B084 diagnostic context checks passed")

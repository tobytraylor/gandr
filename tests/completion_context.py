#!/usr/bin/env python3
"""Native proof for the bounded lexical GSX completion context helper."""
from pathlib import Path
import subprocess

ROOT = Path(__file__).resolve().parents[1]
OUT = ROOT / "build/dec20-context"
OUT.mkdir(parents=True, exist_ok=True)
package = OUT / "completion_context"
package.mkdir(parents=True, exist_ok=True)
(package / "completion_context.goose").write_bytes(
    (ROOT / "packages/compiler/completion_context.goose").read_bytes()
)
exe = OUT / "completion-context"
cmd = [str(ROOT / "scripts/goose"), "build", "--debug", "-o", str(exe),
       str(ROOT / "tests/completion_context_main.goose")]
built = subprocess.run(cmd, cwd=ROOT, text=True, capture_output=True)
assert built.returncode == 0, built.stdout + built.stderr
run = subprocess.run([str(exe)], cwd=ROOT, text=True, capture_output=True)
assert run.returncode == 0, run.stdout + run.stderr
lines = run.stdout.splitlines()
assert len(lines) == 18, lines

assert lines[0].startswith("3|main|cl|"), lines[0]
assert lines[0].split("|")[5] == "false" and "cl\0" not in lines[0]
assert lines[1].startswith("3|main|ti|"), lines[1]
assert "class\0" in lines[1] and "id\0" in lines[1] and "value\0" not in lines[1]
assert lines[2].startswith("2|||p|"), lines[2]
assert lines[3].split("|")[0] == "4" and lines[3].split("|")[5] == "false", lines[3]
assert lines[4].split("|")[0] == "4" and lines[4].split("|")[5] == "false", lines[4]
assert lines[5].startswith("4|||"), lines[5]
assert lines[6].split("|")[0] == "0", lines[6]
assert lines[7].split("|")[0] == "0", lines[7]
assert lines[8].split("|")[5] == "false", lines[8]
assert lines[9].startswith("2||p|p|"), lines[9]
assert "|true|</span>|false" in lines[10], lines[10]
assert lines[11].split("|")[5] == "false", lines[11]
assert "|true|</span>|false" in lines[12], lines[12]
assert "|true|</p>|false" in lines[13], lines[13]
assert lines[14].startswith("3|main|ti|") and "class\0" in lines[14], lines[14]
assert lines[15].split("|")[0] == "0", lines[15]
assert lines[16].split("|")[0] == "0", lines[16]
assert lines[17].split("|")[5] == "false", lines[17]
assert "|true|</>|true" in lines[5], lines[5]
print("completion context native proof passed: 18 authoring cases")

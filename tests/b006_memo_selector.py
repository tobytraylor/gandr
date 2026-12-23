#!/usr/bin/env python3
"""Native and executed-Wasm proof for a synchronous memo branch selector."""
from pathlib import Path
import subprocess
import tempfile

ROOT = Path(__file__).resolve().parents[1]
out = ROOT / "build/b006-memo-selector"
out.mkdir(parents=True, exist_ok=True)
subprocess.run([
    "scripts/gsxc", "examples/branch_dependencies/MemoSelector.gsx",
    "--root", "MemoSelector", "--async-view",
    "--functions", "examples/branch_dependencies/Functions.gsx",
    "--support", "examples/branch_dependencies/Capabilities.goose",
    "--support-namespace", "branch_support", "--namespace", "memo_selector_model",
    "--out", str(out),
], cwd=ROOT, check=True)
with tempfile.TemporaryDirectory(prefix="gandr-b006-selector-") as directory:
    bad = Path(directory) / "Bad.gsx"
    functions = Path(directory) / "BadFunctions.gsx"
    functions.write_text("""async fn choose(id: i64) -> bool { return id > 0; }
async fn left(id: i64) -> i64 { return id; }
async fn right(id: i64) -> i64 { return id + 1; }
""")
    bad.write_text("""fn Bad() {
    signal useLeft = choose(1);
    signal result = useLeft ? left(1) : right(1);
    return <p>{result}</p>;
}
""")
    rejected = subprocess.run([
        "scripts/gsxc", str(bad), "--root", "Bad", "--async-view",
        "--functions", str(functions),
        "--support", str(ROOT / "examples/branch_dependencies/Capabilities.goose"),
        "--support-namespace", "branch_support", "--namespace", "bad_selector_model",
        "--out", str(Path(directory) / "bad-out"),
    ], cwd=ROOT, text=True, capture_output=True)
    assert rejected.returncode != 0 and "selector must depend only on synchronous sources and memos" in rejected.stderr, rejected.stderr
fixture = ROOT / "tests/fixtures/b006-memo-selector/main.goose"
native = out / "conformance"
subprocess.run(["scripts/goose", "build", "--debug", "-o", str(native), str(fixture)], cwd=ROOT, check=True)
result = subprocess.run([str(native)], cwd=ROOT, text=True, capture_output=True)
(out / "native-output.txt").write_text(result.stdout)
(out / "native-error.txt").write_text(result.stderr)
result.check_returncode()
assert result.stdout.count("PASS ") == 5, result.stdout + result.stderr

tool = ROOT / ".tools/goose-to-wasm-v2026.6-10-linux-x64"
subprocess.run([
    str(tool / "bin/goosew"), str(fixture), "--stdlib", str(tool / "stdlib-web"),
    "-O2", "--wasm-max-pages", "256", "-o", str(out / "conformance.wasm"),
], cwd=ROOT, check=True)
(out / "fixture-path.txt").write_text(str(fixture) + "\n")
subprocess.run(["node", str(ROOT / "tests/b006_memo_selector.mjs")], cwd=ROOT, check=True)
print(result.stdout, end="")
print("Memo selector native compile/execution and Wasm compile passed")

# Use the same authored source with an equivalent compound selector to prove
# refresh evaluates the selector expression rather than assuming one root field.
compound = out / "CompoundSelector.gsx"
compound.write_text((ROOT / "examples/branch_dependencies/MemoSelector.gsx").read_text().replace("useLeft ? loadLeft", "!(!useLeft) ? loadLeft"))
compound_out = out / "compound"
subprocess.run(["scripts/gsxc", str(compound), "--root", "MemoSelector", "--async-view",
                "--functions", "examples/branch_dependencies/Functions.gsx", "--support", "examples/branch_dependencies/Capabilities.goose",
                "--support-namespace", "branch_support", "--namespace", "memo_selector_model", "--out", str(compound_out)], cwd=ROOT, check=True)
compound_probe = compound_out / "conformance.goose"
compound_probe.write_text(fixture.read_text().replace('import memo_selector_model_owner.memo_selector_model;', 'import memo_selector_model;').replace('from "../../../build/b006-memo-selector"', '').replace('from "../../../packages/runtime/tasks"', 'from "'+str(ROOT / "packages/runtime/tasks")+'"'))
subprocess.run(["scripts/goose", "build", "--debug", "-o", str(compound_out / "conformance"), str(compound_probe)], cwd=ROOT, check=True)
compound_run = subprocess.run([str(compound_out / "conformance")], cwd=ROOT, check=True, text=True, capture_output=True)
assert compound_run.stdout == result.stdout, compound_run.stdout
subprocess.run([str(tool / "bin/goosew"), str(compound_probe), "--stdlib", str(tool / "stdlib-web"), "-O2", "-o", str(compound_out / "conformance.wasm")], cwd=ROOT, check=True)
(compound_out / "native-output.txt").write_text(compound_run.stdout)
subprocess.run(["node", str(ROOT / "tests/b006_memo_selector.mjs"), str(compound_out)], cwd=ROOT, check=True)

"""Focused standalone async nested-record result proof (native and Wasm)."""
from pathlib import Path
import json, subprocess, os, tempfile

root = Path(__file__).resolve().parents[1]
out = root / "build" / "nested-async-records"
out.mkdir(parents=True, exist_ok=True)
support = root / "examples" / "async_records" / "NestedSupport.goose"
source = root / "examples" / "async_records" / "NestedFunctions.gsx"
subprocess.run([str(root / "scripts" / "gsxc"), str(source), "--async", "--support", str(support),
                "--support-namespace", "nested_support", "--out", str(out)], cwd=root, check=True)
native_source = out / "conformance.goose"
native_source.write_text("""import std;
import async_tasks from "../../packages/runtime/tasks";
import solid_model;
fn main() {
    var m = solid_model::begin(2);
    var work, ok = async_tasks::take_work(m.scope);
    assert(ok && work.kind == async_tasks::START);
    assert(solid_model::complete(m, work.ticket, 200, "7"));
    assert(m.outcome.status == 2);
    var out: u8[>..] = [];
    solid_model::render(out, m);
    assert(out == "{\\"status\\":2,\\"error\\":0,\\"value\\":{\\"inner\\":{\\"count\\":7,\\"label\\":\\"nested 🪿\\"},\\"active\\":true}}");
    print("PASS standalone native nested record result retains child identity and owned UTF-8 fields");
}
""")
subprocess.run([str(root / "scripts" / "goose"), "build", "--debug", "-o", str(out / "conformance"),
                str(native_source)], cwd=root, check=True)
native = subprocess.run([str(out / "conformance")], cwd=root, text=True, capture_output=True, check=True)
assert "PASS standalone native nested record result" in native.stdout
wasm_source = out / "wasm_conformance.goose"
wasm_source.write_text("""import std;
import async_tasks from "../../packages/runtime/tasks";
import solid_model;
fn main() {
    var m = solid_model::begin(2);
    var work, ok = async_tasks::take_work(m.scope);
    assert(ok && work.kind == async_tasks::START);
    assert(solid_model::complete(m, work.ticket, 200, "7"));
    assert(m.outcome.status == 2);
    var out: u8[>..] = [];
    solid_model::render(out, m);
    assert(out == "{\\"status\\":2,\\"error\\":0,\\"value\\":{\\"inner\\":{\\"count\\":7,\\"label\\":\\"nested 🪿\\"},\\"active\\":true}}");
    print("PASS Wasm nested record result matches native schema-ordered JSON");
}
""")
tool = root / ".tools" / "goose-to-wasm-v2026.6-10-linux-x64"
subprocess.run([str(tool / "bin" / "goosew"), str(wasm_source), "--stdlib", str(tool / "stdlib-web"),
                "-O2", "--wasm-max-pages", "256", "-o", str(out / "conformance.wasm")], cwd=root, check=True)
subprocess.run(["node", str(root / "tests" / "nested_async_records.mjs")], cwd=root, check=True)
with tempfile.TemporaryDirectory(prefix="nested-async-bounds-") as folder:
    bad = Path(folder) / "too-deep.gsx"
    bad.write_text("""struct Leaf { value: i64 }
struct Middle { leaf: Leaf }
struct Outer { middle: Middle }
async fn App(id: i64) -> Outer { return Outer { middle: Middle { leaf: Leaf { value: id } } }; }
""")
    rejected = subprocess.run([str(root / "scripts" / "gsxc"), str(bad), "--async", "--support", str(support),
                               "--out", str(Path(folder) / "out")], cwd=root, text=True, capture_output=True)
    assert rejected.returncode != 0 and "at most two record levels" in rejected.stderr
report = root / os.environ.get("GANDR_TEST_RESULTS_DIR", "build") / "nested-async-records-checks.json"
report.parent.mkdir(parents=True, exist_ok=True)
report.write_text(json.dumps({"checks": ["native nested result", "Wasm nested result", "depth bound rejection"], "scope": "standalone async depth-2 records"}, indent=2) + "\n")
print(native.stdout, end="")

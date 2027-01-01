"""B017 bounded typed route-query codec, native and browser-Wasm proof."""
from pathlib import Path
import json, os, subprocess, shutil

ROOT = Path(__file__).resolve().parents[1]
OUT = ROOT / "build/six-worker/router-query"
OUT.mkdir(parents=True, exist_ok=True)
source = ROOT / "examples/routing/query/query.goose"
native = OUT / "native"
wasm = OUT / "query.wasm"
subprocess.run([str(ROOT / "scripts/goose"), "build", "--debug", "-o", str(native), str(source)], cwd=ROOT, check=True)
native_run = subprocess.run([str(native)], cwd=ROOT, check=True, capture_output=True, text=True)
expected = "page=3&filter=%E6%9D%B1%E4%BA%AC%2Bduck&enabled=true&other=%2B&minimum=-9223372036854775808\n"
assert native_run.stdout == expected, repr(native_run.stdout)
record_source = source.read_text().replace('"../../../packages/', f'"{ROOT}/packages/')
for name, replacement, diagnostic in [
    ("unknown-field", "search.paeg = 3;", "paeg"),
    ("wrong-field-type", 'search.page = "three";', "i64"),
]:
    invalid = OUT / f"{name}.goose"
    invalid.write_text(record_source.replace("search.page = 3;", replacement, 1))
    checked = subprocess.run([str(ROOT / "scripts/goose"), "check", "--debug", str(invalid)], cwd=ROOT, capture_output=True, text=True)
    assert checked.returncode != 0 and diagnostic in checked.stderr and replacement in checked.stderr, checked.stderr
tool = ROOT / ".tools/goose-to-wasm-v2026.6-10-linux-x64"
subprocess.run([str(tool / "bin/goosew"), str(source), "--stdlib", str(tool / "stdlib-web"), "-O2", "--wasm-max-pages", "256", "-o", str(wasm)], cwd=ROOT, check=True)
subprocess.run(["node", str(ROOT / "tests/router_query_wasm.mjs")], cwd=ROOT, check=True)
report = {"native": native_run.stdout, "expected": expected, "wasm": str(wasm), "checks": [
    "i64 and bool reads distinguish valid values", "UTF-8 plus/percent decoding preserves Unicode", "typed ReadState reports duplicate keys while retaining the first value", "typed updates replace owned duplicates and preserve unrelated pairs", "checked i64 max and overflow behavior", "native and Wasm artifacts compile from the same Goose source", "Wasm output matches native output"
]}
(OUT / "report.json").write_text(json.dumps(report, indent=2) + "\n")
print("PASS B017 native typed query codec; Wasm artifact compiled")

#!/usr/bin/env python3
"""Focused B050 inspect-role proof: native and executed generated Wasm."""
from pathlib import Path
import os
import shutil
import subprocess

ROOT = Path(__file__).resolve().parents[1]
OUT = ROOT / "build/resource-inspect"
OUT.mkdir(parents=True, exist_ok=True)
ENV = os.environ | {"GANDR_REPO_ROOT": str(ROOT), "GANDR_TEST_RESULTS_DIR": str(ROOT / "build")}
WASM_TOOL = ROOT / ".tools/goose-to-wasm-v2026.6-10-linux-x64/bin/goosew"
WASM_STDLIB = ROOT / ".tools/goose-to-wasm-v2026.6-10-linux-x64/stdlib-web"


def build_case(name: str, source: str, expected: str, inspected: int, reads: int, closes: int, trace: int) -> None:
    case = OUT / name
    shutil.rmtree(case, ignore_errors=True)
    generated = case / "gsx"
    subprocess.run([str(ROOT / "scripts/gsxc"), str(ROOT / "tests/fixtures/resource-contract" / source), "--out", str(generated), "--root", "App", "--namespace", "inspect_model"], cwd=ROOT, env=ENV, check=True)
    harness = case / "harness.goose"
    checks = " && ".join(f'find(html,\">{value}</span>")>=0' for value in expected.split(":"))
    harness.write_text(f'import std; import inspect_model from "./gsx"; import inspect_http from "../../../tests/fixtures/resource-contract"; fn main() {{ var html:u8[>..]=[]; assert(inspect_model::render(html)); assert({checks}); assert(inspect_http::inspected == {inspected} && inspect_http::reads == {reads} && inspect_http::closes == {closes} && inspect_http::trace == {trace}); print("inspect {name} native"); }}\n')
    native = case / "native"
    subprocess.run([str(ROOT / "scripts/goose"), "build", "--debug", "-o", str(native), str(harness)], cwd=case, env=ENV, check=True)
    run = subprocess.run([str(native)], cwd=case, env=ENV, text=True, capture_output=True, check=True)
    assert f"inspect {name} native" in run.stdout
    wasm = case / "inspect.wasm"
    subprocess.run([str(WASM_TOOL), str(harness), "--stdlib", str(WASM_STDLIB), "-O2", "--wasm-max-pages", "128", "-o", str(wasm)], cwd=case, env=ENV, check=True)
    subprocess.run(["node", str(ROOT / "tests/resource_inspect.mjs"), str(wasm), f"inspect {name} native"], cwd=ROOT, env=ENV, check=True)


build_case("i64", "Inspect.gsx", "7:7:42", 2, 1, 0, 112)
build_case("bool", "InspectBool.gsx", "true:42", 1, 1, 0, 12)
build_case("bool-false", "InspectBoolFalse.gsx", "false:42", 1, 1, 0, 12)

# A resource that is inspected but not consumed is closed once, after the
# inspect operation. The same counters are asserted by the native and Wasm
# harnesses, rather than inferring lifecycle behavior from HTML alone.
build_case("abandon", "InspectAbandon.gsx", "7:abandoned", 1, 0, 1, 13)
build_case("shared-ab", "InspectSharedAB.gsx", "7:7:42:43", 2, 2, 0, 1122)
build_case("shared-ba", "InspectSharedBA.gsx", "7:7:43:42", 2, 2, 0, 1122)

# Checked initialization reports cleanup failure before a host publishes HTML.
# Exercise the generated render entry's failure flag and lifecycle. Its private
# buffer is not transactional; HTTP/SSG publication is checked separately by
# resource_contract_http.py and resource_contract_cli.py.
def build_cleanup_failure() -> None:
    name = "cleanup-failure"
    case = OUT / name
    shutil.rmtree(case, ignore_errors=True)
    generated = case / "gsx"
    subprocess.run([str(ROOT / "scripts/gsxc"), str(ROOT / "tests/fixtures/resource-contract" / "InspectAbandon.gsx"), "--out", str(generated), "--root", "App", "--namespace", "inspect_model"], cwd=ROOT, env=ENV, check=True)
    harness = case / "harness.goose"
    harness.write_text('import std; import inspect_model from "./gsx"; import inspect_http from "../../../tests/fixtures/resource-contract"; fn main() { var html:u8[>..]=[]; inspect_http::close_result=false; assert(!inspect_model::render(html)); assert(inspect_http::inspected == 1 && inspect_http::reads == 0 && inspect_http::closes == 1 && inspect_http::trace == 13); print("inspect cleanup failure reported"); }\n')
    native = case / "native"
    subprocess.run([str(ROOT / "scripts/goose"), "build", "--debug", "-o", str(native), str(harness)], cwd=case, env=ENV, check=True)
    subprocess.run([str(native)], cwd=case, env=ENV, check=True)
    wasm = case / "inspect.wasm"
    subprocess.run([str(WASM_TOOL), str(harness), "--stdlib", str(WASM_STDLIB), "-O2", "--wasm-max-pages", "128", "-o", str(wasm)], cwd=case, env=ENV, check=True)
    subprocess.run(["node", str(ROOT / "tests/resource_inspect.mjs"), str(wasm), "inspect cleanup failure reported"], cwd=ROOT, env=ENV, check=True)

build_cleanup_failure()
bad = OUT / "after-consume"
failed = subprocess.run([str(ROOT / "scripts/gsxc"), str(ROOT / "tests/fixtures/resource-contract/InspectAfterConsume.gsx"), "--out", str(bad), "--root", "App"], cwd=ROOT, env=ENV, text=True, capture_output=True)
assert failed.returncode != 0 and "already consumed" in failed.stderr, failed.stderr

# The parser rejects a missing nominal type before lowering, and the resource
# analyzer rejects a composed/conditional inspect rather than losing identity.
wrong = OUT / "wrong-nominal.gsx"
shutil.copy2(ROOT / "tests/fixtures/resource-contract/inspect_http.goose", OUT / "inspect_http.goose")
wrong.write_text((ROOT / "tests/fixtures/resource-contract/Inspect.gsx").read_text().replace(
    "inspect_http::length(ResponseBody)", "inspect_http::length(OtherBody)"))
wrong_run = subprocess.run([str(ROOT / "scripts/gsxc"), str(wrong), "--out", str(OUT / "wrong-nominal"), "--root", "App"], cwd=ROOT, env=ENV, text=True, capture_output=True)
assert wrong_run.returncode != 0 and "declared resource type" in wrong_run.stderr, wrong_run.stderr
collision = OUT / "role-collision.gsx"
collision.write_text((ROOT / "tests/fixtures/resource-contract/Inspect.gsx").read_text().replace(
    "inspect inspect_http::length(ResponseBody) -> i64;", "inspect inspect_http::read(ResponseBody) -> i64;"))
collision_run = subprocess.run([str(ROOT / "scripts/gsxc"), str(collision), "--out", str(OUT / "role-collision"), "--root", "App"], cwd=ROOT, env=ENV, text=True, capture_output=True)
assert collision_run.returncode != 0 and "same adapter overload" in collision_run.stderr, collision_run.stderr
composed = OUT / "composed-inspect.gsx"
composed.write_text((ROOT / "tests/fixtures/resource-contract/Inspect.gsx").read_text().replace(
    "let size = inspect_http::length(alias);", "let size = true ? inspect_http::length(alias) : 0;"))
composed_run = subprocess.run([str(ROOT / "scripts/gsxc"), str(composed), "--out", str(OUT / "composed-inspect"), "--root", "App"], cwd=ROOT, env=ENV, text=True, capture_output=True)
assert composed_run.returncode != 0 and "conditional or composed use is unsupported" in composed_run.stderr, composed_run.stderr
raw = OUT / "raw-inspect.gsx"
raw.write_text((ROOT / "tests/fixtures/resource-contract/Inspect.gsx").read_text().replace(
    "let size = inspect_http::length(alias);", "let size = inspect_http::length(91);"))
raw_run = subprocess.run([str(ROOT / "scripts/gsxc"), str(raw), "--out", str(OUT / "raw-inspect"), "--root", "App"], cwd=ROOT, env=ENV, text=True, capture_output=True)
assert raw_run.returncode != 0 and "resource handle" in raw_run.stderr, raw_run.stderr
print("PASS resource inspect native/Wasm ordering, bool result and post-consume rejection")

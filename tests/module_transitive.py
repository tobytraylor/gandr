#!/usr/bin/env python3
"""Focused B099 proof for relative ordinary-Goose helper closures."""
from pathlib import Path
import hashlib
import json
import os
import subprocess
import tempfile

ROOT = Path(__file__).resolve().parents[1]
COMPILER = ROOT / "scripts" / "gsxc"
GOOSE = ROOT / "scripts" / "goose"
WASM_TOOL = ROOT / ".tools" / "goose-to-wasm-v2026.6-10-linux-x64"

with tempfile.TemporaryDirectory(prefix="gandr-b099-transitive-") as raw:
    tree = Path(raw)
    package = tree / "helpers"; package.mkdir()
    detail_dir = package / "detail"; detail_dir.mkdir()
    detail = detail_dir / "detail.goose"
    detail.write_text("namespace detail;\nfn triple(value: i64) -> i64 { return value * 3; }\n")
    math = package / "math.goose"
    math.write_text('namespace math;\nimport detail from "./detail";\nfn triple_plus_one(value: i64) -> i64 { return detail::triple(value) + 1; }\n')
    app = tree / "App.gsx"
    app.write_text('import math from "helpers";\nfn App() { signal value = 7; signal result = math::triple_plus_one(value); return <p>{result}</p>; }\n')
    out = tree / "out"
    env = {**os.environ, "GANDR_PROJECT_ROOT": str(tree)}
    result = subprocess.run([str(COMPILER), app, "--out", out, "--root", "App", "--namespace", "transitive_fixture"], env=env, text=True, capture_output=True)
    assert result.returncode == 0, result.stderr
    manifest = json.loads((out / "manifest.json").read_text())
    paths = {entry["path"] for entry in manifest["dependencies"]}
    assert str(app) in paths and str(math) in paths and str(detail) in paths
    hashes = {entry["path"]: entry["sha256"] for entry in manifest["dependencies"]}
    assert hashes[str(detail)] == hashlib.sha256(detail.read_bytes()).hexdigest()

    harness = out / "native.goose"
    harness.write_text(f'''import std;
import os;
import math from "{package}";
import detail from "{detail_dir}";
import transitive_fixture;
fn main() {{ let a=args(); let state=transitive_fixture::initial(); var html:u8[>..]=[]; transitive_fixture::html(html,state); assert(find(html,"22")>=0); assert(write_file(a[1],bytes_of([state]))); print(html); }}
''')
    native = out / "native"
    built = subprocess.run([str(GOOSE), "build", "--debug", "-o", native, harness], cwd=ROOT, text=True, capture_output=True)
    assert built.returncode == 0, built.stdout + built.stderr
    state = out / "state.bin"
    run = subprocess.run([native, state], text=True, capture_output=True)
    assert run.returncode == 0 and "22" in run.stdout, run.stdout + run.stderr

    wasm = out / "client.wasm"
    subprocess.run([str(WASM_TOOL / "bin/goosew"), out / "client.goose", "--stdlib", WASM_TOOL / "stdlib-web", "-O2", "--wasm-max-pages", "256", "-o", wasm], cwd=ROOT, check=True)
    assert wasm.read_bytes()[:4] == b"\0asm"
    browser = subprocess.run(["node", ROOT / "tests" / "gsx_modules.mjs", wasm, state], cwd=ROOT, text=True, capture_output=True)
    assert browser.returncode == 0 and "Wasm execution passed" in browser.stdout, browser.stdout + browser.stderr
    detail.write_text("namespace detail;\nfn triple(value: i64) -> i64 { return value * 4; }\n")
    changed = subprocess.run([str(COMPILER), app, "--out", out, "--root", "App", "--namespace", "transitive_fixture"], env=env, text=True, capture_output=True)
    assert changed.returncode == 0, changed.stderr
    updated = json.loads((out / "manifest.json").read_text())
    assert hashes[str(detail)] != {entry["path"]: entry["sha256"] for entry in updated["dependencies"]}[str(detail)]

    # Restrictions apply to every member of the closure, not only the direct
    # package file.  Preserve the same diagnostics used by direct imports.
    detail.write_text('namespace detail;\nimport other;\nfn triple(value: i64) -> i64 { return value * 3; }\n')
    rejected = subprocess.run([str(COMPILER), app, "--out", tree / "reject-out", "--root", "App", "--namespace", "transitive_fixture"], env=env, text=True, capture_output=True)
    assert rejected.returncode == 1 and "transitive Goose imports" in rejected.stderr, rejected.stderr
    detail.write_text('namespace detail;\nimport math from "../math";\nfn triple(value: i64) -> i64 { return value * 3; }\n')
    rejected = subprocess.run([str(COMPILER), app, "--out", tree / "cycle-out", "--root", "App", "--namespace", "transitive_fixture"], env=env, text=True, capture_output=True)
    assert rejected.returncode == 1 and "cyclic transitive" in rejected.stderr, rejected.stderr
    detail.write_text('namespace detail;\nfn triple(value: i64) -> i64 { return embed_file("secret"); }\n')
    rejected = subprocess.run([str(COMPILER), app, "--out", tree / "capability-out", "--root", "App", "--namespace", "transitive_fixture"], env=env, text=True, capture_output=True)
    assert rejected.returncode == 1 and "compile-time capability" in rejected.stderr, rejected.stderr
    detail.write_text("namespace detail;\nfn triple(value: i64) -> i64 { return value * 3; }\n")
    math.write_text(f'namespace math;\nimport detail from "{detail_dir}";\nfn triple_plus_one(value: i64) -> i64 {{ return detail::triple(value) + 1; }}\n')
    absolute = subprocess.run([str(COMPILER), app, "--out", tree / "absolute-out", "--root", "App", "--namespace", "transitive_fixture"], env=env, text=True, capture_output=True)
    assert absolute.returncode == 1 and "must be relative" in absolute.stderr, absolute.stderr
    other = tree / "other"; other.mkdir()
    (other / "math.goose").write_text("namespace math; fn triple_plus_one(value: i64) -> i64 { return value + 1; }\n")
    math.write_text('namespace math;\nimport detail from "./detail";\nfn triple_plus_one(value: i64) -> i64 { return detail::triple(value) + 1; }\n')
    alias_app = tree / "alias.gsx"
    alias_app.write_text('import math from "helpers";\nimport math from "other";\nfn App() { return <p>ok</p>; }\n')
    alias = subprocess.run([str(COMPILER), alias_app, "--out", tree / "alias-out", "--root", "App", "--namespace", "alias_fixture"], env=env, text=True, capture_output=True)
    assert alias.returncode == 1 and "different packages" in alias.stderr, alias.stderr

    # The checked-in example is the source-backed proof, not a copied inline
    # fixture.  Compile and execute its native generated result as well.
    canonical = ROOT / "examples/modules/transitive/App.gsx"
    canonical_out = tree / "canonical-out"
    built = subprocess.run([str(COMPILER), canonical, "--out", canonical_out, "--root", "App", "--namespace", "transitive_example"], cwd=ROOT, text=True, capture_output=True)
    assert built.returncode == 0, built.stderr
    canonical_harness = canonical_out / "native.goose"
    canonical_helpers = ROOT / "examples/modules/transitive/helpers"
    canonical_detail = canonical_helpers / "detail"
    canonical_harness.write_text(f'''import std;
import os;
import math from "{canonical_helpers}";
import detail from "{canonical_detail}";
import transitive_example;
fn main() {{ let a=args(); let state=transitive_example::initial(); var html:u8[>..]=[]; transitive_example::html(html,state); assert(find(html,"22")>=0); assert(write_file(a[1],bytes_of([state]))); print(html); }}
''')
    canonical_native = canonical_out / "native"
    built = subprocess.run([str(GOOSE), "build", "--debug", "-o", canonical_native, canonical_harness], cwd=ROOT, text=True, capture_output=True)
    assert built.returncode == 0, built.stdout + built.stderr
    canonical_state = canonical_out / "state.bin"
    run = subprocess.run([canonical_native, canonical_state], text=True, capture_output=True)
    assert run.returncode == 0 and "22" in run.stdout, run.stdout + run.stderr
print("B099 transitive ordinary Goose module checks passed")

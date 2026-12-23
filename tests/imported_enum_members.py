#!/usr/bin/env python3
"""Imported enum member order and duplicate-member diagnostics."""
from __future__ import annotations

import json
import os
import subprocess
import tempfile
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
GSXC = Path(os.environ.get("GANDR_GSXC", ROOT / "scripts" / "gsxc"))
SUPPORT = ROOT / "examples" / "async" / "capabilities.goose"
TOOL = ROOT / ".tools" / "goose-to-wasm-v2026.6-10-linux-x64"


def run(*args: Path | str, check: bool = False) -> subprocess.CompletedProcess[str]:
    return subprocess.run([str(value) for value in args], cwd=ROOT,
                          text=True, capture_output=True, check=check)


def snapshot(directory: Path) -> dict[str, bytes]:
    return {str(path.relative_to(directory)): path.read_bytes()
            for path in directory.rglob("*") if path.is_file()}


with tempfile.TemporaryDirectory(prefix="gandr-imported-enum-members-",
                                 dir=ROOT / "build") as raw:
    work = Path(raw)
    helper = work / "ordered.goose"
    source = work / "App.gsx"
    helper.write_text(
        "namespace ordered;\n"
        "enum Mode {\n"
        "    zebra,\n"
        "    alpha,\n"
        "    middle\n"
        "}\n"
        "fn choose()->Mode { return Mode.alpha; }\n",
        encoding="utf-8",
    )
    source.write_text(
        'import ordered from "./ordered";\n'
        "extern async fn fetchNumber(id:i64)->i64;\n"
        "async fn App(id:i64)->ordered::Mode {\n"
        "    let wait=await fetchNumber(id);\n"
        "    return ordered::choose();\n"
        "}\n",
        encoding="utf-8",
    )
    out = work / "out"
    compiled = run(GSXC, source, "--async", "--support", SUPPORT,
                   "--namespace", "ordered_enum_model", "--out", out)
    assert compiled.returncode == 0, compiled.stdout + compiled.stderr

    fixture = out / "conformance.goose"
    fixture.write_text('''import std;
import async_tasks from "__TASKS__";
import ordered from "__HELPER__";
import ordered_enum_model;
namespace q=async_tasks;
fn main() {
    var model=ordered_enum_model::begin(7);
    let work,ok=q::take_work(model.scope); assert(ok && work.kind==q::START);
    var body:u8[>..]=[]; format(body,11);
    assert(ordered_enum_model::complete(model,work.ticket,200,body));
    assert(model.outcome.status==q::SUCCEEDED && model.outcome.value==1);
    print("PASS imported enum member ordinal native");
}
'''.replace("__TASKS__", str(ROOT / "packages" / "runtime" / "tasks")).replace("__HELPER__", str(work)), encoding="utf-8")
    native = run(ROOT / "scripts" / "goose", "build", "--debug", "-o",
                 out / "conformance", fixture)
    assert native.returncode == 0, native.stdout + native.stderr
    native_run = run(out / "conformance")
    assert native_run.returncode == 0 and "PASS imported enum member ordinal native" in native_run.stdout, native_run.stdout + native_run.stderr

    wasm_fixture = out / "wasm_conformance.goose"
    wasm_fixture.write_text(fixture.read_text(encoding="utf-8").replace("native", "Wasm"), encoding="utf-8")
    wasm = run(TOOL / "bin" / "goosew", wasm_fixture, "--stdlib",
               TOOL / "stdlib-web", "-O2", "-o", out / "conformance.wasm")
    assert wasm.returncode == 0, wasm.stdout + wasm.stderr
    runner = out / "runner.mjs"
    runner.write_text('''import assert from "node:assert/strict";
import {readFileSync} from "node:fs";
import {createGooseImports} from "__RUNTIME__";
import {createMemoryAccess} from "__MEMORY__";
const state={memory:null,memory64:false,reserve:null}; let output="";
const mem=createMemoryAccess(state);
const instance=new WebAssembly.Instance(new WebAssembly.Module(readFileSync(process.env.GANDR_ENUM_MEMBER_WASM)),
  {goose:createGooseImports(mem,{writeStdout:b=>output+=new TextDecoder().decode(b),writeStderr:b=>{throw Error(new TextDecoder().decode(b));}}),env:{}});
state.memory=instance.exports.memory; state.reserve=instance.exports["goose.reserve"];
instance.exports._start(); assert.match(output,/PASS imported enum member ordinal Wasm/); console.log(output.trim());
'''.replace("__RUNTIME__", str(ROOT / "packages/browser/vendor/runtime.js"))
       .replace("__MEMORY__", str(ROOT / "packages/browser/vendor/memory.js")), encoding="utf-8")
    env = os.environ.copy(); env["GANDR_ENUM_MEMBER_WASM"] = str(out / "conformance.wasm")
    wasm_run = subprocess.run(["node", str(runner)], cwd=ROOT, env=env,
                              text=True, capture_output=True, check=False)
    assert wasm_run.returncode == 0, wasm_run.stdout + wasm_run.stderr

    before = snapshot(out)
    duplicate_cases = (
        ("enum Mode {\n    zebra,\n    alpha,\n    alpha,\n    middle\n}\n", 5),
        ("enum Mode {\n    zebra,\n    zebra,\n    alpha,\n    alpha\n}\n", 4),
    )
    original = helper.read_text(encoding="utf-8")
    for duplicate, duplicate_line in duplicate_cases:
        helper.write_text(original.replace(
            "enum Mode {\n    zebra,\n    alpha,\n    middle\n}\n", duplicate), encoding="utf-8")
        native_bad = run(ROOT / "scripts" / "goose", "check", helper)
        assert native_bad.returncode != 0 and "duplicate variant name" in native_bad.stdout + native_bad.stderr
        result = run(GSXC, source, "--async", "--support", SUPPORT,
                     "--namespace", "ordered_enum_model", "--out", out,
                     "--diagnostics", "json")
        assert result.returncode != 0 and not result.stderr, result.stdout + result.stderr
        diagnostic = json.loads(result.stdout)
        assert diagnostic["code"] == "GANDR-M008", diagnostic
        assert diagnostic["help"] == {"path": "docs/diagnostics/GANDR-M008.md"}, diagnostic
        assert diagnostic["location"]["file"] == str(helper), diagnostic
        assert diagnostic["location"]["line"] == duplicate_line, diagnostic
        assert diagnostic["location"]["column"] == 5, diagnostic
        assert diagnostic["location"]["columnUnit"] == "unicode-codepoint", diagnostic
        assert snapshot(out) == before

print("PASS imported enum member ordinal native/Wasm and duplicate-member diagnostics")

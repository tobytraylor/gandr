#!/usr/bin/env python3
"""Imported helper parameter order and duplicate-name diagnostics."""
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


def run(*args: Path | str, check: bool = False, **kwargs):
    return subprocess.run([str(value) for value in args], cwd=ROOT,
                          text=True, capture_output=True, check=check, **kwargs)


def snapshot(directory: Path) -> dict[str, bytes]:
    return {str(path.relative_to(directory)): path.read_bytes()
            for path in directory.rglob("*") if path.is_file()}


def compile_async(source: Path, out: Path):
    return run(GSXC, source, "--async", "--support", SUPPORT,
               "--namespace", "imported_parameter_model", "--out", out)


def write_probe(out: Path, helper: Path, wasm: bool) -> Path:
    marker = "Wasm" if wasm else "native"
    probe = out / ("wasm_probe.goose" if wasm else "native_probe.goose")
    probe.write_text(f'''import std;
import async_tasks from "{(ROOT / "packages/runtime/tasks").as_posix()}";
import helpers from "{helper.parent.as_posix()}";
import imported_parameter_model;
namespace q=async_tasks;
fn main() {{
    var model=imported_parameter_model::begin(11);
    let work,ok=q::take_work(model.scope); assert(ok && work.kind==q::START);
    var body:u8[>..]=[]; format(body,11);
    assert(imported_parameter_model::complete(model,work.ticket,200,body));
    assert(model.outcome.status==q::SUCCEEDED && model.outcome.value==18);
    print("PASS imported parameter order {marker}");
}}
''', encoding="utf-8")
    return probe


def run_native_wasm(out: Path, helper: Path) -> None:
    native_probe = write_probe(out, helper, False)
    native_binary = out / "native_probe"
    built = run(ROOT / "scripts" / "goose", "build", "--debug", "-o",
                native_binary, native_probe)
    assert built.returncode == 0, built.stdout + built.stderr
    native = run(native_binary)
    assert native.returncode == 0 and "PASS imported parameter order native" in native.stdout, native.stdout + native.stderr

    wasm_probe = write_probe(out, helper, True)
    wasm = run(TOOL / "bin" / "goosew", wasm_probe, "--stdlib",
               TOOL / "stdlib-web", "-O2", "-o", out / "parameter_probe.wasm")
    assert wasm.returncode == 0, wasm.stdout + wasm.stderr
    runner = out / "parameter_runner.mjs"
    runner.write_text('''import assert from "node:assert/strict";
import {readFileSync} from "node:fs";
import {createGooseImports} from "__RUNTIME__";
import {createMemoryAccess} from "__MEMORY__";
const state={memory:null,memory64:false,reserve:null}; let output="";
const mem=createMemoryAccess(state);
const instance=new WebAssembly.Instance(new WebAssembly.Module(readFileSync(process.env.GANDR_PARAMETER_WASM)),
  {goose:createGooseImports(mem,{writeStdout:b=>output+=new TextDecoder().decode(b),writeStderr:b=>{throw Error(new TextDecoder().decode(b));}}),env:{}});
state.memory=instance.exports.memory; state.reserve=instance.exports["goose.reserve"];
instance.exports._start(); assert.match(output,/PASS imported parameter order Wasm/); console.log(output.trim());
'''.replace("__RUNTIME__", str(ROOT / "packages/browser/vendor/runtime.js"))
       .replace("__MEMORY__", str(ROOT / "packages/browser/vendor/memory.js")), encoding="utf-8")
    env = os.environ.copy(); env["GANDR_PARAMETER_WASM"] = str(out / "parameter_probe.wasm")
    wasm_run = subprocess.run(["node", str(runner)], cwd=ROOT, env=env,
                              text=True, capture_output=True, check=False)
    assert wasm_run.returncode == 0, wasm_run.stdout + wasm_run.stderr


def reject_duplicate(work: Path, output: Path, original: str, duplicate: str,
                     line: int, column: int) -> None:
    helper = work / "helpers.goose"
    helper.write_text(duplicate, encoding="utf-8")
    native = run(ROOT / "scripts" / "goose", "check", helper)
    assert native.returncode != 0 and "duplicate parameter name" in native.stdout + native.stderr, native.stdout + native.stderr
    result = run(GSXC, work / "App.gsx", "--async", "--support", SUPPORT,
                 "--namespace", "imported_parameter_model", "--out", output,
                 "--diagnostics", "json")
    assert result.returncode != 0 and not result.stderr, result.stdout + result.stderr
    diagnostic = json.loads(result.stdout)
    assert diagnostic["code"] == "GANDR-M008", diagnostic
    assert diagnostic["help"] == {"path": "docs/diagnostics/GANDR-M008.md"}, diagnostic
    assert diagnostic["location"]["file"] == str(helper), diagnostic
    assert diagnostic["location"]["line"] == line, diagnostic
    assert diagnostic["location"]["column"] == column, diagnostic
    assert diagnostic["location"]["columnUnit"] == "unicode-codepoint", diagnostic
    assert snapshot(output) == before_output
    helper.write_text(original, encoding="utf-8")


with tempfile.TemporaryDirectory(prefix="gandr-imported-parameter-names-",
                                 dir=ROOT / "build") as raw:
    work = Path(raw)
    helper = work / "helpers.goose"
    source = work / "App.gsx"
    original = (
        "namespace helpers;\n"
        "fn choose(zebra:i64, alpha:bool)->i64 { if alpha { return zebra + 7; } return zebra; }\n"
    )
    helper.write_text(original, encoding="utf-8")
    source.write_text(
        'import helpers from "./helpers";\n'
        "extern async fn fetchNumber(id:i64)->i64;\n"
        "async fn App(id:i64)->i64 { let value=await fetchNumber(id); return helpers::choose(value,true); }\n",
        encoding="utf-8",
    )
    out = work / "out"
    compiled = compile_async(source, out)
    assert compiled.returncode == 0, compiled.stdout + compiled.stderr
    write_probe(out, helper, False)
    write_probe(out, helper, True)
    run_native_wasm(out, helper)
    before_output = snapshot(out)

    duplicate_header = "namespace helpers;\nfn bad(zebra:i64, zebra:bool, alpha:i64, alpha:bool)->i64 { return zebra; }\n"
    reject_duplicate(work, out, original, duplicate_header, 2,
                     duplicate_header.splitlines()[1].index("zebra:bool") + 1)
    reject_duplicate(work, out, original,
                     "namespace helpers;\nfn bad(_:i64, _:i64)->i64 { return 0; }\n",
                     2, 15)

print("PASS imported parameter order native/Wasm and duplicate-name diagnostics")

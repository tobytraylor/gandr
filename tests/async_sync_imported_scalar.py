#!/usr/bin/env python3
"""Native/Wasm proof for imported scalar calls inside local async helpers."""

from pathlib import Path
import os
import shutil
import subprocess
import tempfile


ROOT = Path(__file__).resolve().parents[1]
SOURCE = ROOT / "examples/async_imports/SyncScalar.gsx"
SUPPORT = ROOT / "examples/async/capabilities.goose"
WASM_TOOL = ROOT / ".tools/goose-to-wasm-v2026.6-10-linux-x64"


def run(cmd, **kwargs):
    return subprocess.run(cmd, cwd=ROOT, check=True, text=True, **kwargs)


def compile_async(source: Path, out: Path):
    return subprocess.run([
        str(ROOT / "scripts/gsxc"), str(source), "--async", "--support", str(SUPPORT),
        "--namespace", "sync_scalar_model", "--out", str(out),
    ], cwd=ROOT, text=True, capture_output=True)


def make_probe(out: Path, wasm: bool):
    marker = "Wasm" if wasm else "native"
    source = out / ("wasm_fixture.goose" if wasm else "native_fixture.goose")
    source.write_text(f'''import std;
import sync_scalar_model;
import sync_scalar_helpers from "{(ROOT / "examples/async_imports").as_posix()}";
import async_tasks from "{(ROOT / "packages/runtime/tasks").as_posix()}";
namespace q=async_tasks;
fn drain(m:sync_scalar_model::Program&, out:q::Work[>..]&) {{
    out.clear(); loop {{ let item,ok=q::take_work(m.scope); if !ok {{break;}}
        if item.kind==q::START {{out.push(item);}}
    }}
}}
fn main() {{
    var m=sync_scalar_model::begin(7);
    var work:q::Work[>..]=[]; drain(m,work); assert(work.len==1 && work[0].request.key==7);
    var body:u8[>..]=[]; format(body,7); assert(sync_scalar_model::complete(m,work[0].ticket,200,body));
    drain(m,work); assert(work.len==1 && work[0].request.key==8 && m.outcome.status==q::PENDING);
    body.clear(); format(body,8); assert(sync_scalar_model::complete(m,work[0].ticket,200,body));
    assert(m.outcome.status==q::SUCCEEDED && m.outcome.value==55);
    print("PASS imported scalar calls inside local helper {marker}");
}}
''')
    if wasm:
        run([str(WASM_TOOL / "bin/goosew"), str(source), "--stdlib", str(WASM_TOOL / "stdlib-web"),
             "-O2", "-o", str(out / "sync_scalar_probe.wasm")])
        runner = out / "sync_scalar_runner.mjs"
        runner.write_text('''import assert from "node:assert/strict";
import {readFileSync} from "node:fs";
import {createGooseImports} from "../../../packages/browser/vendor/runtime.js";
import {createMemoryAccess} from "../../../packages/browser/vendor/memory.js";
const out=process.env.GANDR_SYNC_SCALAR_OUT; assert(out);
const state={memory:null,memory64:false,reserve:null}; const mem=createMemoryAccess(state); let output="";
const instance=new WebAssembly.Instance(new WebAssembly.Module(readFileSync(out+"/sync_scalar_probe.wasm")),{goose:createGooseImports(mem,{writeStdout:b=>output+=new TextDecoder().decode(b),writeStderr:b=>{throw Error(new TextDecoder().decode(b));}}),env:{}});
state.memory=instance.exports.memory; state.reserve=instance.exports["goose.reserve"]; instance.exports._start();
assert(output.includes("PASS imported scalar calls inside local helper Wasm"),output); console.log(output.trim());
''')
        run(["node", str(runner)], env=dict(os.environ, GANDR_SYNC_SCALAR_OUT=str(out)))
    else:
        binary = out / "sync_scalar_probe"
        run([str(ROOT / "scripts/goose"), "build", "--debug", "-o", str(binary), str(source)])
        result = subprocess.run([str(binary)], cwd=ROOT, text=True, capture_output=True)
        assert result.returncode == 0, result.stdout + result.stderr
        assert "PASS imported scalar calls inside local helper native" in result.stdout


def expect_reject(root: Path, name: str, text: str, needle: str = ""):
    source = root / f"{name}.gsx"
    helper = root / "sync_scalar_helpers.goose"
    shutil.copy2(ROOT / "examples/async_imports/sync_scalar_helpers.goose", helper)
    if name == "rich-result":
        with helper.open("a") as stream:
            stream.write('\nfn label(value:i64)->u8[>..] { var text:u8[>..]=[]; format(text, "x"); return text; }\n')
    source.write_text(text.replace("../examples/async_imports", "./sync_scalar_helpers"))
    result = compile_async(source, root / f"{name}-out")
    assert result.returncode != 0, f"{name} unexpectedly compiled"
    if needle:
        assert needle.lower() in (result.stdout + result.stderr).lower(), result.stdout + result.stderr


def main():
    with tempfile.TemporaryDirectory(prefix="gandr-sync-scalar-", dir=ROOT / "build") as temp:
        root = Path(temp)
        out = root / "out"
        result = compile_async(SOURCE, out)
        assert result.returncode == 0, result.stdout + result.stderr
        make_probe(out, False)
        make_probe(out, True)

        expect_reject(root, "wrong-arity", '''import sync_scalar_helpers from "../examples/async_imports";
extern async fn fetchNumber(id:i64)->i64;
fn local(value:i64)->i64 { return sync_scalar_helpers::adjust(value, 1); }
async fn App(id:i64)->i64 { let value=await fetchNumber(id); return local(value); }
''', "argument")
        expect_reject(root, "wrong-type", '''import sync_scalar_helpers from "../examples/async_imports";
extern async fn fetchNumber(id:i64)->i64;
fn local(value:i64)->i64 { return sync_scalar_helpers::invert(value); }
async fn App(id:i64)->i64 { let value=await fetchNumber(id); return local(value); }
''', "type")
        expect_reject(root, "rich-result", '''import sync_scalar_helpers from "../examples/async_imports";
extern async fn fetchNumber(id:i64)->i64;
fn local(value:i64)->string { return sync_scalar_helpers::label(value); }
async fn App(id:i64)->i64 { let value=await fetchNumber(id); return value; }
''', "synchronous helpers only support imported i64/bool/fieldless-enum helpers")
    print("PASS imported scalar calls inside local async helper native/Wasm and rejection checks")


if __name__ == "__main__":
    main()

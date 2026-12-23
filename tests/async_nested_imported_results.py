#!/usr/bin/env python3
"""Native/Wasm proof for owned nested imported record results."""

from pathlib import Path
import os
import subprocess
import tempfile


ROOT = Path(__file__).resolve().parents[1]
SOURCE = ROOT / "examples/async_imports/NestedResults.gsx"
PAGE_SOURCE = ROOT / "examples/async_imports/NestedResultsPage.gsx"
SUPPORT = ROOT / "examples/async/capabilities.goose"
WASM_TOOL = ROOT / ".tools/goose-to-wasm-v2026.6-10-linux-x64"


def run(cmd, **kwargs):
    return subprocess.run(cmd, cwd=ROOT, check=True, text=True, **kwargs)


def compile_async(source: Path, out: Path):
    return subprocess.run(
        [
            str(ROOT / "scripts/gsxc"), str(source), "--async", "--support", str(SUPPORT),
            "--namespace", "nested_imported_result_model", "--out", str(out),
        ], cwd=ROOT, text=True, capture_output=True,
    )


def make_native_probe(out: Path):
    probe = out / "native_fixture.goose"
    probe.write_text(f'''import std;
import nested_imported_result_model;
import nested_result_helpers from "{(ROOT / "examples/async_imports").as_posix()}";
import async_tasks from "{(ROOT / "packages/runtime/tasks").as_posix()}";
import async_tasks.async_values;
namespace q=async_tasks; namespace av=async_values;
fn drain(m:nested_imported_result_model::Program&, out:q::Work[>..]&) {{
    out.clear(); loop {{ let item,ok=q::take_work(m.scope); if !ok {{break;}}
        if item.kind==q::START {{out.push(item);}}
    }}
}}
fn main() {{
    var model=nested_imported_result_model::begin(7);
    var work:q::Work[>..]=[]; drain(model,work); assert(work.len==1 && work[0].request.key==7);
    var body:u8[>..]=[]; format(body,7); assert(nested_imported_result_model::complete(model,work[0].ticket,200,body));
    drain(model,work); assert(work.len==1 && work[0].request.key==8 && model.outcome.status==q::PENDING);
    body.clear(); format(body,8); assert(nested_imported_result_model::complete(model,work[0].ticket,200,body));
    assert(model.outcome.status==q::SUCCEEDED && model.outcome.value==22);
    print("PASS nested imported record result native");

    // Fill the owned payload store before the first foreign nested result is
    // converted. Child allocations must roll back if the parent record fails.
    var rollback=nested_imported_result_model::begin(7);
    drain(rollback,work); assert(work.len==1);
    let kept=av::put_text(rollback.payloads,"kept"); assert(kept>0);
    while rollback.payloads.count < 62 {{ assert(av::object(rollback.payloads,99,[0])>0); }}
    let before_count=rollback.payloads.count; let before_used=rollback.payloads.used;
    let before_objects=rollback.payloads.objects; let before_bytes=rollback.payloads.bytes;
    body.clear(); format(body,7);
    assert(nested_imported_result_model::complete(rollback,work[0].ticket,200,body));
    assert(rollback.outcome.status==q::FAILED && rollback.outcome.error.kind==q::CAPACITY);
    assert(rollback.payloads.count==before_count && rollback.payloads.used==before_used);
    for i in before_count {{ assert(rollback.payloads.objects[i].typ==before_objects[i].typ && rollback.payloads.objects[i].count==before_objects[i].count); for j in before_objects[i].count {{ assert(rollback.payloads.objects[i].cells[j]==before_objects[i].cells[j]); }} }}
    for i in before_used {{ assert(rollback.payloads.bytes[i]==before_bytes[i]); }}
    print("PASS nested imported record result rollback");
}}
''')
    binary = out / "native_probe"
    run([str(ROOT / "scripts/goose"), "build", "--debug", "-o", str(binary), str(probe)])
    result = subprocess.run([str(binary)], cwd=ROOT, text=True, capture_output=True)
    assert result.returncode == 0, result.stdout + result.stderr
    assert "PASS nested imported record result native" in result.stdout


def make_wasm_probe(out: Path):
    source = out / "wasm_fixture.goose"
    text = (out / "native_fixture.goose").read_text().replace(
        "PASS nested imported record result native", "PASS nested imported record result Wasm"
    )
    source.write_text(text)
    run([
        str(WASM_TOOL / "bin/goosew"), str(source), "--stdlib", str(WASM_TOOL / "stdlib-web"),
        "-O2", "-o", str(out / "probe.wasm"),
    ])
    runner = out / "wasm_runner.mjs"
    runner.write_text('''import assert from "node:assert/strict";
import {readFileSync} from "node:fs";
import {createGooseImports} from "../../../packages/browser/vendor/runtime.js";
import {createMemoryAccess} from "../../../packages/browser/vendor/memory.js";
const out=process.env.GANDR_NESTED_RESULT_OUT; assert(out);
const state={memory:null,memory64:false,reserve:null}; const mem=createMemoryAccess(state); let output="";
const instance=new WebAssembly.Instance(new WebAssembly.Module(readFileSync(out+"/probe.wasm")),{goose:createGooseImports(mem,{writeStdout:b=>output+=new TextDecoder().decode(b),writeStderr:b=>{throw Error(new TextDecoder().decode(b));}}),env:{}});
state.memory=instance.exports.memory; state.reserve=instance.exports["goose.reserve"]; instance.exports._start();
assert(output.includes("PASS nested imported record result Wasm"),output); console.log(output.trim());
''')
    run(["node", str(runner)], env=dict(os.environ, GANDR_NESTED_RESULT_OUT=str(out)))


def make_page_probe(out: Path):
    fixture = out / "page_fixture.goose"
    fixture.write_text('''import std;
import nested_imported_result_page;
    import nested_result_helpers from "../../../examples/async_imports";
fn main(){
    let state=nested_imported_result_page::initial();
    var html:u8[>..]=[]; nested_imported_result_page::html(html,state);
    assert(html.find(">14<")>=0);
    print("PASS nested imported record result default GSX native");
}
''')
    native = out / "page_probe"
    run([str(ROOT / "scripts/goose"), "build", "--debug", "-o", str(native), str(fixture)])
    result = subprocess.run([str(native)], cwd=ROOT, text=True, capture_output=True)
    assert result.returncode == 0, result.stdout + result.stderr
    assert "PASS nested imported record result default GSX native" in result.stdout

    wasm_source = out / "page_fixture_wasm.goose"
    wasm_source.write_text(fixture.read_text().replace("native", "Wasm"))
    run([
        str(WASM_TOOL / "bin/goosew"), str(wasm_source), "--stdlib", str(WASM_TOOL / "stdlib-web"),
        "-O2", "-o", str(out / "page_probe.wasm"),
    ])
    runner = out / "page_wasm_runner.mjs"
    runner.write_text('''import assert from "node:assert/strict";
import {readFileSync} from "node:fs";
import {createGooseImports} from "../../../packages/browser/vendor/runtime.js";
import {createMemoryAccess} from "../../../packages/browser/vendor/memory.js";
const out=process.env.GANDR_NESTED_RESULT_OUT; assert(out);
const state={memory:null,memory64:false,reserve:null}; const mem=createMemoryAccess(state); let output="";
const instance=new WebAssembly.Instance(new WebAssembly.Module(readFileSync(out+"/page_probe.wasm")),{goose:createGooseImports(mem,{writeStdout:b=>output+=new TextDecoder().decode(b),writeStderr:b=>{throw Error(new TextDecoder().decode(b));}}),env:{}});
state.memory=instance.exports.memory; state.reserve=instance.exports["goose.reserve"]; instance.exports._start();
assert(output.includes("PASS nested imported record result default GSX Wasm"),output); console.log(output.trim());
''')
    run(["node", str(runner)], env=dict(os.environ, GANDR_NESTED_RESULT_OUT=str(out)))


def make_invalid_text_probe(out: Path, model: str, helper_root: Path):
    source = out / "invalid_fixture.goose"
    source.write_text(f'''import std;
import {model};
import nested_result_helpers from "{helper_root.as_posix()}";
import async_tasks from "{(ROOT / "packages/runtime/tasks").as_posix()}";
namespace q=async_tasks;
fn main() {{
    var m={model}::begin(7); var work:q::Work[>..]=[];
    loop {{ let item,ok=q::take_work(m.scope); if !ok {{break;}} if item.kind==q::START {{work.push(item);}} }}
    assert(work.len==1); let before_count=m.payloads.count; let before_used=m.payloads.used;
    var body:u8[>..]=[]; format(body,7); assert({model}::complete(m,work[0].ticket,200,body));
    assert(m.outcome.status==q::FAILED && m.outcome.error.kind!=0);
    assert(m.payloads.count==before_count && m.payloads.used==before_used);
    print("PASS nested imported malformed UTF-8 rollback");
}}
''')
    binary = out / "invalid_probe"
    run([str(ROOT / "scripts/goose"), "build", "--debug", "-o", str(binary), str(source)])
    native = subprocess.run([str(binary)], cwd=ROOT, text=True, capture_output=True)
    assert native.returncode == 0, native.stdout + native.stderr
    assert "PASS nested imported malformed UTF-8 rollback" in native.stdout

    wasm_source = out / "invalid_wasm_fixture.goose"
    wasm_source.write_text(source.read_text())
    run([
        str(WASM_TOOL / "bin/goosew"), str(wasm_source), "--stdlib", str(WASM_TOOL / "stdlib-web"),
        "-O2", "-o", str(out / "invalid_probe.wasm"),
    ])
    runner = out / "invalid_wasm_runner.mjs"
    runner.write_text('''import assert from "node:assert/strict";
import {readFileSync} from "node:fs";
import {createGooseImports} from "../../../../packages/browser/vendor/runtime.js";
import {createMemoryAccess} from "../../../../packages/browser/vendor/memory.js";
const out=process.env.GANDR_NESTED_RESULT_OUT; assert(out);
const state={memory:null,memory64:false,reserve:null}; const mem=createMemoryAccess(state); let output="";
const instance=new WebAssembly.Instance(new WebAssembly.Module(readFileSync(out+"/invalid_probe.wasm")),{goose:createGooseImports(mem,{writeStdout:b=>output+=new TextDecoder().decode(b),writeStderr:b=>{throw Error(new TextDecoder().decode(b));}}),env:{}});
state.memory=instance.exports.memory; state.reserve=instance.exports["goose.reserve"]; instance.exports._start();
assert(output.includes("PASS nested imported malformed UTF-8 rollback"),output); console.log(output.trim());
''')
    run(["node", str(runner)], env=dict(os.environ, GANDR_NESTED_RESULT_OUT=str(out)))


def main():
    with tempfile.TemporaryDirectory(prefix="gandr-nested-results-", dir=ROOT / "build") as temp:
        out = Path(temp) / "out"
        result = compile_async(SOURCE, out)
        # The compiler worker's nested-result stage must be present before this
        # test is run; an older compiler should fail here, not be papered over.
        assert result.returncode == 0, result.stdout + result.stderr
        make_native_probe(out)
        make_wasm_probe(out)

        # Default GSX uses the same helper result path synchronously. This is a
        # compile/native/Wasm smoke, separate from the awaited owner above.
        page_out = Path(temp) / "page-out"
        page_result = subprocess.run([
            str(ROOT / "scripts/gsxc"), str(PAGE_SOURCE), "--root", "Page",
            "--namespace", "nested_imported_result_page", "--out", str(page_out),
        ], cwd=ROOT, text=True, capture_output=True)
        assert page_result.returncode == 0, page_result.stdout + page_result.stderr
        make_page_probe(page_out)

        bad_root = Path(temp) / "invalid"
        bad_root.mkdir()
        (bad_root / "nested_result_helpers.goose").write_text('''namespace nested_result_helpers;
struct Inner { count:i64, label:u8[..16] }
struct Outer { inner:Inner, active:bool }
fn makeOuter(value:i64)->Outer { var label:u8[..16]=[0xff]; return Outer{inner:Inner{count:value,label:label},active:true}; }
fn score(value:Outer)->i64 { return value.inner.count; }
''')
        bad_source = bad_root / "NestedResults.gsx"
        bad_source.write_text('''import nested_result_helpers from "./nested_result_helpers";
extern async fn fetchNumber(id:i64)->i64;
async fn App(id:i64)->i64 { let first=await fetchNumber(id); let value=nested_result_helpers::makeOuter(first); return nested_result_helpers::score(value); }
''')
        bad_out = bad_root / "out"
        bad_result = compile_async(bad_source, bad_out)
        assert bad_result.returncode == 0, bad_result.stdout + bad_result.stderr
        make_invalid_text_probe(bad_out, "nested_imported_result_model", bad_root)

    print("PASS nested imported record results native/Wasm and default GSX compile")


if __name__ == "__main__":
    main()

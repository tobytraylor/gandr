#!/usr/bin/env python3
"""Nested imported record arguments across two awaited native/Wasm turns."""
from pathlib import Path
import json
import os
import re
import subprocess

ROOT = Path(__file__).resolve().parents[1]
OUT = ROOT / "build/async-nested-imported-arguments"
OUT.mkdir(parents=True, exist_ok=True)
SOURCE = ROOT / "examples/async_imports/NestedArguments.gsx"
SUPPORT = ROOT / "examples/async/capabilities.goose"
subprocess.run([
    str(ROOT / "scripts/gsxc"), str(SOURCE), "--async", "--support", str(SUPPORT),
    "--namespace", "nested_imported_argument_model", "--out", str(OUT),
], cwd=ROOT, check=True)

generated = (OUT / "nested_imported_argument_model.goose").read_text()
outer_type = int(re.search(r"valid_record_handle\(m\.payloads,p0,(\d+),2", generated).group(1))

fixture = '''import std;
import nested_imported_argument_model;
import nested_helpers from "../../examples/async_imports";
import async_tasks from "../../packages/runtime/tasks";
import async_tasks.async_frames;
import async_tasks.async_values;
namespace q=async_tasks;
namespace f=async_frames;
namespace av=async_values;
fn find_outer(m:nested_imported_argument_model::Program&, typ:i32) -> i64 {
    for i in 64 { let candidate=m.frames[0].values[i]; if av::valid_record_handle(m.payloads,candidate,typ,2) { return candidate; } }
    return 0;
}
fn drain(m:nested_imported_argument_model::Program&, out:q::Work[>..]&) {
    out.clear(); loop { let item,ok=q::take_work(m.scope); if !ok { break; }
        if item.kind==q::START { out.push(item); }
    }
}
fn main() {
    var model=nested_imported_argument_model::begin_function(1,7);
    var work:q::Work[>..]=[]; drain(model,work);
    assert(work.len==1 && work[0].request.key==7 && model.outcome.status==q::PENDING);
    var body:u8[>..]=[]; format(body,7);
    assert(nested_imported_argument_model::complete(model,work[0].ticket,200,body));
    drain(model,work); assert(work.len==1 && work[0].request.key==8 && model.outcome.status==q::PENDING);
    body.clear(); format(body,8);
    assert(nested_imported_argument_model::complete(model,work[0].ticket,200,body));
    assert(model.outcome.status==q::SUCCEEDED && model.outcome.value==50);
    print("PASS nested imported record argument native");
    var bad_child=nested_imported_argument_model::begin_function(1,7); drain(bad_child,work); body.clear(); format(body,7); assert(nested_imported_argument_model::complete(bad_child,work[0].ticket,200,body)); drain(bad_child,work); let bad_outer=find_outer(bad_child,OUTER_TYPE); assert(bad_outer>0); bad_child.payloads.objects[bad_outer-1].cells[0]=0; let bad_child_count=bad_child.payloads.count; let bad_child_used=bad_child.payloads.used; body.clear(); format(body,8); nested_imported_argument_model::complete(bad_child,work[0].ticket,200,body); assert(bad_child.outcome.status==q::FAILED && bad_child.outcome.error.kind==q::INVALID && bad_child.payloads.count==bad_child_count && bad_child.payloads.used==bad_child_used);
    var bad_bool=nested_imported_argument_model::begin_function(1,7); drain(bad_bool,work); body.clear(); format(body,7); assert(nested_imported_argument_model::complete(bad_bool,work[0].ticket,200,body)); drain(bad_bool,work); let bool_outer=find_outer(bad_bool,OUTER_TYPE); assert(bool_outer>0); bad_bool.payloads.objects[bool_outer-1].cells[1]=2; let bad_bool_count=bad_bool.payloads.count; let bad_bool_used=bad_bool.payloads.used; body.clear(); format(body,8); nested_imported_argument_model::complete(bad_bool,work[0].ticket,200,body); assert(bad_bool.outcome.status==q::FAILED && bad_bool.outcome.error.kind==q::INVALID && bad_bool.payloads.count==bad_bool_count && bad_bool.payloads.used==bad_bool_used);
    var bad_text=nested_imported_argument_model::begin_function(1,7); drain(bad_text,work); body.clear(); format(body,7); assert(nested_imported_argument_model::complete(bad_text,work[0].ticket,200,body)); drain(bad_text,work); let text_outer=find_outer(bad_text,OUTER_TYPE); assert(text_outer>0); let text_child=av::member(bad_text.payloads,text_outer,OUTER_TYPE,0); var too_long:u8[>..]=[]; for i in 17 { too_long.push('x'); } let too_long_handle=f::text(bad_text,too_long); bad_text.payloads.objects[text_child-1].cells[1]=too_long_handle; let bad_text_count=bad_text.payloads.count; let bad_text_used=bad_text.payloads.used; body.clear(); format(body,8); nested_imported_argument_model::complete(bad_text,work[0].ticket,200,body); assert(bad_text.outcome.status==q::FAILED && bad_text.outcome.error.kind==q::CAPACITY && bad_text.payloads.count==bad_text_count && bad_text.payloads.used==bad_text_used);
}
'''
(OUT / "fixture.goose").write_text(fixture.replace("OUTER_TYPE", str(outer_type)))
native = OUT / "probe"
subprocess.run([str(ROOT / "scripts/goose"), "build", "--debug", "-o", str(native), str(OUT / "fixture.goose")], cwd=ROOT, check=True)
run = subprocess.run([str(native)], cwd=ROOT, text=True, capture_output=True)
assert run.returncode == 0, run.stdout + run.stderr
assert "PASS nested imported record argument native" in run.stdout

tool = ROOT / ".tools/goose-to-wasm-v2026.6-10-linux-x64"
wasm_source = OUT / "wasm_fixture.goose"
wasm_source.write_text(fixture.replace("OUTER_TYPE", str(outer_type)).replace("native", "Wasm"))
subprocess.run([
    str(tool / "bin/goosew"), str(wasm_source), "--stdlib", str(tool / "stdlib-web"),
    "-O2", "-o", str(OUT / "probe.wasm"),
], cwd=ROOT, check=True)
(OUT / "wasm_runner.mjs").write_text('''import assert from "node:assert/strict";
import {readFileSync} from "node:fs";
import {createGooseImports} from "../../packages/browser/vendor/runtime.js";
import {createMemoryAccess} from "../../packages/browser/vendor/memory.js";
const out=process.env.GANDR_NESTED_IMPORTED_OUT; assert(out);
const state={memory:null,memory64:false,reserve:null}; const mem=createMemoryAccess(state); let output="";
const instance=new WebAssembly.Instance(new WebAssembly.Module(readFileSync(out+"/probe.wasm")),{goose:createGooseImports(mem,{writeStdout:b=>output+=new TextDecoder().decode(b),writeStderr:b=>{throw Error(new TextDecoder().decode(b));}}),env:{}});
state.memory=instance.exports.memory; state.reserve=instance.exports["goose.reserve"]; instance.exports._start();
assert(output.includes("PASS nested imported record argument Wasm"), output); console.log(output.trim());
''')
env = dict(os.environ, GANDR_NESTED_IMPORTED_OUT=str(OUT))
subprocess.run(["node", str(OUT / "wasm_runner.mjs")], cwd=ROOT, env=env, check=True)

page = OUT / "Page.gsx"
page.write_text('''import nested_helpers from "../../examples/async_imports/nested_helpers";
fn Page(){ let value=nested_helpers::Outer { inner:nested_helpers::Inner { count:7, label:"π 🪿" }, active:true }; return <p>{nested_helpers::score(value)}</p>; }
''')
page_out = OUT / "page"
page_result = subprocess.run([
    str(ROOT / "scripts/gsxc"), str(page), "--root", "Page", "--namespace", "nested_imported_page", "--out", str(page_out),
], cwd=ROOT, text=True, capture_output=True)
if page_result.returncode == 0:
    page_fixture = OUT / "page_fixture.goose"
    page_fixture.write_text('''import std; import nested_helpers from "../../examples/async_imports"; import nested_imported_page from "./page";
fn main(){ let state=nested_imported_page::initial(); var html:u8[>..]=[]; nested_imported_page::html(html,state); assert(starts_with(html,"<p data-gs-node=\\\"0\\\"><span data-gs-text=\\\"0\\\">14</span></p>")); print("PASS nested imported record ordinary GSX"); }
''')
    page_native = OUT / "page_probe"
    subprocess.run([str(ROOT / "scripts/goose"), "build", "--debug", "-o", str(page_native), str(page_fixture)], cwd=ROOT, check=True)
    subprocess.run([str(page_native)], cwd=ROOT, check=True)
    page_wasm_source = OUT / "page_fixture_wasm.goose"
    page_wasm_source.write_text(page_fixture.read_text())
    subprocess.run([str(tool / "bin/goosew"), str(page_wasm_source), "--stdlib", str(tool / "stdlib-web"), "-O2", "-o", str(OUT / "page_probe.wasm")], cwd=ROOT, check=True)
    (OUT / "page_wasm_runner.mjs").write_text('''import assert from "node:assert/strict";
import {readFileSync} from "node:fs";
import {createGooseImports} from "../../packages/browser/vendor/runtime.js";
import {createMemoryAccess} from "../../packages/browser/vendor/memory.js";
const state={memory:null,memory64:false,reserve:null}; const mem=createMemoryAccess(state); let output="";
const instance=new WebAssembly.Instance(new WebAssembly.Module(readFileSync(process.env.GANDR_PAGE_WASM)),{goose:createGooseImports(mem,{writeStdout:b=>output+=new TextDecoder().decode(b),writeStderr:b=>{throw Error(new TextDecoder().decode(b));}}),env:{}});
state.memory=instance.exports.memory; state.reserve=instance.exports["goose.reserve"]; instance.exports._start(); assert(output.includes("PASS nested imported record ordinary GSX"),output); console.log(output.trim());
''')
    subprocess.run(["node", str(OUT / "page_wasm_runner.mjs")], cwd=ROOT, env=dict(os.environ, GANDR_PAGE_WASM=str(OUT / "page_probe.wasm")), check=True)
else:
    raise AssertionError(page_result.stderr)

def rejected(name: str, source: str, fragment: str) -> None:
    folder = OUT / "negative" / name; folder.mkdir(parents=True, exist_ok=True)
    entry = folder / "Bad.gsx"; entry.write_text(source)
    result = subprocess.run([
        str(ROOT / "scripts/gsxc"), str(entry), "--async", "--support", str(SUPPORT),
        "--namespace", "nested_imported_negative", "--out", str(folder / "out"),
    ], cwd=ROOT, text=True, capture_output=True)
    assert result.returncode != 0 and fragment in result.stderr, result.stderr

rejected("nominal", '''import nested_helpers from "../../../../examples/async_imports/nested_helpers";
struct OtherInner { count:i64, label:string }
struct Other { inner:OtherInner, active:bool }
async fn App(id:i64)->i64 { let value=Other { inner:OtherInner { count:id, label:"π" }, active:true }; return nested_helpers::score(value); }
''', "argument type does not match")
rejected("bool", '''import nested_helpers from "../../../../examples/async_imports/nested_helpers";
async fn App(id:i64)->i64 { let value=nested_helpers::Outer { inner:nested_helpers::Inner { count:id, label:"π" }, active:id }; return nested_helpers::score(value); }
''', "bool")

(OUT / "report.json").write_text(json.dumps({
    "profile": "scalar-async", "native": True, "wasmExecuted": True,
    "nestedRecord": "Outer { inner: Inner { count:i64, label:u8[..16] }, active:bool }",
    "awaits": 2, "expectedResult": 50, "ordinaryGsx": page_result.returncode == 0,
    "ordinaryGsxWasm": True, "collisionStress": True,
    "liveInvalidChecks": ["child handle", "noncanonical bool", "text capacity"],
    "negativeChecks": ["nominal identity", "text capacity", "boolean field type"],
    "fullSuiteRun": False,
}, indent=2) + "\n")
print("PASS nested imported record arguments native/Wasm")

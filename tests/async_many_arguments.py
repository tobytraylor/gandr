#!/usr/bin/env python3
"""Eight-argument async/imported-helper native and Wasm proof."""
from pathlib import Path
import tempfile
import json, os, subprocess
ROOT = Path(__file__).resolve().parents[1]
OUT = ROOT / "build/async-many-arguments"
OUT.mkdir(parents=True, exist_ok=True)
subprocess.run([str(ROOT / "scripts/gsxc"), str(ROOT / "examples/async_imports/ManyArguments.gsx"), "--async", "--support", str(ROOT / "examples/async/capabilities.goose"), "--namespace", "many_argument_model", "--out", str(OUT)], cwd=ROOT, check=True)
fixture = '''import std;
import many_argument_model;
import many_helpers from "../../examples/async_imports";
import async_tasks from "../../packages/runtime/tasks";
namespace q=async_tasks;
fn main() {
    var model=many_argument_model::begin_function(1,7);
    var work:q::Work[>..]=[]; var body:u8[>..]=[];
    loop { let item,ok=q::take_work(model.scope); if !ok { break; } if item.kind==q::START { work.push(item); } }
    assert(work.len==1 && work[0].request.key==7);
    format(body,work[0].request.key);
    assert(many_argument_model::complete(model,work[0].ticket,200,body));
    assert(model.outcome.status==q::SUCCEEDED && model.outcome.value==35);
    print("PASS async imported eight-argument helper native");
}
'''
(OUT / "fixture.goose").write_text(fixture)
native = OUT / "probe"
subprocess.run([str(ROOT / "scripts/goose"), "build", "--debug", "-o", str(native), str(OUT / "fixture.goose")], cwd=ROOT, check=True)
run = subprocess.run([str(native)], cwd=ROOT, text=True, capture_output=True)
assert run.returncode == 0, run.stdout + run.stderr
assert "PASS async imported eight-argument helper native" in run.stdout
wasm_source = OUT / "wasm_fixture.goose"
wasm_source.write_text(fixture.replace("native", "Wasm"))
tool = ROOT / ".tools/goose-to-wasm-v2026.6-10-linux-x64"
subprocess.run([str(tool / "bin/goosew"), str(wasm_source), "--stdlib", str(tool / "stdlib-web"), "-O2", "-o", str(OUT / "probe.wasm")], cwd=ROOT, check=True)
env = dict(os.environ, GANDR_ASYNC_MANY_ARGUMENTS_OUT=str(OUT))
subprocess.run(["node", str(ROOT / "tests/async_many_arguments.mjs")], cwd=ROOT, env=env, check=True)

# The ordinary GSX path has separate imported-call lowering. Exercise it with
# a nested call so compiler argument lists cannot corrupt each other's order.
page = OUT / "Page.gsx"
page.write_text('import many_helpers from "../../examples/async_imports/many_helpers";\n'
                'fn Page(){ return <p>{many_helpers::sum8(many_helpers::sum8(1,2,3,4,5,6,7,8),1,2,3,4,5,6,7)}</p>; }\n')
subprocess.run([str(ROOT / "scripts/gsxc"), str(page), "--root", "Page", "--namespace", "many_arguments_page", "--out", str(OUT / "page")], cwd=ROOT, check=True)
page_probe = OUT / "page_probe.goose"
page_probe.write_text('''import std;
import many_arguments_page from "./page";
import many_helpers from "../../examples/async_imports";
fn main(){
    let state=many_arguments_page::initial();var html:u8[>..]=[];
    many_arguments_page::html(html,state);
    var found=false;for i in html.len {if starts_with(html[i..],">64<") {found=true;}}
    assert(found);print("PASS ordinary GSX nested eight-argument helpers");
}
''')
subprocess.run([str(ROOT / "scripts/goose"), "build", "--debug", "-o", str(OUT / "page_probe"), str(page_probe)], cwd=ROOT, check=True)
subprocess.run([str(OUT / "page_probe")], cwd=ROOT, check=True)
subprocess.run([str(tool / "bin/goosew"), str(page_probe), "--stdlib", str(tool / "stdlib-web"), "-O2", "-o", str(OUT / "page_probe.wasm")], cwd=ROOT, check=True)
subprocess.run(["node", str(ROOT / "tests/async_many_arguments.mjs")], cwd=ROOT, check=True,
               env={**env, "GANDR_ASYNC_MANY_ARGUMENTS_WASM": "page_probe.wasm", "GANDR_ASYNC_MANY_ARGUMENTS_EXPECT": "PASS ordinary GSX nested eight-argument helpers"})
with tempfile.TemporaryDirectory(prefix="gandr-argument-capacity-") as directory:
    wrong = Path(directory) / "Wrong.gsx"
    wrong.write_text("async fn take(a:i64,b:i64,c:i64,d:i64,e:i64)->i64 { return a; }\nasync fn App(id:i64)->i64 { return take(id,1,2,3); }\n")
    result = subprocess.run([str(ROOT / "scripts/gsxc"), str(wrong), "--async", "--support", str(ROOT / "examples/async/capabilities.goose"), "--out", str(Path(directory) / "wrong-out")], cwd=ROOT, text=True, capture_output=True)
    assert result.returncode != 0 and "argument count" in result.stderr, result.stderr
    # RequestContext is an implicit first slot.  Keep this as a durable
    # compiler/native-generation check: the four public arguments are stored
    # after the context slot, while runtime HTTP execution remains covered by
    # the server-function suite.
    shared = Path(directory) / "Shared.gsx"; server = Path(directory) / "Server.gsx"; component = Path(directory) / "Context.gsx"
    shared.write_text("async fn helper(id:i64)->i64 { return id; }\n")
    server.write_text("extern async fn pause(value:i64)->i64;\nserver async fn contextual(context:RequestContext,a:i64,b:i64,c:i64,d:i64)->i64 { let settled = pause(a); return context.user_id+a+b+c+d+settled; }\n")
    component.write_text("fn App(){ signal value=contextual(1,2,3,4); return <p>{value}</p>; }\n")
    context_out = Path(directory) / "context-out"
    result = subprocess.run([str(ROOT / "scripts/gsxc"), str(component), "--async-view", "--functions", str(shared), "--server-functions", str(server), "--support", str(ROOT / "tests/fixtures/context-reads/Support.goose"), "--support-namespace", "context_reads_support", "--namespace", "context_many_model", "--out", str(context_out)], cwd=ROOT, text=True, capture_output=True)
    assert result.returncode == 0, result.stderr
    manifest = json.loads((context_out / "server-functions.json").read_text())
    contextual = next(item for item in manifest["functions"] if item["name"] == "contextual")
    assert contextual["arguments"] == ["i64", "i64", "i64", "i64"]
    assert "context" not in contextual["arguments"]
    function_id = contextual["function"]
    context_fixture = Path(directory) / "context-fixture.goose"
    context_fixture.write_text(f'''import std;
import context_many_model_tasks from "./context-out";
import async_tasks from "{(ROOT / "packages/runtime/tasks").as_posix()}";
import async_tasks.async_values;
namespace q=async_tasks;
namespace av=async_values;
fn starts(m: context_many_model_tasks::Program&, out:q::Work[>..]&) {{ out.clear(); loop {{ let item,ok=q::take_work(m.scope); if !ok {{ break; }} if item.kind==q::START {{ out.push(item); }} }} }}
fn main() {{
    var model=context_many_model_tasks::begin_arguments({function_id},[1,2,3,4],0,1000,av::Store{{}},101);
    var work:q::Work[>..]=[]; starts(model,work); assert(work.len==1 && model.outcome.status==q::PENDING);
    var body:u8[>..]=[]; format(body,7); assert(context_many_model_tasks::complete(model,work[0].ticket,200,body));
    assert(model.outcome.status==q::SUCCEEDED && model.outcome.value==118); print("PASS server context four public args native/Wasm");
}}
''')
    context_native = context_out / "context-probe"
    built = subprocess.run([str(ROOT / "scripts/goose"), "build", "--debug", "-o", str(context_native), str(context_fixture)], cwd=ROOT, text=True, capture_output=True)
    assert built.returncode == 0, built.stdout + built.stderr
    context_run = subprocess.run([str(context_native)], cwd=ROOT, text=True, capture_output=True)
    assert context_run.returncode == 0 and "PASS server context four public args" in context_run.stdout, context_run.stdout + context_run.stderr
    context_wasm = context_out / "context-probe.wasm"
    subprocess.run([str(tool / "bin/goosew"), str(context_fixture), "--stdlib", str(tool / "stdlib-web"), "-O2", "-o", str(context_wasm)], cwd=ROOT, check=True)
    subprocess.run(["node", str(ROOT / "tests/async_many_arguments.mjs")], cwd=ROOT, env={**os.environ, "GANDR_ASYNC_MANY_ARGUMENTS_OUT": str(context_out), "GANDR_ASYNC_MANY_ARGUMENTS_WASM": "context-probe.wasm", "GANDR_ASYNC_MANY_ARGUMENTS_EXPECT": "PASS server context four public args native/Wasm"}, check=True)
(OUT / "report.json").write_text(json.dumps({"arity":8,"native":True,"wasmExecuted":True,"importedHelper":True,"ordinaryGsxNestedHelper":True,"requestContextPublicArity":4,"requestContextWasmExecuted":True,"fullSuiteRun":False}, indent=2)+"\n")
print("PASS async imported eight-argument helper native/Wasm")

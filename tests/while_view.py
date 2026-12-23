"""Focused async-view proof for independent while continuations.

The source deliberately has two different CPU lengths.  The native probe drains
continuations and external requests through the generated owner API; the browser
probe resumes the same image and holds both fetches to verify coherent publish.
"""
from pathlib import Path
import subprocess

ROOT = Path(__file__).resolve().parents[1]
OUT = ROOT / "build" / "while-view"
OUT.mkdir(parents=True, exist_ok=True)
SOURCE = ROOT / "examples/async/WhileView.gsx"
FUNCTIONS = ROOT / "examples/async/WhileViewFunctions.gsx"
SUPPORT = ROOT / "examples/async/signal-capabilities.goose"
NAMESPACE = "async_view_yield_model"

subprocess.run([
    str(ROOT / "scripts/gsxc"), str(SOURCE), "--async-view",
    "--functions", str(FUNCTIONS), "--support", str(SUPPORT),
    "--support-namespace", "async_signal_model_support",
    "--namespace", NAMESPACE, "--out", str(OUT),
], cwd=ROOT, check=True)

model = OUT / f"{NAMESPACE}.goose"
owner = OUT / f"{NAMESPACE}_owner.goose"
assert model.exists() and owner.exists()

# Keep the host interaction in Goose: no test-side scheduler or generated-code
# rewriting.  CONTINUE turns are allowed to interleave with START requests.
probe = OUT / "conformance.goose"
probe.write_text(f'''import std;
import os;
import async_tasks from "../../packages/runtime/tasks";
import {NAMESPACE};
import {NAMESPACE}_owner;
namespace q=async_tasks;
fn answer(m:{NAMESPACE}_owner::Owner&, work:q::Work&) {{
    var body:u8[>..]=[];
    format(body, work.request.key);
    assert({NAMESPACE}_owner::complete(m, work.ticket, 200, body));
}}
fn main() {{
    var m={NAMESPACE}_owner::begin();
    var turns:i64=0; var starts:i64=0; var claims:i64=0; var accepted:i64=0; var rounds:i64=0;
    loop {{
        rounds+=1; assert(rounds<10000);
        let work,ok={NAMESPACE}_owner::take_work(m);
        if ok {{
            if work.kind==q::START {{ starts+=1; answer(m,work); }}
            else if work.kind==q::CONTINUE {{ turns+=1; claims+=1; }}
        }} else if claims>0 {{
            let resumed={NAMESPACE}_owner::continue_pending(m);
            assert(resumed>0); accepted+=resumed; claims=0;
        }} else if {NAMESPACE}_owner::has_continuations(m) {{
            let resumed={NAMESPACE}_owner::continue_pending(m);
            assert(resumed>0); accepted+=resumed;
        }} else {{ break; }}
    }}
    assert(starts==2 && turns>0 && accepted>=2 && m.status==q::SUCCEEDED);
    assert(m.published.v1==10000 && m.published.v2==15001 && m.published.v3==25001);
    let image:{NAMESPACE}::State[1]=[m.published];
    assert(write_file("{OUT}/state.bin",to_bytes(image)));
    var html:u8[>..]=[];
    {NAMESPACE}::html(html,m.published);
    assert(write_file("{OUT}/initial.html",html));
    print("PASS async-view while native aggregate continuation proof");
}}
''')
subprocess.run([
    str(ROOT / "scripts/goose"), "build", "--debug",
    "--stdlib", str(ROOT / ".tools/goose-v2026.6-linux-x64/stdlib"),
    "-o", str(OUT / "conformance"), str(probe),
], cwd=ROOT, check=True)
subprocess.run([str(OUT / "conformance")], cwd=ROOT, check=True)

tool = ROOT / ".tools/goose-to-wasm-v2026.6-10-linux-x64"
subprocess.run([
    str(tool / "bin/goosew"), str(OUT / "client.goose"),
    "--stdlib", str(tool / "stdlib-web"), "-O2", "--wasm-max-pages", "256",
    "-o", str(OUT / "client.wasm"),
], cwd=ROOT, check=True)
subprocess.run(["node", str(ROOT / "tests/while_view.mjs")], cwd=ROOT, check=True)

# Exercise the alternate root emitter as well.  This is deliberately a
# temporary source wrapper, so the public fixture remains a single App root.
SHELL_NS = "async_view_yield_shell"
SHELL_OUT = ROOT / "build" / "while-view-shell"
SHELL_OUT.mkdir(parents=True, exist_ok=True)
shell_source = SHELL_OUT / "WhileViewShell.gsx"
shell_source.write_text(SOURCE.read_text() + "\nfn Shell() { return (<App/>); }\n")
subprocess.run([
    str(ROOT / "scripts/gsxc"), str(shell_source), "--root", "Shell",
    "--async-view", "--functions", str(FUNCTIONS), "--support", str(SUPPORT),
    "--support-namespace", "async_signal_model_support",
    "--namespace", SHELL_NS, "--out", str(SHELL_OUT),
], cwd=ROOT, check=True)
shell_probe = SHELL_OUT / "conformance.goose"
shell_probe.write_text(
    probe.read_text().replace(NAMESPACE, SHELL_NS).replace(str(OUT), str(SHELL_OUT))
)
shell_executable = SHELL_OUT / "conformance"
subprocess.run([
    str(ROOT / "scripts/goose"), "build", "--debug",
    "--stdlib", str(ROOT / ".tools/goose-v2026.6-linux-x64/stdlib"),
    "-o", str(shell_executable), str(shell_probe),
], cwd=ROOT, check=True)
shell_native = subprocess.check_output([str(shell_executable)], cwd=ROOT, text=True)
(SHELL_OUT / "native.txt").write_text(shell_native)
subprocess.run([
    str(tool / "bin/goosew"), str(shell_probe), "--stdlib", str(tool / "stdlib-web"),
    "-O2", "--wasm-max-pages", "256", "-o", str(SHELL_OUT / "conformance.wasm"),
], cwd=ROOT, check=True)
(SHELL_OUT / "run_conformance.mjs").write_text('''import assert from "node:assert/strict";
import {readFileSync} from "node:fs";
import {createGooseImports} from "../../packages/browser/vendor/runtime.js";
import {createMemoryAccess} from "../../packages/browser/vendor/memory.js";
const state={memory:null,memory64:false,reserve:null}; let output="";
const goose=createGooseImports(createMemoryAccess(state),{writeStdout:b=>output+=new TextDecoder().decode(b),writeStderr:b=>{throw Error(new TextDecoder().decode(b));}});
const {instance}=await WebAssembly.instantiate(readFileSync(new URL("conformance.wasm",import.meta.url)),{goose,env:{gs_os_arg_count:()=>0n,gs_os_arg:()=>{throw Error("unexpected args");},gs_os_write_file:()=>1}});
state.memory=instance.exports.memory; state.reserve=instance.exports["goose.reserve"]; instance.exports._start();
assert.equal(output,readFileSync(new URL("native.txt",import.meta.url),"utf8"));
console.log("PASS alternate async-view root native/Wasm aggregate proof");
''')
subprocess.run(["node", str(SHELL_OUT / "run_conformance.mjs")], cwd=ROOT, check=True)
print("PASS async-view while native/Wasm proof")

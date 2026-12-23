"""Focused B305 enum argument/result codec proof (native/Wasm build follows)."""
from pathlib import Path
import json
import shutil
import subprocess
import tempfile

ROOT = Path(__file__).resolve().parents[1]
with tempfile.TemporaryDirectory(prefix="gandr-server-enum-", dir=ROOT / "build") as raw:
    tree = Path(raw)
    fixture = tree / "fixture"
    shutil.copytree(ROOT / "examples" / "server_enums", fixture)
    out = tree / "out"
    result = subprocess.run([
        str(ROOT / "scripts" / "gsxc"), str(fixture / "Component.gsx"),
        "--async-view", "--functions", str(fixture / "Functions.gsx"),
        "--server-functions", str(fixture / "Server.gsx"),
        "--support", str(ROOT / "examples" / "server_functions" / "capabilities.goose"),
        "--namespace", "server_enum_fixture", "--out", str(out),
    ], cwd=ROOT, capture_output=True, text=True)
    assert result.returncode == 0, result.stdout + result.stderr
    manifest = json.loads((out / "server-functions.json").read_text())
    endpoint = next(item for item in manifest["functions"] if item["name"] == "getLocale")
    assert endpoint["arguments"] == ["messages::Locale"]
    assert endpoint["result"] == "messages::Locale"
    original_url = endpoint["url"]
    messages = fixture / "messages.goose"
    messages.write_text("namespace messages; enum Locale { en, fr, es, de }\n")
    changed = subprocess.run([
        str(ROOT / "scripts" / "gsxc"), str(fixture / "Component.gsx"),
        "--async-view", "--functions", str(fixture / "Functions.gsx"),
        "--server-functions", str(fixture / "Server.gsx"),
        "--support", str(ROOT / "examples" / "server_functions" / "capabilities.goose"),
        "--namespace", "server_enum_fixture", "--out", str(out),
    ], cwd=ROOT, capture_output=True, text=True)
    assert changed.returncode == 0, changed.stdout + changed.stderr
    changed_manifest = json.loads((out / "server-functions.json").read_text())
    changed_url = next(item["url"] for item in changed_manifest["functions"] if item["name"] == "getLocale")
    assert changed_url != original_url
    # Restore the three-member contract for the generated codec proof below.
    messages.write_text("namespace messages; enum Locale { en, fr, es }\n")
    result = subprocess.run([
        str(ROOT / "scripts" / "gsxc"), str(fixture / "Component.gsx"),
        "--async-view", "--functions", str(fixture / "Functions.gsx"),
        "--server-functions", str(fixture / "Server.gsx"),
        "--support", str(ROOT / "examples" / "server_functions" / "capabilities.goose"),
        "--namespace", "server_enum_fixture", "--out", str(out),
    ], cwd=ROOT, capture_output=True, text=True)
    assert result.returncode == 0, result.stdout + result.stderr
    manifest = json.loads((out / "server-functions.json").read_text())
    endpoint = next(item for item in manifest["functions"] if item["name"] == "getLocale")
    rpc = (out / "server_enum_fixture_rpc.goose").read_text()
    assert "value==0 || value==1 || value==2" in rpc
    assert "invalid typed arguments" in rpc
    rpc_path = out / "server_enum_fixture_rpc.goose"
    rpc_path.write_text(rpc_path.read_text() + '''
export fn test_enum_decode(body:const u8[:]) -> bool {
    let args,ok=decode_legacy(body,1); return ok && args[0]==1;
}
''')
    harness = out / "enum_harness.goose"
    harness.write_text('''import std;
import messages from "''' + str(fixture) + '''";
    import server_enum_fixture_tasks;
import async_tasks from "''' + str(ROOT / "packages" / "runtime" / "tasks") + '''";
import server_enum_fixture_browser_tasks;
import server_enum_fixture_rpc;
fn main() {
    let valid = server_enum_fixture_tasks::begin_arguments(1, [1]);
    assert(valid.outcome.status == async_tasks::SUCCEEDED && valid.outcome.value == 1);
    let invalid = server_enum_fixture_tasks::begin_arguments(1, [99]);
    assert(invalid.outcome.status == async_tasks::FAILED);
    var remote = server_enum_fixture_browser_tasks::begin_arguments(1, [1]);
    let work,started=async_tasks::take_work(remote.scope); assert(started);
    let packet=work.request.bytes[..work.request.size]; let split=find(packet,"\\n"); assert(split>0);
    assert(server_enum_fixture_rpc::test_enum_decode(packet[split+1..]));
    var encoded:u8[>..]=[]; assert(server_enum_fixture_tasks::encode_result(encoded,valid,1)); assert(encoded=="GSX1\\n1\\n");
    assert(server_enum_fixture_browser_tasks::complete(remote,work.ticket,200,"GSX1\\n1\\n"));
    assert(remote.outcome.status == async_tasks::SUCCEEDED && remote.outcome.value == 1);
}
''')
    native = out / "enum_harness"
    built = subprocess.run([str(ROOT / "scripts" / "goose"), "build", "--debug",
                            "-o", str(native), str(harness)], cwd=ROOT,
                           capture_output=True, text=True)
    assert built.returncode == 0, built.stdout + built.stderr
    ran = subprocess.run([str(native)], cwd=ROOT, capture_output=True, text=True)
    assert ran.returncode == 0, ran.stdout + ran.stderr
    print("PASS native enum result round-trip and unknown argument rejection")
    # Call the generated decoder itself inside its namespace. This avoids
    # pretending to implement the server transport's private gs_rref ABI.
    dispatcher = out / "enum_decode_harness.goose"
    dispatcher.write_text('''import std;
import messages from "''' + str(fixture) + '''";
import async_tasks from "''' + str(ROOT / "packages" / "runtime" / "tasks") + '''";
import server_enum_fixture_rpc;
fn main(){
    assert(!server_enum_fixture_rpc::test_enum_decode("99"));
    assert(server_enum_fixture_rpc::test_enum_decode("1"));
}
''')
    (out / "enum-host.c").write_text(r'''#include <stdint.h>
int64_t r_now(void){return 0;} int r_get(void){return 0;} int r_timer(void){return 0;}
int r_cancel(void){return 1;} int r_request_body(void){return 0;} int r_reply_type(void){return 1;}
''')
    (out / "enum_decode_harness.build").write_text('c_sources = ["enum-host.c"];\n')
    dispatcher_bin = out / "enum_decode_harness"
    built = subprocess.run([str(ROOT / "scripts" / "goose"), "build", "--debug",
                            "-o", str(dispatcher_bin), str(dispatcher)], cwd=ROOT,
                           capture_output=True, text=True)
    assert built.returncode == 0, built.stdout + built.stderr
    ran = subprocess.run([str(dispatcher_bin)], cwd=ROOT, capture_output=True, text=True)
    assert ran.returncode == 0, ran.stdout + ran.stderr
    print("PASS generated native enum decoder rejects unknown and accepts declared value")
    wasm_source = out / "enum_wasm_harness.goose"
    wasm_source.write_text('''import std;
import messages from "''' + str(fixture) + '''";
import async_tasks from "''' + str(ROOT / "packages" / "runtime" / "tasks") + '''";
import async_tasks.async_frames;
import async_tasks.async_values;
import server_enum_fixture_browser_tasks;
import async_tasks;
export fn valid_value() -> i64 { var state = server_enum_fixture_browser_tasks::begin_arguments(1, [1]); let work,ok=async_tasks::take_work(state.scope); if !ok { return -1; } if !server_enum_fixture_browser_tasks::complete(state,work.ticket,200,"GSX1\\n1\\n") { return -2; } return state.outcome.value; }
export fn invalid_status() -> i64 { let state = server_enum_fixture_browser_tasks::begin_arguments(1, [99]); return state.outcome.status; }
fn main() {}
''')
    wasm = out / "enum.wasm"
    wasm_tool = ROOT / ".tools" / "goose-to-wasm-v2026.6-10-linux-x64" / "bin" / "goosew"
    wasm_stdlib = ROOT / ".tools" / "goose-to-wasm-v2026.6-10-linux-x64" / "stdlib-web"
    built = subprocess.run([str(wasm_tool), str(wasm_source), "--stdlib", str(wasm_stdlib),
                            "-O2", "-o", str(wasm)], cwd=ROOT,
                           capture_output=True, text=True)
    assert built.returncode == 0, built.stdout + built.stderr
    browser = out / "enum_wasm_check.mjs"
    browser.write_text('''import assert from "node:assert/strict";
import {readFileSync} from "node:fs";
import {createGooseImports} from "''' + str(ROOT / "packages/browser/vendor/runtime.js") + '''";
import {createMemoryAccess} from "''' + str(ROOT / "packages/browser/vendor/memory.js") + '''";
const state={memory:null,memory64:false,reserve:null};
const goose=createGooseImports(createMemoryAccess(state),{writeStdout:()=>{},writeStderr:b=>{throw Error(new TextDecoder().decode(b));}});
const {instance}=await WebAssembly.instantiate(readFileSync("''' + str(wasm) + '''"),{goose,env:{}});
state.memory=instance.exports.memory; state.reserve=instance.exports["goose.reserve"];
assert.equal(instance.exports.invalid_status(),3n);
assert.equal(instance.exports.valid_value(),1n);
console.log("PASS Wasm enum admission and completed result decoding");
''')
    browser_run = subprocess.run(["node", str(browser)], cwd=ROOT,
                                 capture_output=True, text=True)
    assert browser_run.returncode == 0, browser_run.stdout + browser_run.stderr
    print(browser_run.stdout.strip())
print("PASS fieldless enum server argument/result schema and strict codec generation")

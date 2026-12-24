#!/usr/bin/env python3
"""B004 CONTINUE protocol fixture and staged native-probe contract."""
from pathlib import Path
import hashlib
import json
import os

ROOT = Path(__file__).resolve().parents[1]
OUT = Path(os.environ.get("GANDR_CONTINUE_OUT", ROOT / "build/server-continuations")).resolve()
SOURCES = [
    ROOT / "examples/actions/Continue.gsx",
    ROOT / "examples/actions/ContinueServer.gsx",
    ROOT / "examples/actions/ContinueBackend.goose",
    ROOT / "examples/server_functions/ContinueFunctions.gsx",
    ROOT / "examples/server_functions/ContinueServer.gsx",
    ROOT / "examples/server_functions/ContinueCapabilities.goose",
]
PROBE_TEMPLATE = ROOT / "tests/fixtures/b004_continue_rpc_probe.goose.in"
CONTRACT = {
    "continuationTag": "positive monotonic per owner; -1 is deadline-reserved",
    "yield": "CONTINUE schedules one zero-delay r_timer and never r_get",
    "resume": "matching owner/id/tag only; stale, wrong-owner and duplicate wakes make no progress",
    "isolation": "two concurrent request IDs have independent continuation bindings",
    "shutdown": "deadline wins; disconnect drains continuation and releases capacity",
    "profiles": ["server action owner", "public server-function RPC adapter"],
    "claims": "bounded protocol correctness only; no performance/full transport claim",
}
assert all(path.is_file() for path in SOURCES), SOURCES
assert PROBE_TEMPLATE.is_file(), PROBE_TEMPLATE
OUT.mkdir(parents=True, exist_ok=True)
(OUT / "contract.json").write_text(json.dumps(CONTRACT, indent=2) + "\n")
(OUT / "plan.json").write_text(json.dumps({
    "sources": {str(path.relative_to(ROOT)): hashlib.sha256(path.read_bytes()).hexdigest() for path in SOURCES},
    "probeTemplate": str(PROBE_TEMPLATE.relative_to(ROOT)),
    "nativeExterns": ["r_now", "r_get", "r_timer", "r_cancel", "r_request_body", "r_reply_type"],
    "generatedEntryPoints": ["rpc::handle", "rpc::complete", "rpc::closed"],
    "semanticRun": "runs against the frozen action/native continuation adapter",
}, indent=2) + "\n")

import subprocess

def run(command, **kwargs):
    return subprocess.run([str(value) for value in command], cwd=ROOT, check=True, **kwargs)

server_out = OUT / "server-generated"
run([ROOT / "scripts/gsxc", ROOT / "examples/server_functions/ContinueComponent.gsx",
     "--async-view", "--functions", ROOT / "examples/server_functions/ContinueFunctions.gsx",
     "--server-functions", ROOT / "examples/server_functions/ContinueServer.gsx",
     "--support", ROOT / "examples/server_functions/ContinueCapabilities.goose",
     "--support-namespace", "continue_server_support", "--namespace",
     "continue_server_model", "--out", server_out])
manifest = json.loads((server_out / "server-functions.json").read_text())
function = next(item for item in manifest["functions"] if item["name"] == "runContinuation")
endpoint = function["url"]
action_out = OUT / "action-generated"
run([ROOT / "scripts/gsxc", ROOT / "examples/actions/Continue.gsx", "--root", "App",
     "--actions", "--functions", ROOT / "examples/actions/Functions.gsx",
     "--server-functions", ROOT / "examples/actions/ContinueServer.gsx",
     "--support", ROOT / "examples/actions/ContinueBackend.goose",
     "--support-namespace", "continue_action_support", "--namespace",
     "continue_action_model", "--out", action_out])
action_manifest = json.loads((action_out / "manifest.json").read_text())
fields = {item["name"]: item for item in action_manifest["fields"]}
action = action_manifest["actions"][0]
result_field = fields["result"]["field"]
action_rpc_manifest = json.loads((action_out / "server-functions.json").read_text())
action_endpoint = next(item["url"] for item in action_rpc_manifest["functions"] if item["name"] == "runContinuation")
action_model = action_out / "continue_action_model.goose"
action_owner = action_out / "continue_action_model_owner.goose"
ssr_probe = action_out / "ssr_probe.goose"
ssr_probe.write_text(f'''import std;
import os;
import continue_action_model;
import continue_action_model_owner;
import continue_action_model_tasks;
import async_tasks from "{ROOT / 'packages/runtime/tasks'}";
namespace model=continue_action_model; namespace owner=continue_action_model_owner;
fn main() {{
    var m=owner::begin(); assert(model::valid(m.published));
    var image:model::State[1]=[m.published]; assert(write_file("{OUT / 'initial.bin'}",to_bytes(image)));
    var html:u8[>..]=[]; model::html(html,m.published); assert(write_file("{OUT / 'initial.html'}",html));
    assert(owner::stage(m,{action['event']})!=0); owner::flush(m);
    var starts:i64=0; var continuations:i64=0;
    for turn in 256 {{ let work,ok=owner::take_work(m); if !ok {{ break; }}
        if work.kind==async_tasks::START {{ starts+=1; var body:u8[>..]=[]; format(body,if starts==1 {{ 5000 }} else {{ 5001 }}); assert(owner::complete(m,work.ticket,200,body)); }}
        else if work.kind==async_tasks::CONTINUE {{ continuations+=1; assert(owner::continue_work(m,work.ticket.owner)); }}
    }}
    assert(starts==2 && continuations>0 && m.status==async_tasks::SUCCEEDED);
    var response:u8[>..]=[]; assert(continue_action_model_tasks::encode_result(response,m.jobs[{action['target']}].program,{action['function']})); assert(write_file("{OUT / 'response.txt'}",response));
    print("PASS B004 action SSR initial image");
}}
''')
run([ROOT / "scripts/goose", "build", "--debug", "-o", action_out / "ssr_probe", ssr_probe])
ssr = subprocess.run([str(action_out / "ssr_probe")], cwd=ROOT, text=True, capture_output=True)
(OUT / "action-ssr-output.log").write_text(ssr.stdout + ssr.stderr)
if ssr.returncode != 0:
    raise subprocess.CalledProcessError(ssr.returncode, ssr.args, ssr.stdout, ssr.stderr)
run([ROOT / ".tools/goose-to-wasm-v2026.6-10-linux-x64/bin/goosew", action_out / "client.goose",
     "--stdlib", ROOT / ".tools/goose-to-wasm-v2026.6-10-linux-x64/stdlib-web",
     "-O2", "--wasm-max-pages", "256", "-o", OUT / "client.wasm"])
(OUT / "manifest.json").write_text((action_out / "manifest.json").read_text())
(OUT / "plan.json").write_text(json.dumps({
    "eventId": action["event"], "inputField": fields["input"]["id"],
    "resultField": fields["result"]["id"], "expectedResult": 15001,
    "inputValue": 5000, "endpoint": action_endpoint, "responsePath": str(OUT / "response.txt"),
    "actionFunction": action.get("function"),
}, indent=2) + "\n")
probe = server_out / "native_continue_probe.goose"
probe.write_text((ROOT / "tests/fixtures/b004_continue_rpc_probe.goose.in").read_text()
                 .replace("__RPC__", "continue_server_model_rpc")
                 .replace("__MODEL__", "continue_server_model_tasks")
                 .replace("__TASKS__", str(ROOT / "packages/runtime/tasks"))
                 .replace("__RPC_PATH__", endpoint)
                 .replace("__NATIVE_HOST__", "false"))
host = server_out / "continue-host.c"
host.write_bytes((ROOT / "tests/fixtures/b004_continue_rpc_host.c").read_bytes())
(server_out / "native_continue_probe.build").write_text('c_sources=["continue-host.c"];\n')
native = server_out / "native_continue_probe"
run([ROOT / "scripts/goose", "build", "--debug", "-o", native, probe])
result = subprocess.run([str(native)], cwd=ROOT, text=True, capture_output=True, check=True)
(OUT / "native-rpc-output.log").write_text(result.stdout + result.stderr)
assert "PASS RPC continuation tag limit fails before integer overflow" in result.stdout
print(result.stdout, end="")

# Test-only native-host support copy: the checked-in capability remains the
# ordinary portable adapter while this copy exposes start/cancel for the
# generated native-host lowering and C adapter-routing assertions.
host_support = server_out / "ContinueHostCapabilities.goose"
host_support.write_text(
    (ROOT / "examples/server_functions/ContinueCapabilities.goose").read_text()
    .replace("namespace continue_server_support;", "namespace continue_server_host_support;")
    + "\nextern fn r_get(id:i64, tag:i32, port:i32, path:const u8[:]) -> bool;\n"
      "extern fn r_adapter_cancel(id:i64, tag:i32) -> bool;\n"
      "fn start(id:i64, tag:i32, port:i32, request:const async_tasks::Request&) -> bool {\n"
      "    return r_get(id, tag, port, request.bytes[..request.size]);\n"
      "}\n"
      "fn cancel(id:i64, tag:i32) -> bool { return r_adapter_cancel(id, tag); }\n"
)
host_out = OUT / "server-host-generated"
run([ROOT / "scripts/gsxc", ROOT / "examples/server_functions/ContinueComponent.gsx",
     "--async-view", "--native-host", "--functions", ROOT / "examples/server_functions/ContinueFunctions.gsx",
     "--server-functions", ROOT / "examples/server_functions/ContinueServer.gsx",
     "--support", host_support, "--support-namespace", "continue_server_host_support",
     "--namespace", "continue_host_model", "--out", host_out])
host_manifest = json.loads((host_out / "server-functions.json").read_text())
host_endpoint = next(item for item in host_manifest["functions"] if item["name"] == "runContinuation")["url"]
host_probe = host_out / "native_host_continue_probe.goose"
host_probe.write_text((ROOT / "tests/fixtures/b004_continue_rpc_probe.goose.in").read_text()
                      .replace("__RPC__", "continue_host_model_rpc")
                      .replace("__MODEL__", "continue_host_model_tasks")
                      .replace("__TASKS__", str(ROOT / "packages/runtime/tasks"))
                      .replace("__RPC_PATH__", host_endpoint)
                      .replace("__NATIVE_HOST__", "true"))
host_c = host_out / "continue-host.c"
host_c.write_bytes((ROOT / "tests/fixtures/b004_continue_rpc_host.c").read_bytes())
(host_out / "native_host_continue_probe.build").write_text('c_sources=["continue-host.c"];\n')
host_native = host_out / "native_host_continue_probe"
run([ROOT / "scripts/goose", "build", "--debug", "-o", host_native, host_probe])
host_result = subprocess.run([str(host_native)], cwd=ROOT, text=True, capture_output=True)
(OUT / "native-host-rpc-output.log").write_text(host_result.stdout + host_result.stderr)
if host_result.returncode != 0:
    raise RuntimeError(f"native-host RPC probe failed; see {OUT / 'native-host-rpc-output.log'}")
assert "PASS RPC continuation tag limit fails before integer overflow" in host_result.stdout
print(host_result.stdout, end="")

portable_probe = action_out / "portable_continue_probe.goose"
portable_probe.write_text((ROOT / "tests/fixtures/b004_continue_action_probe.goose.in").read_text()
    .replace("__TASKS__", str(ROOT / "packages/runtime/tasks"))
    .replace("__TARGET__", str(action["target"]))
    .replace("__EVENT__", str(action["event"]))
    .replace("__RESULT_FIELD__", result_field))

portable_native = action_out / "portable_continue_probe"
run([ROOT / "scripts/goose", "build", "--debug", "-o", portable_native, portable_probe])
portable_native_result = subprocess.run([str(portable_native)], cwd=ROOT, text=True, capture_output=True)
(OUT / "action-owner-native.log").write_text(portable_native_result.stdout + portable_native_result.stderr)
if portable_native_result.returncode != 0:
    raise RuntimeError(f"portable native probe failed; see {OUT / 'action-owner-native.log'}")
portable_wasm = action_out / "portable_continue_probe.wasm"
run([ROOT / ".tools/goose-to-wasm-v2026.6-10-linux-x64/bin/goosew", portable_probe,
     "--stdlib", ROOT / ".tools/goose-to-wasm-v2026.6-10-linux-x64/stdlib-web",
     "-O2", "--wasm-max-pages", "256", "-o", portable_wasm])
runner = OUT / "action-owner-wasm.mjs"
runner.write_text(f'''import {{readFileSync}} from "node:fs";
import {{createGooseImports}} from "{ROOT / 'packages/browser/vendor/runtime.js'}";
import {{createMemoryAccess}} from "{ROOT / 'packages/browser/vendor/memory.js'}";
const s={{memory:null,memory64:false,reserve:null}};let text="";
const mem=createMemoryAccess(s);const imports=createGooseImports(mem,{{writeStdout:b=>text+=new TextDecoder().decode(b),writeStderr:b=>{{throw Error(new TextDecoder().decode(b));}}}});
const i=await WebAssembly.instantiate(readFileSync("{portable_wasm}"),{{goose:imports}});s.memory=i.instance.exports.memory;s.reserve=i.instance.exports["goose.reserve"];i.instance.exports._start();
if(text!=={json.dumps(portable_native_result.stdout)})throw Error("action owner native/Wasm mismatch");console.log(text.trim());
''')
wasm_result = subprocess.run(["node", str(runner)], cwd=ROOT, text=True, capture_output=True)
(OUT / "action-owner-wasm.log").write_text(wasm_result.stdout + wasm_result.stderr)
if wasm_result.returncode != 0:
    raise RuntimeError(f"portable Wasm probe failed; see {OUT / 'action-owner-wasm.log'}")
assert "PASS B004 action owner continuation" in wasm_result.stdout

# Run the generated-client bridge proof only after all native/Wasm artifacts
# and the real response oracle are present.  The bridge runner owns its
# browser/task-host assertions; this Python harness records its exact output.
bridge = subprocess.run(
    ["node", str(ROOT / "tests/b004_continue_protocol.mjs")],
    cwd=ROOT, text=True, capture_output=True,
    env={**os.environ, "GANDR_CONTINUE_OUT": str(OUT)},
)
(OUT / "bridge-output.log").write_text(bridge.stdout + bridge.stderr)
if bridge.returncode != 0:
    raise RuntimeError(f"generated-client bridge proof failed; see {OUT / 'bridge-output.log'}")
print(bridge.stdout, end="")

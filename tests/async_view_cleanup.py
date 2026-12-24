"""Focused B008 async-view scalar-cleanup native and browser lifecycle proof."""
from pathlib import Path
import hashlib, json, os, subprocess

ROOT = Path(__file__).resolve().parents[1]
OUT = Path(os.environ.get("GANDR_ASYNC_CLEANUP_OUT", ROOT / "build/async-view-cleanup")).resolve()
OUT.mkdir(parents=True, exist_ok=True)
SRC = ROOT / "examples/async_effects/CleanupComponent.gsx"
FUN = ROOT / "examples/async_effects/CleanupFunctions.gsx"
SUP = ROOT / "examples/async_effects/cleanup_capabilities.goose"
GSXC = Path(os.environ.get("B008_GSXC", ROOT / "scripts/gsxc"))
NS = "async_view_cleanup"

def run(cmd, **kw):
    return subprocess.run(cmd, cwd=ROOT, check=True, **kw)

run([str(GSXC), str(SRC), "--async-view", "--functions", str(FUN), "--support", str(SUP),
     "--support-namespace", "async_cleanup_support", "--namespace", NS, "--out", str(OUT)])
manifest = json.loads((OUT / "manifest.json").read_text())
assert len(manifest.get("effects", [])) == 1
trigger = manifest["effects"][0]
result_field = next(field for field in manifest["fields"] if field["name"] == "result")
assert trigger.get("deps", 0) & (1 << result_field["id"])

probe = OUT / "native_probe.goose"
probe.write_text(f'''import std; import os; import async_tasks from "{ROOT}/packages/runtime/tasks"; import {NS}; import {NS}_owner;
namespace q=async_tasks;
fn main() {{ var m={NS}_owner::begin(); var starts:i64=0;
 loop {{ let work,ok={NS}_owner::take_work(m); if ok {{ if work.kind==q::START {{ starts+=1; var body:u8[>..]=[]; format(body,"10"); assert({NS}_owner::complete(m,work.ticket,200,body)); }} }} else if {NS}_owner::continue_pending(m)>0 {{ }} else {{ break; }} }}
 assert(starts==1 && m.status==q::SUCCEEDED && {NS}::valid(m.published)); var html:u8[>..]=[]; {NS}::html(html,m.published); var image:{NS}::State[1]=[m.published]; assert(write_file("{OUT}/state.bin",to_bytes(image))); assert(write_file("{OUT}/initial.html",html)); print("PASS native cleanup SSR inert"); }}
''')
run([str(ROOT / "scripts/goose"), "build", "--debug", "--stdlib", str(ROOT / ".tools/goose-v2026.6-linux-x64/stdlib"), "-o", str(OUT / "native_probe"), str(probe)])
native = subprocess.run([str(OUT / "native_probe")], cwd=ROOT, text=True, capture_output=True)
(OUT / "native.log").write_text(native.stdout + native.stderr)
assert native.returncode == 0, native.stderr
assert "subscribe=" not in native.stdout and "unsubscribe=" not in native.stdout
wasm_tool = ROOT / ".tools/goose-to-wasm-v2026.6-10-linux-x64/bin/goosew"
run([str(wasm_tool), str(OUT / "client.goose"), "--stdlib", str(ROOT / ".tools/goose-to-wasm-v2026.6-10-linux-x64/stdlib-web"), "-O2", "--wasm-max-pages", "256", "-o", str(OUT / "client.wasm")])
browser = os.environ.get("B008_SKIP_BROWSER") != "1" and os.environ.get("B008_PREPARE_ONLY") != "1"
if browser:
    run(["node", str(ROOT / "tests/async_view_cleanup.mjs")], env=dict(os.environ, GANDR_ASYNC_CLEANUP_OUT=str(OUT)))
(OUT / "plan.json").write_text(json.dumps({"nativeSSRInert": True, "wasmO2": True, "browserTest": "tests/async_view_cleanup.mjs", "checks": ["resume registers once", "pending refresh retains old registration", "replacement unsubscribes before subscribes in reverse order", "failure retains old registration", "retry replaces exactly once", "dispose closes owner before cleanup and suppresses late work", "invalid image rejects before helper calls"]}, indent=2) + "\n")
print("PASS B008 scalar async cleanup native/O2Wasm preparation")

(OUT / "qualification.json").write_text(json.dumps({"status":"passed" if browser else "native-wasm-preparation-only", "nativeSSRInert":True,"nativeStateValid":True,"wasmO2":True,"browsers":["chromium","firefox"] if browser else [],"sourceHashes":{str(p.relative_to(ROOT)):hashlib.sha256(p.read_bytes()).hexdigest() for p in [SRC,FUN,SUP]},"clientWasmSha256":hashlib.sha256((OUT/"client.wasm").read_bytes()).hexdigest(),"checks":json.loads((OUT/"browser-checks.json").read_text())["checks"] if browser else {},"limits":["one private static owner", "synchronous scalar cleanup only", "no string-trigger/text cleanup, asynchronous release, dynamic/UI/server/action/stream composition"]},indent=2)+"\n")

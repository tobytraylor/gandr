#!/usr/bin/env python3
"""Focused native/Wasm proof for imported enum-bearing async-view records."""
from pathlib import Path
import hashlib, json, os, re, subprocess
from html.parser import HTMLParser

ROOT = Path(__file__).resolve().parents[1]
OUT = ROOT / "build/dec23-release/B009/foreign-enum-view"
OUT.mkdir(parents=True, exist_ok=True)
SOURCE = ROOT / "examples/async_imports/ForeignEnumView.gsx"
FUNCTIONS = ROOT / "examples/async_imports/ForeignEnumViewFunctions.gsx"
SUPPORT = ROOT / "examples/async/capabilities.goose"
TOOL = ROOT / ".tools/goose-to-wasm-v2026.6-10-linux-x64"
NS = "foreign_enum_view_model"

subprocess.run([str(ROOT/"scripts/gsxc"), str(SOURCE), "--async-view", "--functions", str(FUNCTIONS),
                "--support", str(SUPPORT), "--support-namespace", "async_support",
                "--namespace", NS, "--out", str(OUT)], cwd=ROOT, check=True)
manifest = json.loads((OUT/"manifest.json").read_text())
model = next(OUT.glob("*_model.goose")); owner = next(OUT.glob("*_owner.goose")); tasks = next(OUT.glob("*_tasks.goose"))
model_name, owner_name, tasks_name = model.stem, owner.stem, tasks.stem
# Validate the exact published result type, rather than any unrelated record payload.
result_guards = re.findall(r"tasks::valid_record_(\d+)\(m.jobs\[0\].program,result.value\)", owner.read_text())
assert len(result_guards) == 1, result_guards
record_id = result_guards[0]
source_field = next(field["field"] for field in manifest["fields"] if field["name"] == "id")
next_event = next(event["id"] for event in manifest["events"] if any(ins["field"] == source_field for ins in event["instructions"]))

probe = OUT/"native_probe.goose"
probe.write_text(f'''import std;
import os;
import async_tasks from "{ROOT / "packages/runtime/tasks"}";
import async_tasks.async_values;
import enum_record_bridge from "../../../../examples/async_imports";
import {model_name};
import {owner_name};
import {tasks_name};
namespace q=async_tasks; namespace av=async_values; namespace tasks={tasks_name};
fn start(m:{owner_name}::Owner&) -> q::Work {{ let w,ok={owner_name}::take_work(m); assert(ok && w.kind==q::START); return w; }}
fn complete_raw(m:{owner_name}::Owner&, w:q::Work, value:i64) {{ var body:u8[>..]=[]; format(body,value); assert(tasks::complete(m.jobs[0].program,w.ticket,200,body)); }}
fn complete(m:{owner_name}::Owner&, w:q::Work, value:i64) {{ complete_raw(m,w,value); {owner_name}::service(m); }}
fn main() {{
 var m={owner_name}::begin(); let w=start(m); complete(m,w,7); assert(m.status==q::SUCCEEDED && m.has_view); var html:u8[>..]=[]; {model_name}::html(html,m.published); assert(find(html,"Mode.cold")>=0 && find(html,"π 🪿")>=0 && find(html,"7")>=0); let image:{model_name}::State[1]=[m.published]; assert(write_file("{OUT}/state.bin",to_bytes(image))); assert(write_file("{OUT}/initial.html",html));
 var bad={owner_name}::begin(); let bw=start(bad); complete_raw(bad,bw,7); let top=bad.jobs[0].program.outcome.value; assert(top>0 && tasks::valid_record_{record_id}(bad.jobs[0].program,top)); bad.jobs[0].program.payloads.objects[top-1].cells[0]=99; {owner_name}::service(bad); assert(bad.status==q::FAILED && bad.error.kind==q::INVALID && !bad.has_view && bad.dirty==0);
 var nested={owner_name}::begin(); let nw=start(nested); complete_raw(nested,nw,7); let top_nested=nested.jobs[0].program.outcome.value; assert(top_nested>0 && tasks::valid_record_{record_id}(nested.jobs[0].program,top_nested)); let child=nested.jobs[0].program.payloads.objects[top_nested-1].cells[0]; assert(child>0); nested.jobs[0].program.payloads.objects[child-1].cells[0]=99; {owner_name}::service(nested); assert(nested.status==q::FAILED && nested.error.kind==q::INVALID && !nested.has_view && nested.dirty==0);
 var full={owner_name}::begin(); let fw=start(full); assert(av::put_text(full.jobs[0].program.payloads,"kept")>0); while full.jobs[0].program.payloads.count<63 {{ assert(av::object(full.jobs[0].program.payloads,99,[0])>0); }} let count=full.jobs[0].program.payloads.count; let used=full.jobs[0].program.payloads.used; let before_objects=full.jobs[0].program.payloads.objects; let before_bytes=full.jobs[0].program.payloads.bytes; complete_raw(full,fw,7); {owner_name}::service(full); assert(full.status==q::FAILED && full.error.kind==q::CAPACITY && full.jobs[0].program.payloads.count==count && full.jobs[0].program.payloads.used==used); for i in count {{ assert(full.jobs[0].program.payloads.objects[i].typ==before_objects[i].typ && full.jobs[0].program.payloads.objects[i].count==before_objects[i].count); for j in 8 {{ assert(full.jobs[0].program.payloads.objects[i].cells[j]==before_objects[i].cells[j]); }} }} for i in used {{ assert(full.jobs[0].program.payloads.bytes[i]==before_bytes[i]); }}
 print("PASS imported enum record async-view native");
}}
''')
subprocess.run([str(ROOT/"scripts/goose"),"build","--debug","-o",str(OUT/"native_probe"),str(probe)],cwd=ROOT,check=True)
native=subprocess.run([str(OUT/"native_probe")],cwd=ROOT,text=True,capture_output=True,check=True)
assert "PASS imported enum record async-view native" in native.stdout,native.stdout

portable=OUT/"portable_probe.goose"
portable.write_text(probe.read_text().replace("import os;\n","").replace(f'assert(write_file("{OUT}/state.bin",to_bytes(image))); ',"").replace(f'assert(write_file("{OUT}/initial.html",html));',"").replace("native","Wasm"))
subprocess.run([str(TOOL/"bin/goosew"),str(portable),"--stdlib",str(TOOL/"stdlib-web"),"-O2","-o",str(OUT/"portable_probe.wasm")],cwd=ROOT,check=True)
(OUT/"portable_runner.mjs").write_text(f'''import assert from "node:assert/strict"; import {{readFileSync}} from "node:fs"; import {{createGooseImports}} from "{ROOT / "packages/browser/vendor/runtime.js"}"; import {{createMemoryAccess}} from "{ROOT / "packages/browser/vendor/memory.js"}"; const s={{memory:null,memory64:false,reserve:null}};let o="";const m=createMemoryAccess(s);const i=new WebAssembly.Instance(new WebAssembly.Module(readFileSync(process.env.FOREIGN_ENUM_VIEW_WASM)),{{goose:createGooseImports(m,{{writeStdout:b=>o+=new TextDecoder().decode(b),writeStderr:b=>{{throw Error(new TextDecoder().decode(b));}}}}),env:{{}}}});s.memory=i.exports.memory;s.reserve=i.exports["goose.reserve"];i.exports._start();assert.match(o,/PASS imported enum record async-view Wasm/);console.log(o.trim());''')
subprocess.run(["node",str(OUT/"portable_runner.mjs")],cwd=ROOT,env=dict(os.environ,FOREIGN_ENUM_VIEW_WASM=str(OUT/"portable_probe.wasm")),check=True)

class Spans(HTMLParser):
 def __init__(self): super().__init__(); self.values={}; self.current=None
 def handle_starttag(self,t,a):
  a=dict(a)
  if t=="span" and "data-gs-text" in a:self.current=a["data-gs-text"]
 def handle_data(self,d):
  if self.current is not None:self.values[self.current]=self.values.get(self.current,"")+d
 def handle_endtag(self,t):
  if t=="span":self.current=None
parsed=Spans();parsed.feed((OUT/"initial.html").read_text());assert any(v=="Mode.cold" for v in parsed.values.values())
(OUT/"client.wasm").unlink(missing_ok=True)
client_build=subprocess.run([str(TOOL/"bin/goosew"),str(OUT/"client.goose"),"--stdlib",str(TOOL/"stdlib-web"),"-O2","--wasm-max-pages","256","-o",str(OUT/"client.wasm")],cwd=ROOT,text=True,capture_output=True)
assert client_build.returncode==0, client_build.stdout+client_build.stderr
binding_ids=[item["id"] for item in manifest["bindings"] if item["kind"] in ("text","scalar")]
initial_sequence=[parsed.values[str(item)] for item in binding_ids]
bridge=subprocess.run(["node",str(ROOT/"tests/async_foreign_enum_view.mjs")],cwd=ROOT,env=dict(os.environ,
    GANDR_FOREIGN_ENUM_VIEW_OUT=str(OUT),
    GANDR_FOREIGN_ENUM_VIEW_NEXT_EVENT=str(next_event),
    GANDR_FOREIGN_ENUM_VIEW_BINDINGS=json.dumps(binding_ids),
    GANDR_FOREIGN_ENUM_VIEW_INITIAL=json.dumps(parsed.values),
    GANDR_FOREIGN_ENUM_VIEW_INITIAL_SEQUENCE=json.dumps(initial_sequence)),text=True,capture_output=True)
assert bridge.returncode==0, bridge.stdout+bridge.stderr
print(bridge.stdout, end="")
(OUT/"qualification.json").write_text(json.dumps({
    "native": True,
    "wasmExecuted": True,
    "clientBridge": True,
    "invalid": ["wrapper child handle", "nested enum ordinal"],
    "capacityRollback": "object cells and used-byte prefix",
    "sourceSha256": {str(path): hashlib.sha256(path.read_bytes()).hexdigest()
                     for path in (SOURCE, FUNCTIONS, Path(__file__), ROOT / "tests/async_foreign_enum_view.mjs")},
    "fullSuiteRun": False,
}, indent=2) + "\n")
print("PASS imported enum record async-view native and Wasm")

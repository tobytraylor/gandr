#!/usr/bin/env python3
"""Focused native/Wasm preparation for two independent server Errored scopes."""
from pathlib import Path
import json, os, subprocess

ROOT = Path(__file__).resolve().parents[1]
OUT = Path(os.environ.get("GANDR_SERVER_TWO_ERRORED_OUT", ROOT / "build/server-two-errored")).resolve()
GEN = OUT / "generated"
MODEL = "two_errored_model"
SRC = ROOT / "examples/server_boundaries"
TOOL = ROOT / ".tools/goose-to-wasm-v2026.6-10-linux-x64"

def run(cmd, **kw):
    kw.setdefault("check", True)
    return subprocess.run([str(x) for x in cmd], cwd=ROOT, **kw)

OUT.mkdir(parents=True, exist_ok=True)
run([ROOT / "scripts/gsxc", SRC / "TwoErroredServer.gsx", "--async-view",
     "--functions", SRC / "TwoErroredFunctions.gsx",
     "--server-functions", SRC / "TwoErroredFunctionsServer.gsx",
     "--support", SRC / "two_errored_capabilities.goose",
     "--support-namespace", "two_errored_model_support",
     "--namespace", MODEL, "--out", GEN])

manifest = json.loads((GEN / "manifest.json").read_text())
registry = json.loads((GEN / "server-functions.json").read_text())
endpoint = next(item for item in registry["functions"] if item["name"] == "backendNumber")
assert len(manifest["errored"]) == 2, manifest.get("errored")
assert len(manifest["loading"]) == 2, manifest.get("loading")
error_boundary_ids = [item["id"] for item in manifest["errored"]]
fields = {f["name"]: f for f in manifest["fields"] if f["name"] in {"left", "right"}}
instances = {item["id"]: item["component"] for item in manifest["instances"]}
left_instance = next(i for i, name in instances.items() if name == "LeftPanel")
right_instance = next(i for i, name in instances.items() if name == "RightPanel")
result_fields = {item["instance"]: item for item in manifest["fields"] if item["name"] == "result"}
left_result = result_fields[left_instance]["field"]
right_result = result_fields[right_instance]["field"]
assert fields["left"]["field"] == "v0" and fields["right"]["field"] == "v1"
reset_events = [e["id"] for e in manifest["events"] if any(i.get("kind") == "reset-error" for i in e["instructions"])]
assert len(reset_events) == len(error_boundary_ids) == 2, (error_boundary_ids, reset_events)
fail_left = next(e["id"] for e in manifest["events"] if e["instructions"] and e["instructions"][0].get("field") == fields["left"]["field"] and e["instructions"][0].get("code") == "(-(1))")
retry_left = next(e["id"] for e in manifest["events"] if e["instructions"] and e["instructions"][0].get("field") == fields["left"]["field"] and e["instructions"][0].get("code") == "3")
fail_right = next(e["id"] for e in manifest["events"] if e["instructions"] and e["instructions"][0].get("field") == fields["right"]["field"] and e["instructions"][0].get("code") == "(-(1))")
retry_right = next(e["id"] for e in manifest["events"] if e["instructions"] and e["instructions"][0].get("field") == fields["right"]["field"] and e["instructions"][0].get("code") == "13")

probe = GEN / "native_probe.goose"
probe.write_text(f'''import std;
import os;
import {MODEL};
import {MODEL}_owner;
import async_tasks from "{ROOT / 'packages/runtime/tasks'}";
namespace q=async_tasks; namespace model={MODEL}; namespace owner={MODEL}_owner;
fn gather(m:owner::Owner&,out:q::Work[>..]&) {{ out.clear(); loop {{ let w,ok=owner::take_work(m); if !ok {{break;}} out.push(w); }} }}
fn reply(m:owner::Owner&,w:q::Work&,status:i32=200) {{ var body:u8[>..]=[]; format(body,w.request.key+17); owner::complete(m,w.ticket,status,body); }}
fn snapshot(m:owner::Owner&,tag:const u8[:],state_path:const u8[:],html_path:const u8[:]) {{ var html:u8[>..]=[]; model::html(html,m.published); assert(model::valid(m.published)); assert(write_file(state_path,to_bytes([m.published]))); assert(write_file(html_path,html)); print(tag); print(m.published.{left_result}); print(m.published.{right_result}); print(m.published.error_visible); print(m.status); }}
fn main() {{
    let a=args(); var m=owner::begin(); var work:q::Work[>..]=[]; gather(m,work); assert(work.len==2); reply(m,work[0]); reply(m,work[1]); assert(m.status==q::SUCCEEDED && m.published.error_visible==0 && m.published.{left_result}==20 && m.published.{right_result}==30); snapshot(m,"initial",a[1],a[2]);
    owner::stage(m,{fail_left}); owner::flush(m); gather(m,work); var starts:i32=0; var left_starts:i32=0; for w in work {{ if w.kind==q::START {{ starts++; if w.request.key<0 {{ left_starts++; assert(owner::complete(m,w.ticket,503,"")); }} else {{ reply(m,w); }} }} }} assert(starts==1 && left_starts==1); assert(m.status==q::FAILED && m.published.error_visible==1 && m.published.{right_result}==30); var failed_html:u8[>..]=[]; model::html(failed_html,m.published); assert(find(failed_html,"role=\\\"alert\\\"")>=0 && find(failed_html,"30")>=0); snapshot(m,"left-failed",a[3],a[4]);
    owner::stage(m,{retry_left}); owner::flush(m); gather(m,work); starts=0; for w in work {{ if w.kind==q::START {{ starts++; reply(m,w); }} }} assert(starts==1); assert(m.status==q::SUCCEEDED && m.published.error_visible==0 && m.published.{left_result}==20 && m.published.{right_result}==30); snapshot(m,"left-recovered",a[5],a[6]);
    owner::stage(m,{fail_right}); owner::flush(m); gather(m,work); starts=0; for w in work {{ if w.kind==q::START {{ starts++; if w.request.key<0 {{ assert(owner::complete(m,w.ticket,503,"")); }} else {{ reply(m,w); }} }} }} assert(starts==1 && m.status==q::FAILED && m.published.error_visible==2 && m.published.{left_result}==20); snapshot(m,"right-failed",a[7],a[8]);
    owner::stage(m,{fail_left}); owner::flush(m); gather(m,work); starts=0; for w in work {{ if w.kind==q::START {{ starts++; if w.request.key<0 {{ assert(owner::complete(m,w.ticket,503,"")); }} else {{ reply(m,w); }} }} }} assert(starts==1 && m.published.error_visible==3); snapshot(m,"both-failed",a[9],a[10]);
    owner::stage(m,{retry_left}); owner::flush(m); gather(m,work); starts=0; for w in work {{ if w.kind==q::START {{ starts++; reply(m,w); }} }} assert(starts==1 && m.published.error_visible==2 && m.published.{left_result}==20); snapshot(m,"left-recovered-right-failed",a[11],a[12]);
    owner::stage(m,{retry_right}); owner::flush(m); gather(m,work); starts=0; for w in work {{ if w.kind==q::START {{ starts++; reply(m,w); }} }} assert(starts==1 && m.status==q::SUCCEEDED && m.published.error_visible==0 && m.published.{right_result}==30); snapshot(m,"recovered",a[13],a[14]);
    print("PASS two independent Errored scopes");
}}
''')
native = GEN / "native_probe"
run([ROOT / "scripts/goose", "build", "--debug", "-o", native, probe])
result = subprocess.run([str(native), str(OUT / "initial.state.bin"), str(OUT / "initial.html"),
                        str(OUT / "left-failed.state.bin"), str(OUT / "left-failed.html"),
                        str(OUT / "left-recovered.state.bin"), str(OUT / "left-recovered.html"),
                        str(OUT / "right-failed.state.bin"), str(OUT / "right-failed.html"),
                        str(OUT / "both-failed.state.bin"), str(OUT / "both-failed.html"),
                        str(OUT / "left-recovered-right-failed.state.bin"), str(OUT / "left-recovered-right-failed.html"),
                        str(OUT / "recovered.state.bin"), str(OUT / "recovered.html")],
                       cwd=ROOT, text=True, capture_output=True)
(OUT / "native-output.log").write_text(result.stdout + result.stderr)
assert result.returncode == 0, result.stdout + result.stderr
run([TOOL / "bin/goosew", GEN / "client.goose", "--stdlib", TOOL / "stdlib-web", "-O2", "--wasm-max-pages", "256", "-o", GEN / "client.wasm"])
(OUT / "plan.json").write_text(json.dumps({
    "profile": "bounded-two-server-errored-scopes", "manifest": str(GEN / "manifest.json"),
    "serverFunctions": str(GEN / "server-functions.json"), "endpoint": endpoint["url"],
    "errorBoundaryIds": error_boundary_ids, "resetEvents": reset_events,
    "failLeftEvent": fail_left, "retryLeftEvent": retry_left,
    "failRightEvent": fail_right, "retryRightEvent": retry_right,
    "sourceFields": {"left": fields["left"]["field"], "right": fields["right"]["field"]},
    "resultFields": {"left": left_result, "right": right_result},
    "checkpointFiles": ["initial.state.bin", "initial.html", "left-failed.state.bin", "left-failed.html", "left-recovered.state.bin", "left-recovered.html", "right-failed.state.bin", "right-failed.html", "both-failed.state.bin", "both-failed.html", "left-recovered-right-failed.state.bin", "left-recovered-right-failed.html", "recovered.state.bin", "recovered.html"],
    "nativeChecks": ["initial sibling completion", "left failure retains right", "left retry recovery", "right failure", "both failures", "left recovery while right remains failed", "right recovery"],
    "nativeResponseLabels": {"success20": "20", "success30": "30", "failureStatus": 503, "failureBody": ""},
    "browserProofPending": True, "fullSuiteRun": False,
}, indent=2) + "\n")
if os.environ.get("B016_PREPARE_ONLY") != "1":
    run(["node", ROOT / "tests/server_two_errored.mjs"], env={**os.environ, "GANDR_SERVER_TWO_ERRORED_OUT": str(OUT)}, check=True)
    plan=json.loads((OUT / "plan.json").read_text()); plan["browserProofPending"]=False
    plan["browserChecks"]=json.loads((OUT / "browser-checks.json").read_text())
    (OUT / "plan.json").write_text(json.dumps(plan,indent=2)+"\n")
print("PASS native two-scope Errored prep; O2 client built")

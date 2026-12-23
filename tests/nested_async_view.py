"""Focused native/Wasm async-view bridge proof for nested record results."""
from pathlib import Path
import subprocess
root = Path(__file__).resolve().parents[1]
out = root / "build" / "nested-async-view"
out.mkdir(parents=True, exist_ok=True)
subprocess.run([str(root/"scripts/gsxc"), "examples/async_records/NestedViewComponent.gsx",
                "--async-view", "--functions", "examples/async_records/NestedViewFunctions.gsx",
                "--support", "examples/async_records/NestedViewSupport.goose",
                "--support-namespace", "nested_view_support", "--namespace", "nested_view_model",
                "--out", str(out)], cwd=root, check=True)
body = "7"
(out/"conformance.goose").write_text(f"""import std;
import os;
import async_tasks from "../../packages/runtime/tasks";
import async_tasks.async_values;
import nested_view_model;
import nested_view_model_owner;
namespace q=async_tasks;
namespace av=async_values;
fn main() {{
    var m=nested_view_model_owner::begin(); let work,ok=nested_view_model_owner::take_work(m); assert(ok && work.kind==q::START);
    assert(nested_view_model_owner::complete(m,work.ticket,200,"{body}"));
    assert(m.status==q::SUCCEEDED && m.published.v1.inner.count==7 && av::view(m.published.v1.inner.label)=="view 🪿" && m.published.v1.active==1);
    let image:nested_view_model::State[1]=[m.published]; assert(write_file("build/nested-async-view/state.bin",to_bytes(image)));
    print("PASS native async-view nested record result converts owned child payload to State");
}}
""")
subprocess.run([str(root/"scripts/goose"),"build","--debug","-o",str(out/"conformance"),str(out/"conformance.goose")],cwd=root,check=True)
subprocess.run([str(out/"conformance")],cwd=root,check=True)
tool=root/".tools/goose-to-wasm-v2026.6-10-linux-x64"
(out/"wasm_conformance.goose").write_text(f"""import std;
import async_tasks from "../../packages/runtime/tasks";
import async_tasks.async_values;
import nested_view_model;
import nested_view_model_owner;
namespace q=async_tasks;
namespace av=async_values;
fn main() {{
    var m=nested_view_model_owner::begin(); let work,ok=nested_view_model_owner::take_work(m); assert(ok && work.kind==q::START);
    assert(nested_view_model_owner::complete(m,work.ticket,200,"{body}"));
    assert(m.status==q::SUCCEEDED && m.published.v1.inner.count==7 && av::view(m.published.v1.inner.label)=="view 🪿" && m.published.v1.active==1);
    print("PASS Wasm async-view nested record result converts owned child payload to State");
}}
""")
subprocess.run([str(tool/"bin/goosew"),str(out/"wasm_conformance.goose"),"--stdlib",str(tool/"stdlib-web"),"-O2","--wasm-max-pages","256","-o",str(out/"conformance.wasm")],cwd=root,check=True)
subprocess.run(["node",str(root/"tests/nested_async_view.mjs")],cwd=root,check=True)
subprocess.run([str(tool/"bin/goosew"),str(out/"client.goose"),"--stdlib",str(tool/"stdlib-web"),"-O2","--wasm-max-pages","256","-o",str(out/"client.wasm")],cwd=root,check=True)
subprocess.run(["node",str(root/"tests/nested_async_view_resume.mjs")],cwd=root,check=True)
report=root/"build"/"nested-async-view-checks.json"
report.parent.mkdir(parents=True,exist_ok=True);report.write_text('{"checks":["native conversion","Wasm conversion","Wasm resume and refresh"],"scope":"async-view nested depth2 records"}\n')

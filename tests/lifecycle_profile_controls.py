#!/usr/bin/env python3
"""Small default/actions lifecycle profile smoke using the frozen compiler."""
from pathlib import Path
import json, os, subprocess

ROOT = Path(__file__).resolve().parents[1]
OUT = Path(os.environ.get("GANDR_LIFECYCLE_PROFILES_OUT", ROOT / "build/lifecycle-profile-controls"))
GSXC = Path(os.environ.get("GANDR_GSXC", ROOT / "scripts/gsxc"))
ENV = {**os.environ, "GANDR_PROJECT_ROOT": str(ROOT), "GANDR_REPO_ROOT": str(ROOT)}
OUT.mkdir(parents=True, exist_ok=True)

DEFAULT_SOURCE = '''fn App() {
    signal local = 0;
    signal setup = 0;
    signal settled = 0;
    signal label = "before";
    onSettled() { setup += 1; }
    return <button onClick={() => { local = 1; onFlush() { local = 2; label = "after"; } onSettled() { settled += 1; } }}>Run {label}</button>;
}
'''
ACTION_SOURCE = '''fn App() {
    signal local = 0;
    signal setup = 0;
    signal settled = 0;
    signal confirmed = 0;
    onSettled() { setup += 1; }
    return <button onClick={() => { local = 1; onFlush() { local = 2; } onSettled() { settled += 1; } confirmed = saveCount(local); }}>Run</button>;
}
'''

def compile_profile(name, extra, source=DEFAULT_SOURCE):
    src = OUT / (name + ".gsx"); src.write_text(source)
    gen = OUT / name / "generated"; gen.mkdir(parents=True, exist_ok=True)
    cmd = [str(GSXC), str(src), "--root", "App", "--namespace", name + "_model", "--out", str(gen)] + extra
    subprocess.run(cmd, cwd=ROOT, env=ENV, check=True)
    manifest = json.loads((gen / "manifest.json").read_text())
    assert manifest.get("profile") == "owned-text-v1"
    fields = {f["name"]: str(f["field"]) for f in manifest["fields"]}
    assert {"local", "setup", "settled"} <= fields.keys()
    return src, gen, manifest

default_src, default_gen, default_manifest = compile_profile("default", [])
action_src = OUT / "actions.gsx"; action_src.write_text(ACTION_SOURCE)
action_gen = OUT / "actions" / "generated"; action_gen.mkdir(parents=True, exist_ok=True)
action_cmd = [str(GSXC), str(action_src), "--root", "App", "--actions",
              "--functions", str(ROOT / "examples/actions/OptimisticFunctions.gsx"),
              "--server-functions", str(ROOT / "examples/actions/OptimisticServer.gsx"),
              "--support", str(ROOT / "examples/actions/OptimisticBackend.goose"),
              "--support-namespace", "optimistic_action_model_support",
              "--namespace", "actions_model", "--out", str(action_gen)]
subprocess.run(action_cmd, cwd=ROOT, env=ENV, check=True)
action_manifest = json.loads((action_gen / "manifest.json").read_text())
assert action_manifest.get("profile") == "actions-v1"
assert {"local", "setup", "settled", "confirmed"} <= {f["name"] for f in action_manifest["fields"]}
(OUT / "profile-manifests.json").write_text(json.dumps({"default": default_manifest, "actions": action_manifest}, indent=2) + "\n")

def build_and_run(gen, fixture, name):
    native = OUT / (name + "-native")
    subprocess.run([str(ROOT / "scripts/goose"), "build", "--debug", "-o", str(native), str(fixture)], cwd=ROOT, env=ENV, check=True)
    run = subprocess.run([str(native), str(OUT / (name + "-initial.bin"))], cwd=ROOT, env=ENV, capture_output=True, text=True, check=True)
    (OUT / (name + "-native.log")).write_text(run.stdout + run.stderr)
    assert "PASS lifecycle profile" in run.stdout
    tool = ROOT / ".tools/goose-to-wasm-v2026.6-10-linux-x64"
    subprocess.run([str(tool / "bin/goosew"), str(gen / "client.goose"), "--stdlib", str(tool / "stdlib-web"),
                    "-O2", "--wasm-max-pages", "256", "-o", str(OUT / (name + ".wasm"))], cwd=ROOT, env=ENV, check=True)

default_fields = {f["name"]: int(str(f["field"]).removeprefix("v")) for f in default_manifest["fields"]}
default_event = next(e["id"] for e in default_manifest["events"] if any("register_lifecycle" in i.get("code", "") for i in e.get("instructions", [])))
default_fixture = default_gen / "profile-native.goose"
default_fixture.write_text(f'''import std;
import os;
import default_model;
namespace model=default_model;
fn main() {{
    var s=model::initial(); var q=model::Writes{{}}; var l=model::Lifecycle{{}};
    let argv=args(); if argv.len>1 {{ assert(write_file(argv[1],to_bytes([s]))); }}
    var html:u8[>..]=[]; model::html(html,s); assert(write_file("{OUT / 'default-initial.html'}",html));
    assert(model::lifecycle_activate(l,q));
    let setup=model::drain_lifecycle_default(s,q,l) {{ changed => assert(changed!=0) }};
    assert(setup!=0 && s.v{default_fields['setup']}==1);
    assert(model::stage(s,q,{default_event},0,-1,[],false,model::commit)!=0);
    let event=model::drain_lifecycle_default(s,q,l) {{ changed => assert(changed!=0) }};
    assert(event!=0 && s.v{default_fields['local']}==2 && s.v{default_fields['settled']}==1);
    assert(model::view(s.v{default_fields['label']})=="after");
    var cap=model::Writes{{}}; for i in 15 {{ assert(model::register_lifecycle(cap,1,1,0)); }}
    let before=to_bytes([cap]); let prior=s.v{default_fields['local']}; assert(model::stage(s,cap,{default_event},0,-1,[],false,model::commit)==0);
    assert(to_bytes([cap])==before && cap.lifecycle_count==15 && s.v{default_fields['local']}==prior);
    print("PASS lifecycle profile default");
}}
''')
build_and_run(default_gen, default_fixture, "default")

action_fields = {f["name"]: int(str(f["field"]).removeprefix("v")) for f in action_manifest["fields"]}
action_event = action_manifest["actions"][0]["event"]
action_target = action_manifest["actions"][0]["target"]
action_function = action_manifest["actions"][0]["function"]
action_fixture = action_gen / "profile-native.goose"
action_fixture.write_text(f'''import std;
import os;
import actions_model;
import actions_model_owner;
import actions_model_tasks;
import async_tasks from "{ROOT / 'packages/runtime/tasks'}";
namespace model=actions_model; namespace owner=actions_model_owner; namespace q=async_tasks;
fn start(m:owner::Owner&) -> q::Work {{ let w,ok=owner::take_work(m); assert(ok && w.kind==q::START); return w; }}
fn main() {{
    var m=owner::begin(); assert(owner::activate_lifecycle(m));
    let argv=args(); if argv.len>1 {{ assert(write_file(argv[1],to_bytes([m.published]))); }}
    var html:u8[>..]=[]; model::html(html,m.published); assert(write_file("{OUT / 'actions-initial.html'}",html));
    let setup=owner::drain_lifecycle(m) {{ ignored => assert(ignored==0) }};
    assert(setup!=0 && m.published.v{action_fields['setup']}==1);
    assert(owner::stage_with_publish(m,{action_event},[],false,-1) {{ ignored => assert(ignored==0) }} != 0);
    owner::flush(m); let pending=start(m);
    let busy=to_bytes([m]); assert(owner::stage_with_publish(m,{action_event},[],false,-1) {{ ignored => 0 }}==0); assert(to_bytes([m])==busy);
    let inline=owner::drain_lifecycle(m) {{ ignored => assert(ignored==0) }};
    assert(inline!=0 && m.published.v{action_fields['local']}==2 && m.published.v{action_fields['settled']}==0);
    assert(owner::complete(m,pending.ticket,200,"1")); var wire:u8[>..]=[]; assert(actions_model_tasks::encode_result(wire,m.jobs[{action_target}].program,{action_function})); assert(write_file("{OUT / 'actions-rpc-success.txt'}",wire)); owner::flush(m);
    let settled=owner::drain_lifecycle(m) {{ ignored => assert(ignored==0) }};
    assert(settled!=0 && m.published.v{action_fields['settled']}==1);
    owner::dispose(m); print("PASS lifecycle profile actions");
}}
''')
build_and_run(action_gen, action_fixture, "actions")
subprocess.run(["node", str(ROOT / "tests/lifecycle_profile_controls.mjs")], cwd=ROOT, env={**ENV, "GANDR_LIFECYCLE_PROFILES_OUT": str(OUT)}, check=True)
print("PASS default/actions lifecycle profile admission")

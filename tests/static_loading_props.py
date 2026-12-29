#!/usr/bin/env python3
"""Native, generated-Wasm/browser and rejection proof for literal Loading props."""
from pathlib import Path
import argparse
import hashlib
import json
import os
import subprocess

ROOT = Path(__file__).resolve().parents[1]
OUT = Path(os.environ.get("GANDR_STATIC_PROPS_OUT", ROOT / "build/static-loading-props"))
SOURCE = ROOT / "examples/async/StaticLoadingProps.gsx"
FUNCTIONS = ROOT / "examples/async/Parallel.gsx"
WASM = ROOT / ".tools/goose-to-wasm-v2026.6-10-linux-x64"


def run(cmd, **kwargs):
    return subprocess.run([str(x) for x in cmd], cwd=ROOT, check=True, text=True, **kwargs)


def compile_variant(name, source_text):
    folder = OUT / name
    folder.mkdir(parents=True, exist_ok=True)
    (folder / "App.gsx").write_text(source_text)
    support = folder / "capabilities.goose"
    support.write_text((ROOT / "examples/async/signal-capabilities.goose").read_text().replace(
        "namespace async_signal_model_support;", f"namespace {name}_support;", 1))
    run([ROOT / "scripts/gsxc", folder / "App.gsx", "--async-view", "--functions", FUNCTIONS,
         "--support", support, "--support-namespace", f"{name}_support",
         "--namespace", f"{name}_model", "--out", folder])
    run([WASM / "bin/goosew", folder / "client.goose", "--stdlib", WASM / "stdlib-web",
         "-O2", "--wasm-max-pages", "256", "-o", folder / "client.wasm"])
    return folder


def native_probe(folder, name, event_id):
    probe = folder / "probe.goose"
    probe.write_text(f'''import std;
import os;
import {name}_model;
import {name}_model_owner;
import async_tasks from "{ROOT / 'packages/runtime/tasks'}";
namespace model={name}_model; namespace owner={name}_model_owner; namespace q=async_tasks;
fn drain(m:owner::Owner&, out:q::Work[>..]&) {{ out.clear(); loop {{ let w,ok=owner::take_work(m); if !ok {{ break; }} out.push(w); }} }}
fn main() {{
  var m=owner::begin(); var work:q::Work[>..]=[]; drain(m,work);
  assert(model::valid(m.published));
  var html:u8[>..]=[]; model::html(html,m.published); assert(find(html,"Please")<0); assert(work.len==0);
  var hidden:model::State[1]=[m.published]; assert(write_file("{folder}/hidden.bin",hidden.to_bytes())); assert(write_file("{folder}/hidden.html",html));
  assert(owner::stage(m,{event_id})!=0); owner::flush(m); drain(m,work); html.clear(); model::html(html,m.published);
  assert(find(html,"Please &amp; hold")>=0); assert(find(html,"-3")>=0); assert(find(html,"true")>=0); assert(find(html,"class=\\\"badge\\\"")>=0); assert(find(html,"static badge")>=0); assert(find(html,"&amp;amp;")<0); assert(work.len==2); assert(write_file("{folder}/pending.html",html));
  for w in work {{ var body:u8[>..]=[]; format(body,w.request.key); assert(owner::complete(m,w.ticket,200,body)); }} html.clear(); model::html(html,m.published);
  assert(model::valid(m.published));
  assert(write_file("{folder}/debug-ready.html",html)); assert(find(html,"Please")<0); assert(find(html,"Ready result: ")>=0); assert(find(html,">14<")>=0); var ready:model::State[1]=[m.published]; assert(write_file("{folder}/ready.bin",ready.to_bytes())); assert(write_file("{folder}/ready.html",html)); print("PASS literal Loading props native lifecycle");
}}
''')
    run([ROOT / "scripts/goose", "build", "--debug", "-o", folder / "probe", probe])
    result = subprocess.run([str(folder / "probe")], cwd=ROOT, text=True, capture_output=True)
    (folder / "native-output.log").write_text(result.stdout + result.stderr)
    if result.returncode != 0:
        raise RuntimeError(f"native probe failed; see {folder / 'native-output.log'}")
    assert "PASS literal Loading props native lifecycle" in result.stdout


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--prepare-only", action="store_true", help="Run native/codegen checks; leave browser execution explicitly pending")
    options = parser.parse_args()
    OUT.mkdir(parents=True, exist_ok=True)
    source = SOURCE.read_text()
    inline = source.replace('<Pending text="Please & hold…" count={-3} active={true} />',
        '<div role="status" class="pending-card"><span class="pending-mark">Please & hold…:-3:true</span><span class="badge">static badge</span><p>Loading safely.</p></div>')
    component = compile_variant("component", source)
    control = compile_variant("inline", inline)
    cm = json.loads((component / "manifest.json").read_text())
    im = json.loads((control / "manifest.json").read_text())
    required = ("format", "profile", "root", "schema", "sourceSha256", "dependencies", "goosePackages", "ownedFailures", "instances", "branches", "fields", "events", "bindings", "effects", "loading", "head", "componentOwnership")
    assert all(key in cm and key in im for key in required), required
    for key in ("format", "profile", "root", "dependencies", "goosePackages", "ownedFailures", "instances", "branches", "fields", "events", "bindings", "effects", "loading", "head", "componentOwnership"):
        assert cm[key] == im[key], key
    assert cm.get("sourceSha256") != im.get("sourceSha256")
    event = next(e["id"] for e in cm["events"] if "true" in " ".join(i.get("code", "") for i in e.get("instructions", [])))
    native_probe(component, "component", event)
    inline_event = next(e["id"] for e in im["events"] if "true" in " ".join(i.get("code", "") for i in e.get("instructions", [])))
    native_probe(control, "inline", inline_event)
    def normalized_state(path, expected_schema):
        data = bytearray(path.read_bytes()); assert len(data) >= 17
        assert bytes(data[:9]) == b"h1XSG\x01\0\0\0"
        assert bytes(data[9:17]) == int(expected_schema, 16).to_bytes(8, "little")
        schema = bytes(data[9:17]); data[9:17] = b"\0" * 8
        return bytes(data), schema
    component_state, component_schema = normalized_state(component / "ready.bin", cm["schema"])
    inline_state, inline_schema = normalized_state(control / "ready.bin", im["schema"])
    assert component_schema != inline_schema and component_state == inline_state
    component_hidden, component_hidden_schema = normalized_state(component / "hidden.bin", cm["schema"])
    inline_hidden, inline_hidden_schema = normalized_state(control / "hidden.bin", im["schema"])
    assert component_hidden_schema != inline_hidden_schema and component_hidden == inline_hidden
    # A state frame starts with the fixed h1XSG/version prefix; the following
    # eight bytes are the profile schema identity.  Only that identity may
    # differ between the component-expanded and inline controls.
    for name in ("hidden.html", "pending.html", "ready.html"):
        assert (component / name).read_bytes() == (control / name).read_bytes(), name
    def tree_snapshot(folder):
        return {str(p.relative_to(folder)): p.read_bytes() for p in folder.rglob("*") if p.is_file()}
    snapshot = tree_snapshot(component)
    source_snapshot = {str(p): p.read_bytes() for p in (SOURCE, FUNCTIONS)}
    generated_source_snapshot = {
        str(p.relative_to(component)): p.read_bytes()
        for p in component.rglob("*") if p.is_file() and p.suffix in (".gsx", ".goose")
    }
    boundary_text = "🪿" * 64  # exactly 256 UTF-8 bytes
    overflow_text = boundary_text + "x"
    fallback_call = '<Pending text="Please & hold…" count={-3} active={true} />'
    negatives = {
        "integer-overflow": source.replace("count={-3}", "count={9223372036854775808}", 1),
        "integer-overflow-unused": source.replace(fallback_call, "<UnusedRange value={9223372036854775808} />") + "\nfn UnusedRange(value: i64) { return <p>unused</p>; }\n",
        "dynamic": source.replace('text="Please & hold…"', 'text={input}'),
        "helper": source.replace('count={-3}', 'count={twice(2)}'),
        "composite": source.replace('count={-3}', 'count={input + 1}'),
        "wrong-type": source.replace('count={-3}', 'count={"bad"}'),
        "missing": source.replace(' active={true}', ''),
        "unknown": source.replace(' active={true}', ' active={true} extra={1}'),
        "duplicate": source.replace(' active={true}', ' active={true} text="again"'),
        "string-257": source.replace('text="Please & hold…"', 'text="' + overflow_text + '"'),
        "string-257-unused": source.replace(
            'fn Pending(text: string, count: i64, active: bool)',
            'fn Pending(text: string, count: i64, active: bool, unused: string)'
        ).replace(
            'active={true} />', 'active={true} unused="' + overflow_text + '" />', 1
        ),
        "children": source.replace('<Pending text="Please & hold…" count={-3} active={true} />', '<Pending text="Please & hold…" count={-3} active={true}>child</Pending>'),
        "record": source.replace(
            'count={-3}', 'count={Profile { count: -3 }}'
        ).replace(
            '<Pending text="Please & hold…" count={Profile { count: -3 }} active={true} />',
            '<RecordPending profile={Profile { count: -3 }} />'
        ) + '\nfn RecordPending(profile: Profile) { return <div role="status"><p>{profile.count}</p></div>; }\n',
        "enum": source.replace(
            'active={true}', 'active={enum_modes::Mode.cold}'
        ).replace(
            '<Pending text="Please & hold…" count={-3} active={enum_modes::Mode.cold} />',
            '<EnumPending mode={enum_modes::Mode.cold} />'
        ) + '\nfn EnumPending(mode: enum_modes::Mode) { return <div role="status"><p>{mode}</p></div>; }\n',
    }
    # 256 UTF-8 bytes is the inclusive boundary and should still compile;
    # retain this as a separate positive guard rather than treating it as a
    # rejection case.
    boundary = OUT / "boundary-256"
    boundary.mkdir(parents=True, exist_ok=True)
    boundary_source = source.replace('text="Please & hold…"', 'text="' + boundary_text + '"')
    (boundary / "App.gsx").write_text(boundary_source)
    boundary_result = subprocess.run([str(ROOT / "scripts/gsxc"), boundary / "App.gsx", "--async-view",
                                      "--functions", FUNCTIONS, "--support", component / "capabilities.goose",
                                      "--support-namespace", "component_support", "--namespace", "boundary_model",
                                      "--out", boundary], cwd=ROOT, text=True, capture_output=True)
    (boundary / "diagnostic.log").write_text(boundary_result.stdout + boundary_result.stderr)
    assert boundary_result.returncode == 0, boundary_result.stdout + boundary_result.stderr
    # Empty Children defaults are supported by static fallback projection.
    # Keep the former rejection as a positive control in its own output tree.
    default_source = source.replace('<Pending text="Please & hold…" count={-3} active={true} />', '<DefaultPending text="Please & hold…" children={<></>} />') + '\nfn DefaultPending(text: string, children: Children = <></>) { return <p>{text}{children}</p>; }\n'
    default_control = OUT / "default-children-control"; default_control.mkdir(exist_ok=True)
    (default_control / "App.gsx").write_text(default_source)
    run([ROOT / "scripts/gsxc", default_control / "App.gsx", "--async-view", "--functions", FUNCTIONS,
         "--support", component / "capabilities.goose", "--support-namespace", "component_support",
         "--namespace", "default_children_model", "--out", default_control])
    for label, bad in negatives.items():
        folder = OUT / "negative" / label; folder.mkdir(parents=True, exist_ok=True); path = folder / "App.gsx"; path.write_text(bad)
        functions_path = FUNCTIONS
        if label == "record":
            functions_path = folder / "record-functions.gsx"
            functions_path.write_text("struct Profile { count: i64 }\n" + FUNCTIONS.read_text())
        if label == "enum":
            (folder / "enum_modes.goose").write_text("namespace enum_modes;\nenum Mode { cold, warm }\n")
            path.write_text('import enum_modes from "./enum_modes";\n' + path.read_text())
        authored = {p: p.read_bytes() for p in folder.rglob("*") if p.is_file() and p.suffix in (".gsx", ".goose")}
        result = subprocess.run([str(ROOT / "scripts/gsxc"), path, "--async-view", "--functions", functions_path,
                                 "--support", component / "capabilities.goose", "--support-namespace", "component_support",
                                 "--namespace", "component_model", "--diagnostics", "json", "--out", component], cwd=ROOT, text=True, capture_output=True)
        (folder / "diagnostic.log").write_text(result.stdout + result.stderr)
        diagnostic = result.stdout + result.stderr
        assert result.returncode != 0
        payload = json.loads(result.stdout)
        assert payload.get("location", {}).get("file", "").endswith("App.gsx")
        assert payload.get("location", {}).get("line", 0) > 0 and payload.get("message")
        expected_messages = {
            "integer-overflow": "Loading fallback integer prop exceeds the i64 range",
            "integer-overflow-unused": "Loading fallback integer prop exceeds the i64 range",
            "duplicate": "duplicate attribute text",
            "dynamic": "Loading fallback props may only use literal values or declared parent props",
            "helper": "Loading fallback props require literal i64, bool or string values",
            "composite": "Loading fallback props require literal i64, bool or string values",
            "wrong-type": "Loading fallback prop type does not match count",
            "missing": "Loading fallback component is missing literal prop active",
            "unknown": "unknown Loading fallback prop extra",
            "children": "Loading fallback nested markup requires a Children parameter named children",
            "record": "Loading fallback props support only i64, bool, string or Children declarations",
            "enum": "component parameters require i64, bool, string, HTMLElement, Children, FailureInfo or a declared scalar record",
            "string-257": "Loading fallback string props are limited to 256 UTF-8 bytes",
            "string-257-unused": "Loading fallback string props are limited to 256 UTF-8 bytes",
        }
        expected = expected_messages[label]
        assert expected == payload["message"], (label, payload)
        assert {p: p.read_bytes() for p in authored} == authored
        assert tree_snapshot(component) == snapshot
        assert {str(p.relative_to(component)): p.read_bytes() for p in component.rglob("*") if p.is_file() and p.suffix in (".gsx", ".goose")} == generated_source_snapshot
        assert {str(p): p.read_bytes() for p in (SOURCE, FUNCTIONS)} == source_snapshot
    if not options.prepare_only:
        environment = os.environ.copy()
        environment["GANDR_STATIC_PROPS_OUT"] = str(OUT.resolve())
        run(["node", ROOT / "tests/static_loading_props.mjs"], env=environment)
    (OUT / "qualification.json").write_text(json.dumps({
        "status": "prepared-browser-pending" if options.prepare_only else "passed",
        "sourceSha256": hashlib.sha256(SOURCE.read_bytes()).hexdigest(),
        "nativeLifecycle": True, "inlineMetadataAndStateParity": True,
        "rejectionCases": len(negatives), "utf8BoundaryBytes": 256,
        "generatedWasmBrowser": not options.prepare_only,
        "browserCompanion": "tests/static_loading_props.mjs",
        "limits": ["bounded pure Loading fallback expansion", "no general dynamic membership or escalation", "no full-site or full-suite claim"]
    }, indent=2) + "\n")
    print("PASS literal Loading props native/codegen/rejections" + ("; browser pending" if options.prepare_only else " and Chromium/Firefox"))


if __name__ == "__main__":
    main()

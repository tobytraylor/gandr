#!/usr/bin/env python3
"""B005 static Children fallback compile/native/Wasm parity proof."""
from pathlib import Path
import hashlib, json, os, re, subprocess

ROOT = Path(__file__).resolve().parents[1]
OUT = Path(os.environ.get("GANDR_STATIC_CHILDREN_OUT", ROOT / "build/static-loading-children")).resolve()
SOURCE = ROOT / "examples/async/StaticLoadingChildren.gsx"
FUNCTIONS = ROOT / "examples/async/Parallel.gsx"
WASM = ROOT / ".tools/goose-to-wasm-v2026.6-10-linux-x64"

def run(cmd, **kw):
    return subprocess.run([str(x) for x in cmd], cwd=ROOT, check=True, text=True, **kw)

def compile_app(name, source):
    folder = OUT / name; folder.mkdir(parents=True, exist_ok=True)
    (folder / "App.gsx").write_text(source)
    support = folder / "capabilities.goose"
    support.write_text((ROOT / "examples/async/signal-capabilities.goose").read_text().replace(
        "namespace async_signal_model_support;", f"namespace {name}_support;", 1))
    run([ROOT / "scripts/gsxc", folder / "App.gsx", "--async-view", "--functions", FUNCTIONS,
         "--support", support, "--support-namespace", f"{name}_support",
         "--namespace", f"{name}_model", "--out", folder])
    run([WASM / "bin/goosew", folder / "client.goose", "--stdlib", WASM / "stdlib-web",
         "-O2", "--wasm-max-pages", "256", "-o", folder / "client.wasm"])
    return folder

def native(folder, name, event):
    probe = folder / "probe.goose"
    probe.write_text(f'''import std;
import os;
import {name}_model;
import {name}_model_owner;
import async_tasks from "{ROOT / 'packages/runtime/tasks'}";
namespace model={name}_model; namespace owner={name}_model_owner; namespace q=async_tasks;
fn drain(m:owner::Owner&, out:q::Work[>..]&) {{ out.clear(); loop {{ let w,ok=owner::take_work(m); if !ok {{ break; }} out.push(w); }} }}
fn main() {{ var m=owner::begin(); var work:q::Work[>..]=[]; drain(m,work); assert(model::valid(m.published));
var h:u8[>..]=[]; model::html(h,m.published); assert(find(h,"Please")<0); var initial:model::State[1]=[m.published]; assert(write_file("{folder}/initial.bin",initial.to_bytes())); assert(write_file("{folder}/initial.html",h)); assert(owner::stage(m,{event})!=0); owner::flush(m); drain(m,work); h.clear(); model::html(h,m.published);
assert(find(h,"static &amp; safe")>=0); assert(find(h,"Please &amp; hold")>=0); assert(find(h,"leaf:")>=0); assert(work.len==2); var pending:model::State[1]=[m.published]; assert(write_file("{folder}/pending.bin",pending.to_bytes())); assert(write_file("{folder}/pending.html",h));
for w in work {{ var b:u8[>..]=[]; format(b,w.request.key); assert(owner::complete(m,w.ticket,200,b)); }} h.clear(); assert(model::valid(m.published)); model::html(h,m.published); assert(find(h,">14<")>=0); var ready:model::State[1]=[m.published]; assert(write_file("{folder}/ready.bin",ready.to_bytes())); assert(write_file("{folder}/ready.html",h)); print("PASS static Children"); }}''')
    run([ROOT / "scripts/goose", "build", "--debug", "-o", folder / "probe", probe])
    result = subprocess.run([str(folder / "probe")], cwd=ROOT, text=True, capture_output=True)
    (folder / "native-output.log").write_text(result.stdout + result.stderr)
    assert result.returncode == 0 and "PASS static Children" in result.stdout

def reject_from_baseline(baseline, key, text, needle):
    folder = OUT / "negative-sources"; folder.mkdir(exist_ok=True)
    source = folder / (key + ".gsx"); source.write_text(text)
    before = {str(p.relative_to(baseline)): p.read_bytes() for p in baseline.rglob("*") if p.is_file()}
    source_before = {str(p): p.read_bytes() for p in (SOURCE, FUNCTIONS, source)}
    proc = subprocess.run([ROOT / "build/gsxc", source, "--async-view", "--functions", FUNCTIONS,
                           "--support", baseline / "capabilities.goose", "--support-namespace", "component_support",
                           "--namespace", "component_model", "--out", baseline, "--diagnostics", "json"],
                          cwd=ROOT, text=True, capture_output=True,
                          env=dict(os.environ, GANDR_PROJECT_ROOT=str(ROOT), GANDR_REPO_ROOT=str(ROOT)))
    (folder / (key + ".log")).write_text(proc.stdout + proc.stderr)
    assert proc.returncode != 0 and proc.stderr == "", (key, proc.stdout, proc.stderr)
    diagnostic = json.loads(proc.stdout)
    assert needle in diagnostic.get("message", ""), (key, diagnostic)
    location = diagnostic.get("location") or {}; excerpt = diagnostic.get("excerpt") or {}
    assert location.get("file") == str(source.resolve()), diagnostic
    lines = text.splitlines(); line = int(location.get("line", 0)); column = int(location.get("column", 0))
    assert 1 <= line <= len(lines) and 1 <= column <= len(lines[line-1])+1, diagnostic
    assert excerpt.get("text") == lines[line - 1], diagnostic
    assert excerpt.get("columnUnit") == "unicode-codepoint", diagnostic
    after = {str(p.relative_to(baseline)): p.read_bytes() for p in baseline.rglob("*") if p.is_file()}
    assert after == before, key
    assert {name: Path(name).read_bytes() for name in source_before} == source_before, key

def changed(source, old, new):
    result = source.replace(old, new)
    assert result != source, f"test mutation no longer matches: {old}"
    return result

def replace_call(source, replacement):
    result, count = re.subn(r'<Pending\s+label="Please & hold…">\s*<strong>static & safe</strong>\s*</Pending>', lambda _: replacement, source)
    assert count == 1, "expected exactly one original Loading fallback call"
    return result

def replace_pattern(source, pattern, replacement):
    result, count = re.subn(pattern, lambda _: replacement, source)
    assert count == 1, "expected one matching test fragment"
    return result

def main():
    OUT.mkdir(parents=True, exist_ok=True)
    source = SOURCE.read_text()
    inline = replace_call(source,
        '<section class="pending"><span>leaf:</span><span class="forwarded" title="Please & hold…">Please & hold…</span><strong>static & safe</strong><p>inner</p></section>')
    component, control = compile_app("component", source), compile_app("inline", inline)
    cm, im = (json.loads((p / "manifest.json").read_text()) for p in (component, control))
    for key in ("format", "profile", "root", "dependencies", "goosePackages", "ownedFailures", "instances", "branches", "fields", "events", "bindings", "effects", "loading", "head", "componentOwnership"):
        assert cm[key] == im[key], key
    event = next(e["id"] for e in cm["events"] if "true" in " ".join(i.get("code", "") for i in e.get("instructions", [])))
    native(component, "component", event); native(control, "inline", event)
    for name in ("initial.html", "pending.html", "ready.html"):
        assert (component / name).read_bytes() == (control / name).read_bytes(), name
    for name in ("initial.bin", "pending.bin", "ready.bin"):
        left, right = bytearray((component / name).read_bytes()), bytearray((control / name).read_bytes())
        assert len(left) == len(right) and 0 < len(left)-1 < 128, name
        assert left[0] == right[0] == len(left)-1, name
        assert left[1:9] == right[1:9] == b"1XSG\x01\0\0\0", name
        assert left[9:17] == int(cm["schema"],16).to_bytes(8,"little"), name
        assert right[9:17] == int(im["schema"],16).to_bytes(8,"little"), name
        left[9:17] = b"\0" * 8; right[9:17] = b"\0" * 8
        assert left == right, name
    reject_from_baseline(component, "duplicate", replace_call(source,
        '<Pending label="Please" children={<strong>one</strong>}><strong>two</strong></Pending>'),
        "both as nested markup and a prop")
    reject_from_baseline(component, "forward", changed(source, "<strong>static & safe</strong>", "{input}"),
                         "content must be static markup")
    reject_from_baseline(component, "named", changed(source, "children: Children", "slot: Children"),
                         "must be named children")
    reject_from_baseline(component, "default", replace_pattern(source, r"children:\s*Children\s*=\s*<></>", "children: Children = <strong>bad</strong>"),
                         "Children defaults")
    reject_from_baseline(component, "absent", replace_call(source, '<Pending label="Please" />'),
                         "requires nested Children")
    reject_from_baseline(component, "unused", replace_pattern(source, r'return\s*<section class="pending">\s*<span>leaf:</span>\s*\{children\}\s*<p>\{label\}</p>\s*</section>\s*;', 'return <section class="pending">unused</section>;'),
                         "placed exactly once")
    reject_from_baseline(component, "same-name", changed(source, '<strong>static & safe</strong>', '<strong>{label}</strong>'),
                         "content must be static markup")
    reject_from_baseline(component, "dynamic-attr", changed(source, '<strong>static & safe</strong>', '<strong class={input}>static</strong>'),
                         "caller runtime captures")
    reject_from_baseline(component, "forwarded-capture", changed(source, 'title={label}>{label}</span>', 'title={label}>{input}</span>'),
                         "declared parent props")
    reject_from_baseline(component, "control", changed(source, '<strong>static & safe</strong>', '<Show when={true}><strong>x</strong></Show>'),
                         "only static intrinsic markup")
    reject_from_baseline(component, "double-placement", replace_pattern(source, r"\{children\}\s*<p>\{label\}", "{children}{children}<p>{label}"), "placed exactly once")
    reject_from_baseline(component, "callback", changed(source, "<strong>static & safe</strong>", "<strong onClick={() => input++}>static</strong>"), "literal i64, bool or string values")
    cycle = replace_call(source, '<Loop />') + '\nfn Loop() { return <Loop />; }\n'
    reject_from_baseline(component, "cycle", cycle, "recursive Loading fallback")
    huge = '<Pending label="x">' + '<span>x</span>' * 4100 + '</Pending>'
    reject_from_baseline(component, "node-limit", replace_call(source, huge),
                         "exceeds 4096 nodes")
    run(["node", ROOT / "tests/static_loading_children.mjs"], env=dict(os.environ, GANDR_STATIC_CHILDREN_OUT=str(OUT)))
    (OUT / "qualification.json").write_text(json.dumps({"status":"passed", "native":True, "wasmO2":True, "browsers":["chromium","firefox"], "fullMetadataParity":True, "stateParity":"only manifest-verified schema bytes9:17 masked", "htmlParity":["initial","pending","ready"], "sourceSha256":hashlib.sha256(SOURCE.read_bytes()).hexdigest(), "negativeCases":len(list((OUT / "negative-sources").glob("*.log"))), "literalForwarding":True, "limits":["literal static Children only", "no caller runtime capture/dynamic owner/stream/Errored change"]}, indent=2)+"\n")
    print("PASS static Loading Children native/O2 Wasm/Chromium/Firefox projection parity")

if __name__ == "__main__": main()

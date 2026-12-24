#!/usr/bin/env python3
"""Focused B005 proof for pure-component Loading fallbacks.

Generated artifacts stay under the B005 proof directory, alongside compact
source/manifest evidence.
"""
from pathlib import Path
import hashlib
import json
import re
import shutil
import subprocess
import sys

ROOT = Path(__file__).resolve().parents[1]
OUT = ROOT / "build/dec23-release/B005/proof"
TOOL = ROOT / ".tools/goose-to-wasm-v2026.6-10-linux-x64"
SOURCE = ROOT / "examples/async/StaticLoadingFallback.gsx"
FUNCTIONS = ROOT / "examples/async/Parallel.gsx"


def run(cmd, **kw):
    return subprocess.run(cmd, cwd=ROOT, check=True, text=True, **kw)


def compile_variant(name: str, source_text: str):
    folder = OUT / name
    folder.mkdir(parents=True, exist_ok=True)
    source = folder / "App.gsx"
    source.write_text(source_text)
    support = folder / "capabilities.goose"
    support.write_text((ROOT / "examples/async/signal-capabilities.goose").read_text().replace(
        "namespace async_signal_model_support;", f"namespace {name}_support;", 1))
    run([str(ROOT / "scripts/gsxc"), str(source), "--async-view", "--functions", str(FUNCTIONS),
         "--support", str(support), "--support-namespace", f"{name}_support",
         "--namespace", f"{name}_model", "--out", str(folder)])
    run([str(TOOL / "bin/goosew"), str(folder / "client.goose"), "--stdlib", str(TOOL / "stdlib-web"),
         "-O2", "--wasm-max-pages", "256", "-o", str(folder / "client.wasm")])
    return folder


def rejected_variant(label: str, text: str, target: Path, snapshot, expected="Loading fallback", marker=None):
    folder = OUT / "negative" / label
    folder.mkdir(parents=True, exist_ok=True)
    source = folder / "App.gsx"
    source.write_text(text)
    support = target / "capabilities.goose"
    result = subprocess.run([str(ROOT / "scripts/gsxc"), str(source), "--async-view", "--functions", str(FUNCTIONS),
                             "--support", str(support), "--support-namespace", "component_support",
                             "--namespace", "component_model", "--out", str(target)], cwd=ROOT,
                            text=True, capture_output=True)
    log = result.stdout + result.stderr
    (folder / "diagnostic.log").write_text(log)
    assert result.returncode != 0, f"{label} was admitted"
    assert "App.gsx:" in log, f"{label} lost source location: {log}"
    assert expected in log, f"{label} was rejected outside the expected guard: {log}"
    if marker is not None:
        line = text[:text.index(marker)].count("\n") + 1
        assert f"App.gsx:{line}:" in log, f"{label} location did not anchor its definition: {log}"
    assert {p.name: p.read_bytes() for p in target.iterdir() if p.is_file()} == snapshot, label


def native_probe(folder: Path, name: str, visible_event: int):
    # Initial hidden state has no request.  A true visible event starts the
    # boundary and exposes the pure fallback until both fetches complete.
    probe = folder / "probe.goose"
    probe.write_text(f'''import std;
import os;
import {name}_model;
import {name}_model_owner;
import async_tasks from "../../../../../packages/runtime/tasks";
namespace model={name}_model; namespace owner={name}_model_owner; namespace q=async_tasks;
fn drain(m: owner::Owner&, w: q::Work[>..]&) {{ w.clear(); loop {{ let x,ok=owner::take_work(m); if !ok {{break;}} if x.kind==q::START {{w.push(x);}} }} }}
fn complete_all(m: owner::Owner&, w: q::Work[>..]&) {{ for x in w {{ var body:u8[>..]=[]; format(body,x.request.key); assert(owner::complete(m,x.ticket,200,body)); }} }}
fn main() {{
  var m=owner::begin(); var w:q::Work[>..]=[]; drain(m,w);
  var html:u8[>..]=[]; model::html(html,m.published);
  assert(find(html,"Please wait")<0); assert(w.len==0);
  var hidden:model::State[1]=[m.published]; assert(write_file("{folder}/hidden.bin",hidden.to_bytes())); assert(write_file("{folder}/hidden.html",html));
  assert(owner::stage(m,{visible_event})!=0); owner::flush(m); drain(m,w);
  html.clear(); model::html(html,m.published); assert(find(html,"Please wait")>=0); assert(find(html,"Ready result")<0); assert(find(html,"&amp; hold")>=0); assert(find(html,"&amp;amp;")<0); assert(write_file("{folder}/pending.html",html)); assert(w.len==2);
  complete_all(m,w); html.clear(); model::html(html,m.published);
  assert(find(html,"Please wait")<0); assert(find(html,"Ready result: ")>=0); assert(find(html,">14<")>=0);
  var initial:model::State[1]=[m.published]; assert(write_file("{folder}/ready.bin",initial.to_bytes()));
  assert(write_file("{folder}/ready.html",html)); print("PASS pure component Loading fallback native lifecycle");
}}
''')
    run([str(ROOT / "scripts/goose"), "build", "--debug", "-o", str(folder / "probe"), str(probe)])
    result = subprocess.run([str(folder / "probe")], cwd=ROOT, text=True, capture_output=True, check=True)
    (folder / "native-output.txt").write_text(result.stdout)
    assert "PASS pure component Loading fallback native lifecycle" in result.stdout


def main():
    OUT.mkdir(parents=True, exist_ok=True)
    source = SOURCE.read_text()
    hidden = compile_variant("component", source)
    # Compare both metadata and rendered HTML against equivalent inline markup.
    inline_text = source.replace('<Pending />', '<div role="status" class="pending-card"><span class="pending-mark">Please wait & hold…</span><em class="pending-note">Check back soon.</em><p>Loading <strong>details</strong> safely.</p></div>')
    inline = compile_variant("inline", inline_text)
    manifests = {k: json.loads((v / "manifest.json").read_text()) for k, v in (("component", hidden), ("inline", inline))}
    for key in ("format", "profile", "root", "dependencies", "goosePackages", "ownedFailures",
                "instances", "branches", "fields", "events", "bindings", "effects", "loading", "head", "componentOwnership"):
        assert key in manifests["component"] and key in manifests["inline"], key
        assert manifests["component"][key] == manifests["inline"][key], key
    assert manifests["component"].get("sourceSha256") != manifests["inline"].get("sourceSha256")
    visible_event = next(e["id"] for e in manifests["component"]["events"]
                         if "true" in " ".join(i.get("code", "") for i in e.get("instructions", [])))
    native_probe(hidden, "component", visible_event)
    inline_event = next(e["id"] for e in manifests["inline"]["events"]
                        if "true" in " ".join(i.get("code", "") for i in e.get("instructions", [])))
    native_probe(inline, "inline", inline_event)
    assert (hidden / "pending.html").read_bytes() == (inline / "pending.html").read_bytes()
    pending_html = (hidden / "pending.html").read_text()
    assert "&amp; hold" in pending_html and "&amp;amp;" not in pending_html
    snapshot = {p.name: p.read_bytes() for p in hidden.iterdir() if p.is_file()}
    # These cases are intentionally independent: a pure fallback cannot gain
    # reactive ownership, receive undeclared props/children, or recurse during expansion.
    # Keep their source and diagnostics in the proof directory for review.
    negatives = {
        "signal": source.replace('<Pending />', '<BadSignal />') +
        '\nfn BadSignal() { signal n = 1; return <p>{n}</p>; }\n',
        "effect": source.replace('<Pending />', '<BadEffect />') +
        '\nfn BadEffect() { signal n = 1; effect(n) { value => print(value); } return <p>bad</p>; }\n',
        "callback": source.replace('<Pending />', '<button onClick={() => input++}>bad</button>'),
        "callback-declaration": source.replace('<Pending />', '<BadCallback />') +
        '\nfn BadCallback() { fn noop() { print("noop"); } return <p>bad</p>; }\n',
        "context": source.replace('<Pending />', '<BadContext />') +
        '\nfn BadContext() from (format: fn(i64) -> i64) { return <p>{format(3)}</p>; }\n',
        "ref": source.replace('<Pending />', '<BadRef />') +
        '\nfn BadRef() { ref field: HTMLElement; return <input ref={field} />; }\n',
        "helper": source.replace('<Pending />', '<BadHelper />') +
        '\nfn helper() { return <span>bad</span>; } fn BadHelper() { return <p>{helper()}</p>; }\n',
        "async": source.replace('<Pending />', '<BadAsync />') +
        '\nfn BadAsync() { signal n = loadPair(1); return <p>{n}</p>; }\n',
        "props": source.replace('<Pending />', '<Pending value={1} />'),
        "children": source.replace('<Pending />', '<Pending>child</Pending>'),
        "cycle": source.replace('<Pending />', '<Cycle />') +
        '\nfn Cycle() { return <Cycle />; }\n',
    }
    deep = '<span>x</span>' * 5000
    negatives["budget"] = source.replace('<Pending />', '<TooDeep />') + f'\nfn TooDeep() {{ return <div>{deep}</div>; }}\n'
    leaf = 'x' * 8192
    negatives["markup-budget"] = source.replace('<Pending />', '<Dup5 />') + f'''\nfn Leaf() {{ return <span>{leaf}</span>; }}
fn Dup1() {{ return <div><Leaf /><Leaf /></div>; }}
fn Dup2() {{ return <div><Dup1 /><Dup1 /></div>; }}
fn Dup3() {{ return <div><Dup2 /><Dup2 /></div>; }}
fn Dup4() {{ return <div><Dup3 /><Dup3 /></div>; }}
fn Dup5() {{ return <div><Dup4 /><Dup4 /></div>; }}
'''
    for label, text in negatives.items():
        markers = {"signal":"fn BadSignal", "effect":"fn BadEffect", "callback-declaration":"fn BadCallback",
                   "ref":"fn BadRef", "helper":"fn helper", "async":"fn BadAsync", "cycle":"fn Cycle",
                   "budget":"fn TooDeep", "markup-budget":"fn Leaf"}
        rejected_variant(label, text, hidden, snapshot,
                         "ancestor context" if label == "context" else "Loading fallback", markers.get(label))
    browser = subprocess.run(["node", str(ROOT / "tests/static_loading_fallback.mjs")], cwd=ROOT,
                             text=True, capture_output=True)
    (OUT / "browser-output.log").write_text(browser.stdout + browser.stderr)
    assert browser.returncode == 0, browser.stdout + browser.stderr
    # Publish evidence only after the native and browser companion checks pass.
    report = {"checks": ["component/inline metadata parity", "native fallback/ready HTML", "native pending HTML escaping", "browser completed-image resume without refetch or DOM writes", "negative source-located guards", "rejected output preservation", "actual Wasm branch DOM", "held partial refresh", "hide/reopen abort", "disposal late-result suppression"],
              "engines": ["chromium", "firefox"], "negativeCases": list(negatives), "sourceSha256": hashlib.sha256(SOURCE.read_bytes()).hexdigest(), "actualWasm": True, "fullSuiteRun": False}
    (OUT / "qualification.json").write_text(json.dumps(report, indent=2) + "\n")
    print("PASS static Loading fallback source/metadata/native proof")


if __name__ == "__main__":
    main()

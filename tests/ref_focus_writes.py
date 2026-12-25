#!/usr/bin/env python3
"""B011 ref.focus followed by bounded scalar writes; browser proof is root-owned."""
from pathlib import Path
import json, os, subprocess

ROOT = Path(__file__).resolve().parents[1]
SOURCE = ROOT / "examples/reactivity/RefFocusWrites.gsx"
OUT = Path(os.environ.get("GANDR_REF_FOCUS_WRITES_OUT", ROOT / "build/ref-focus-writes")).resolve()

def run(cmd, **kwargs):
    return subprocess.run(cmd, cwd=ROOT, check=True, **kwargs)

def tree_snapshot(root):
    return {str(path.relative_to(root)): path.read_bytes() for path in root.rglob('*') if path.is_file()}

OUT.mkdir(parents=True, exist_ok=True)
run([str(ROOT / "scripts/gsxc"), str(SOURCE), "--out", str(OUT), "--root", "App", "--namespace", "ref_focus_writes_model"])
manifest = json.loads((OUT / "manifest.json").read_text())
assert manifest["root"] == "App" and len(manifest.get("browserRefs", [])) == 1
fields = {field["name"]: field["id"] for field in manifest["fields"]}
assert {"count", "focused", "blurred", "focusEvents"} <= fields.keys()
assert len(manifest.get("events", [])) >= 3
assert all(event.get("instructions") for event in manifest["events"])
model = (OUT / "ref_focus_writes_model.goose").read_text()
assert 'data-gs-ref=\\"0\\"' in model

harness = OUT / "native.goose"
harness.write_text(f'''import std; import os; import ref_focus_writes_model;
fn main() {{ let a=args(); var state=ref_focus_writes_model::initial(); assert(ref_focus_writes_model::valid(state)); var image:ref_focus_writes_model::State[1]=[state]; var html:u8[>..]=[]; ref_focus_writes_model::html(html,state); assert(find(html,"data-gs-ref=\\\"0\\\"")>=0); assert(write_file(a[1],to_bytes(image))); assert(write_file(a[2],html)); print("PASS ref focus writes SSR valid"); }}
''')
native = OUT / "native"
run([str(ROOT / "scripts/goose"), "build", "--debug", "--stdlib", str(ROOT / ".tools/goose-v2026.6-linux-x64/stdlib"), "-o", str(native), str(harness)])
run([str(native), str(OUT / "initial.bin"), str(OUT / "initial.html")])
wasm = ROOT / ".tools/goose-to-wasm-v2026.6-10-linux-x64/bin/goosew"
run([str(wasm), str(OUT / "client.goose"), "--target", "wasm-direct", "--stdlib", str(ROOT / ".tools/goose-to-wasm-v2026.6-10-linux-x64/bin/stdlib"), "-O2", "-o", str(OUT / "client.wasm"), "--debug"])

before = tree_snapshot(OUT)
authored_before = {str(SOURCE): SOURCE.read_bytes()}
negative_dir = OUT.parent / (OUT.name + "-negative")
negative_dir.mkdir(parents=True, exist_ok=True)
helper_path = os.path.relpath(ROOT / "examples/reactivity/conditional_helpers", negative_dir)
helper_import = f'import conditional_helpers from "{helper_path}";\n'
cases = {
    "focus-not-first": (SOURCE.read_text().replace("first.focus(); count += 1; focused = true;", "count += 1; first.focus(); focused = true;"), "ref focus handlers require focus() to be the first event operation", []),
    "multiple-focus": (SOURCE.read_text().replace("first.focus(); count += 1; focused = true;", "first.focus(); first.focus(); count += 1; focused = true;"), "mixed ref focus handlers require exactly one focus() operation", []),
    "focus-flush": (SOURCE.read_text().replace("first.focus(); count += 1; focused = true;", "first.focus(); flush(); count += 1; focused = true;"), "mixed ref focus handlers may contain only scalar signal assignments after focus()", []),
    "focus-latest": (SOURCE.read_text().replace("first.focus(); count += 1; focused = true;", "first.focus(); count = latest(count); focused = true;"), "mixed ref focus handlers may not use latest()", []),
    "owned-string": (SOURCE.read_text().replace("signal count = 0;", 'signal count = 0; signal text = "before";').replace("first.focus(); count += 1; focused = true;", "first.focus(); text = \"after\"; count += 1;"), "ref focus handlers may only be followed by scalar i64 or bool assignments", []),
    "helper-call": (helper_import + SOURCE.read_text().replace("first.focus(); count += 1; focused = true;", "first.focus(); focused = conditional_helpers::trace(focused); count += 1;"), "mixed ref focus handlers may not call helpers, resources or flush scopes", []),
    "show-after": (SOURCE.read_text().replace("<main>", "<Show when={focused}><main>").replace("</main>", "</main></Show>"), "Show currently requires the async-view profile", []),
    "show-before": (SOURCE.read_text().replace("<main>", "<main><Show when={focused}>").replace("</main>", "</Show></main>"), "Show currently requires the async-view profile", []),
    "async-profile": (SOURCE.read_text(), "refs are supported only in the static default profile", ["--async-view", "--functions", str(ROOT / "examples/async_effects/Functions.gsx"), "--support", str(ROOT / "examples/async_effects/capabilities.goose")]),
    "actions-profile": (SOURCE.read_text(), "refs are not supported in the actions profile", ["--actions", "--functions", str(ROOT / "examples/actions/OptimisticFunctions.gsx"), "--server-functions", str(ROOT / "examples/actions/OptimisticServer.gsx"), "--support", str(ROOT / "examples/actions/OptimisticBackend.goose"), "--support-namespace", "optimistic_action_model_support"]),
}
# A real default-profile keyed group reaches the whole-page composition guard
# regardless of whether discovery encounters it before or after the handler.
keyed_defs = "struct Row { id: i64 }\nfn key(row: Row) -> i64 { return row.id; }\nfn RowView(row: Row) { return <span>{row.id}</span>; }\n"
keyed_markup = '<For each={rows} keyed={key}>{row => <RowView row={row} />}</For>'
for order in ("before", "after"):
    text = keyed_defs + SOURCE.read_text().replace("signal count = 0;", "signal count = 0; signal rows = [Row { id: 1 }];")
    text = text.replace("<main>", "<main>" + keyed_markup) if order == "before" else text.replace("</main>", keyed_markup + "</main>")
    cases["keyed-" + order] = (text, "mixed ref focus handlers do not support Show or keyed groups", [])
negative_results = []
for name, (text, needle, flags) in cases.items():
    source = negative_dir / f"{name}.gsx"; source.write_text(text)
    negative_bytes = source.read_bytes()
    result = subprocess.run([str(ROOT / "scripts/gsxc"), str(source), *flags, "--namespace", "ref_focus_writes_negative", "--diagnostics", "json", "--out", str(OUT)], cwd=ROOT, text=True, capture_output=True)
    assert result.returncode != 0 and needle in result.stdout, (name, result.stdout, result.stderr)
    diagnostic = json.loads(result.stdout)
    if name not in {"async-profile", "show-after", "show-before"}:
        assert diagnostic.get("location", {}).get("file") == str(source), (name, diagnostic)
        assert diagnostic.get("location", {}).get("line", 0) > 0, (name, diagnostic)
        assert diagnostic.get("excerpt", {}).get("text"), (name, diagnostic)
    assert tree_snapshot(OUT) == before, name
    assert source.read_bytes() == negative_bytes, name
    assert {str(SOURCE): SOURCE.read_bytes()} == authored_before, name
    negative_results.append({"name": name, "needle": needle})
(OUT / "negative-checks.json").write_text(json.dumps(negative_results, indent=2) + "\n")
action_out = OUT.parent / (OUT.name + "-action-control")
run([str(ROOT / "scripts/gsxc"), str(ROOT / "examples/actions/Optimistic.gsx"), "--actions", "--functions", str(ROOT / "examples/actions/OptimisticFunctions.gsx"), "--server-functions", str(ROOT / "examples/actions/OptimisticServer.gsx"), "--support", str(ROOT / "examples/actions/OptimisticBackend.goose"), "--support-namespace", "optimistic_action_model_support", "--namespace", "ref_focus_action_control", "--out", str(action_out)])
assert not json.loads((action_out / "manifest.json").read_text()).get("browserRefs")
assert {str(SOURCE): SOURCE.read_bytes()} == authored_before
if os.environ.get("B011_PREPARE_ONLY") != "1":
    run(["node", str(ROOT / "tests/ref_focus_writes.mjs")], env={**os.environ, "GANDR_REF_FOCUS_WRITES_OUT": str(OUT)})
else:
    print("B011 ref focus writes browser proof skipped by B011_PREPARE_ONLY=1")
print("PASS ref focus writes native/O2 preparation and source-preserving negative guards")

#!/usr/bin/env python3
"""Executed native/Wasm proof of wrapped selected dependencies and opaque calls."""
from pathlib import Path
import hashlib
import json
import re
import subprocess

ROOT = Path(__file__).resolve().parents[1]
OUT = ROOT / "build/dec23-release/B006/proof"
SOURCE = ROOT / "examples/reactivity/WrappedConditionalMemo.gsx"
OUT.mkdir(parents=True, exist_ok=True)

def run(command, **options):
    return subprocess.run(list(map(str, command)), cwd=ROOT, check=True, text=True, **options)

run([ROOT / "scripts/gsxc", SOURCE, "--out", OUT, "--namespace", "wrapped_model"])
manifest = json.loads((OUT / "manifest.json").read_text())
fields = {field["name"]: field for field in manifest["fields"]}
memo_names = ["negated", "total", "compared", "nested", "logical", "opaque", "guarded", "pair"]
assert [field["name"] for field in manifest["fields"] if field["kind"] == "memo"] == memo_names
assert [fields[name]["deps"] for name in memo_names] == [7, 15, 15, 15, 15, 7, 17, 31]
events = {name: next(event["id"] for event in manifest["events"]
                    if any(instruction.get("id") == fields[name]["id"] for instruction in event["instructions"]))
          for name in ["left", "right", "offset", "useLeft", "unrelated"]}

# Instrument only memo evaluation sites, before equality suppression. Checking
# the published dirty mask alone cannot distinguish skipped from equal work.
model_path = OUT / "wrapped_model.goose"
model = model_path.read_text()
start = model.index("fn settle(")
end = model.index("\nfn read(", start)
settle = model[start:end]
counter = 0
def instrument(match):
    global counter
    result = f"        memo_evaluations[{counter}]++;\n" + match.group(0)
    counter += 1
    return result
settle = re.sub(r"^        let next:.*$", instrument, settle, flags=re.MULTILINE)
assert counter == len(memo_names), counter
model_path.write_text(model[:start] + f"var memo_evaluations:i64[{counter}]=[0;{counter}];\n"
                      "fn evaluations(index:i32)->i64 { return memo_evaluations[index]; }\n" + settle + model[end:])

# Each observation records values and actual evaluation counts. Both backends
# execute this same sequence, including an unrelated edit and a queued switch.
steps = ["right", "unrelated", "left", "offset", "useLeft", "left", "right"]
expected_counts = [[0,0,0,0,0,0], [0,0,0,0,1,1], [0,0,0,0,1,1],
                   [1,1,1,1,2,2], [1,2,2,2,3,2], [2,3,3,3,4,3],
                   [2,3,3,3,5,4], [3,4,4,4,6,5], [4,5,5,5,7,6]]
expected_values = [[-10,12,1,-12,1,10], [-10,12,1,-12,1,10], [-10,12,1,-12,1,10],
                   [-11,13,1,-13,1,11], [-11,14,1,-14,1,11], [-21,24,1,-24,0,21],
                   [-21,24,1,-24,0,21], [-22,25,1,-25,0,22], [-13,16,1,-16,1,13]]
# The RHS divides by zero initially and must remain unevaluated while the OR
# is short-circuited. The unrelated event makes it safe before switching.
# Safe logical masks now skip inactive RHS dependencies, including an entire
# nested conditional. Gate transitions still reevaluate each logical memo.
for counts, logical in zip(expected_counts, [0,0,0,1,2,3,3,3,4], strict=True):
    counts[4] = logical
for counts, guarded in zip(expected_counts, [0,0,0,0,0,1,1,1,2], strict=True):
    counts.append(guarded)
for values in expected_values:
    values.append(1)
for counts, pair in zip(expected_counts, [0,0,0,1,2,3,3,4,5], strict=True):
    counts.append(pair)
for values, pair in zip(expected_values, [12,12,12,13,14,22,22,23,16], strict=True):
    values.append(pair)
observe = '\n'.join(f'    print("value",{index},"=",wrapped_model::read(s,{fields[name]["id"]}));'
                    for index, name in enumerate(memo_names))
commands = '\n'.join(f'    wrapped_model::apply(s,{events[name]}); observe(s);' for name in steps)
fixture = f'''import std;
import wrapped_model;
import conditional_helpers from "../../../../examples/reactivity/conditional_helpers";
fn observe(s:const wrapped_model::State&) {{
{observe}
    for i in {counter} {{ print("count",i,"=",wrapped_model::evaluations(i as i32)); }}
    print("observation");
}}
fn main() {{
    var s=wrapped_model::initial(); observe(s);
{commands}
    var q=wrapped_model::Writes {{}};
    wrapped_model::stage(s,q,{events["useLeft"]},wrapped_model::commit);
    wrapped_model::stage(s,q,{events["left"]},wrapped_model::commit);
    wrapped_model::commit(s,q); observe(s);
    print("PASS wrapped conditional memos");
}}
'''
(OUT / "probe.goose").write_text(fixture)
run([ROOT / "scripts/goose", "build", "--debug", "-o", OUT / "probe", OUT / "probe.goose"])
native = run([OUT / "probe"], capture_output=True).stdout
(OUT / "native-output.log").write_text(native)
(OUT / "expected.json").write_text(json.dumps({"counts": expected_counts, "values": expected_values,
                                               "selectorCalls": 7, "events": events,
                                               "fields": [fields[name]["id"] for name in memo_names], "steps": steps}, indent=2) + "\n")

def verify(output):
    chunks = output.split("observation\n")[:-1]
    assert len(chunks) == len(expected_counts), output
    assert output.splitlines().count("selector") == 7, output
    for index, chunk in enumerate(chunks):
        assert list(map(int, re.findall(r"count\d+=(-?\d+)", chunk))) == expected_counts[index], (index, chunk)
        assert list(map(int, re.findall(r"value\d+=(-?\d+)", chunk))) == expected_values[index], (index, chunk)
verify(native)
tool = ROOT / ".tools/goose-to-wasm-v2026.6-10-linux-x64"
run([tool / "bin/goosew", OUT / "probe.goose", "--stdlib", tool / "stdlib-web", "-O2", "-o", OUT / "probe.wasm"])
# Resume the actual generated client from a native-written checked frame and
# replay the same events through its event/flush API, then test disposal.
(OUT / "state.goose").write_text('''import std;
import os;
import wrapped_model;
import conditional_helpers from "../../../../examples/reactivity/conditional_helpers";
fn main() { var image:wrapped_model::State[1]=[wrapped_model::initial()];
    assert(write_file("build/dec23-release/B006/proof/state.bin",image.to_bytes())); }
''')
run([ROOT / "scripts/goose", "build", "--debug", "-o", OUT / "state", OUT / "state.goose"])
run([OUT / "state"], capture_output=True)
client = OUT / "client.goose"
text = client.read_text()
assert text.count("fn main() {}") == 1
client.write_text(text.replace("fn main() {}", "export fn evaluations(index:i32)->i64 { return wrapped_model::evaluations(index); }\nfn main() {}"))
run([tool / "bin/goosew", client, "--stdlib", tool / "stdlib-web", "-O2", "-o", OUT / "client.wasm"])
run(["node", ROOT / "tests/wrapped_conditional_memo.mjs"])
(OUT / "qualification.json").write_text(json.dumps({"passed": True, "observations": len(expected_counts),
    "native": True, "executedWasm": True, "generatedClientWasm": True, "opaqueSelectorCalls": 7, "sourceSha256": hashlib.sha256(SOURCE.read_bytes()).hexdigest(),
    "fullSuiteRun": False}, indent=2) + "\n")
print("PASS wrapped conditional memo native/Wasm evaluation counts and opaque calls")

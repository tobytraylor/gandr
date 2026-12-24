#!/usr/bin/env python3
"""Native and actual generated-Wasm proof of conservative selector masks."""
from html.parser import HTMLParser
from pathlib import Path
import hashlib
import json
import os
import re
import subprocess

ROOT = Path(__file__).resolve().parents[1]
OUT = Path(os.environ.get("GANDR_UNTRACKED_MEMO_OUT", ROOT / "build/untracked-conditional-memo")).resolve()
SOURCE = ROOT / "examples/reactivity/UntrackedConditionalMemo.gsx"
OUT.mkdir(parents=True, exist_ok=True)


def run(command, **options):
    return subprocess.run(list(map(str, command)), cwd=ROOT, check=True, text=True, **options)


run([ROOT / "scripts/gsxc", SOURCE, "--out", OUT, "--namespace", "untracked_model"])
manifest = json.loads((OUT / "manifest.json").read_text())
fields = manifest["fields"]
assert [f["name"] for f in fields] == ["flag", "left", "right", "unrelated", "direct", "unary", "tracked", "chosen", "negated", "chosen", "negated", "contextual"]
assert [f["deps"] for f in fields] == [0, 0, 0, 0, 6, 6, 7, 6, 6, 7, 7, 6]
field_ids = [f["id"] for f in fields]
memos = [f for f in fields if f["kind"] == "memo"]
events = {f["name"]: next(e["id"] for e in manifest["events"] if any(i.get("id") == f["id"] for i in e["instructions"])) for f in fields[:4]}
steps = ["right", "unrelated", "left", "flag", "left", "right"]
# Independent value and evaluation-count oracle. Untracked selectors do not
# react to the flag alone, but must react to a subsequently edited old input.
# The ordinary tracked control still skips an inactive input.
values = [
    [1,10,20,0,10,-10,10,10,-10,10,-10,10],
    [1,10,21,0,10,-10,10,10,-10,10,-10,10],
    [1,10,21,1,10,-10,10,10,-10,10,-10,10],
    [1,11,21,1,11,-11,11,11,-11,11,-11,11],
    [0,11,21,1,11,-11,21,11,-11,21,-21,11],
    [0,12,21,1,21,-21,21,21,-21,21,-21,21],
    [0,12,22,1,22,-22,22,22,-22,22,-22,22],
    [1,13,22,1,13,-13,13,13,-13,13,-13,13],
]
counts = [
    [0,0,0,0,0,0,0,0],
    [1,1,0,1,1,1,1,1],
    [1,1,0,1,1,1,1,1],
    [2,2,1,2,2,2,2,2],
    [2,2,2,2,2,3,3,2],
    [3,3,2,3,3,4,4,3],
    [4,4,3,4,4,5,5,4],
    [5,5,4,5,5,6,6,5],
]
selector_calls = [2,4,4,6,8,10,12,14]
model_path = OUT / "untracked_model.goose"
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
assert counter == len(memos) == 8
model_path.write_text(model[:start] + f"var memo_evaluations:i64[{counter}]=[0;{counter}];\n"
                      "fn evaluations(index:i32)->i64 { return memo_evaluations[index]; }\n" + settle + model[end:])
observe = "\n".join(f'    print("value",{i},"=",untracked_model::read(s,{f["id"]}));' for i, f in enumerate(fields))
commands = "\n".join(f'    untracked_model::apply(s,{events[name]}); observe(s);' for name in steps)
fixture = f'''import std;
import untracked_model;
import conditional_helpers from "{ROOT / 'examples/reactivity/conditional_helpers'}";
fn observe(s:const untracked_model::State&) {{
    assert(untracked_model::valid(s));
{observe}
    for i in {counter} {{ print("count",i,"=",untracked_model::evaluations(i as i32)); }}
    print("observation");
}}
fn main() {{
    var s=untracked_model::initial(); observe(s);
{commands}
    var writes=untracked_model::Writes {{}};
    untracked_model::stage(s,writes,{events['flag']},untracked_model::commit);
    untracked_model::stage(s,writes,{events['left']},untracked_model::commit);
    untracked_model::commit(s,writes); observe(s);
    print("PASS untracked conditional memo native");
}}
'''
(OUT / "probe.goose").write_text(fixture)
run([ROOT / "scripts/goose", "build", "--debug", "-o", OUT / "probe", OUT / "probe.goose"])
native = run([OUT / "probe"], capture_output=True).stdout
(OUT / "native-output.log").write_text(native)
chunks = native.split("observation\n")[:-1]
assert len(chunks) == len(values)
cumulative_calls = 0
for index, chunk in enumerate(chunks):
    assert list(map(int, re.findall(r"value\d+=(-?\d+)", chunk))) == values[index], (index, chunk)
    assert list(map(int, re.findall(r"count\d+=(-?\d+)", chunk))) == counts[index], (index, chunk)
    cumulative_calls += chunk.splitlines().count("selector")
    assert cumulative_calls == selector_calls[index], (index, chunk)
# The portable probe has no file I/O. A separate native process writes the
# initial checked frame/HTML before any event, without test-seeding the client.
(OUT / "state.goose").write_text(f'''import std;
import os;
import untracked_model;
import conditional_helpers from "{ROOT / 'examples/reactivity/conditional_helpers'}";
fn main() {{
    var image:untracked_model::State[1]=[untracked_model::initial()];
    assert(untracked_model::valid(image[0]));
    assert(write_file({json.dumps(str(OUT / 'state.bin'))},image.to_bytes()));
    var html:u8[>..]=[]; untracked_model::html(html,image[0]);
    assert(write_file({json.dumps(str(OUT / 'initial.html'))},html));
}}
''')
run([ROOT / "scripts/goose", "build", "--debug", "-o", OUT / "state", OUT / "state.goose"])
(OUT / "state-output.log").write_text(run([OUT / "state"], capture_output=True).stdout)


class Texts(HTMLParser):
    def __init__(self):
        super().__init__(convert_charrefs=True)
        self.texts = {}
        self.current = None

    def handle_starttag(self, tag, attrs):
        key = dict(attrs).get("data-gs-text")
        if key is not None:
            assert self.current is None
            self.current = key
            self.texts[key] = ""

    def handle_data(self, data):
        if self.current is not None:
            self.texts[self.current] += data

    def handle_endtag(self, tag):
        if self.current is not None:
            self.current = None


texts = Texts()
texts.feed((OUT / "initial.html").read_text())
bindings = []
for binding in manifest["bindings"]:
    assert binding["kind"] == "text" and binding["type"] == "i64"
    match = re.fullmatch(r"s\.v(\d+)", binding["code"])
    assert match, binding
    bindings.append({"id": binding["id"], "field": int(match[1])})
assert len(bindings) == len(texts.texts) == 8
assert texts.texts == {str(b["id"]): str(values[0][field_ids.index(b["field"])]) for b in bindings}
plan = {"fieldIds": field_ids, "memoIds": [f["id"] for f in memos], "events": events, "steps": steps,
        "queued": ["flag", "left"], "values": values, "counts": counts, "selectorCalls": selector_calls,
        "textBindings": bindings, "initialTexts": texts.texts}
(OUT / "expected.json").write_text(json.dumps(plan, indent=2) + "\n")
tool = ROOT / ".tools/goose-to-wasm-v2026.6-10-linux-x64"
run([tool / "bin/goosew", OUT / "probe.goose", "--stdlib", tool / "stdlib-web", "-O2", "-o", OUT / "probe.wasm"])
client = OUT / "client.goose"
text = client.read_text()
assert text.count("fn main() {}") == 1
client.write_text(text.replace("fn main() {}", "export fn evaluations(index:i32)->i64 { return untracked_model::evaluations(index); }\nfn main() {}"))
run([tool / "bin/goosew", client, "--stdlib", tool / "stdlib-web", "-O2", "-o", OUT / "client.wasm"])
run(["node", ROOT / "tests/untracked_conditional_memo.mjs"], env={**os.environ, "GANDR_UNTRACKED_MEMO_OUT": str(OUT)})
(OUT / "qualification.json").write_text(json.dumps({"status": "passed", "native": True, "executedWasmO2": True,
    "generatedClientWasmO2": True, "observations": len(values), "memoEvaluationCounters": counter,
    "textBindings": len(bindings), "opaqueCallsNative": selector_calls[-1],
    "sourceSha256": hashlib.sha256(SOURCE.read_bytes()).hexdigest(),
    "limits": ["conservative fixed-owner dependency union", "no general dynamic graph or browser-engine claim"]}, indent=2) + "\n")
print("PASS untracked selectors native/O2 Wasm/client: direct, forwarded, helper prop, context, tracked control and queued publication")

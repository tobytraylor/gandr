#!/usr/bin/env python3
"""Fresh native/Wasm checks of the four adaptations of Solid documentation.

These checks verify Gandr behavior, not execution of the upstream JavaScript.
No site, listener, benchmark, or historical results directory is required.
"""
from pathlib import Path
import hashlib
import json
import os
import subprocess
import re
import tempfile
from html.parser import HTMLParser

ROOT = Path(__file__).resolve().parents[1]
_configured_out = os.environ.get("GANDR_SOLID_CATALOG_OUT")
OUT = Path(_configured_out) if _configured_out else Path(tempfile.mkdtemp(prefix="solid-example-catalog-", dir=ROOT / "build"))
OUT.mkdir(parents=True, exist_ok=True)
COMMANDS = OUT / "commands"; COMMANDS.mkdir(exist_ok=True)
_command_index = 0
TOOL = ROOT / ".tools/goose-to-wasm-v2026.6-10-linux-x64"
CASES = [
    {"slug": "shipping", "source": "ShippingEstimate.gsx",
     "initial": [1, 12, 5, 17], "expected": [1, 12, 5, 17],
     "expectedSteps": [[2, 24, 5, 29], [3, 36, 5, 41], [4, 48, 5, 53], [5, 60, 0, 60], [4, 48, 5, 53], [3, 36, 5, 41], [2, 24, 5, 29], [1, 12, 5, 17], [1, 12, 5, 17]],
     "expectedTexts": [["1", "12", "5", "17", "Add more for free shipping"], ["2", "24", "5", "29", "Add more for free shipping"], ["3", "36", "5", "41", "Add more for free shipping"], ["4", "48", "5", "53", "Add more for free shipping"], ["5", "60", "0", "60", "Free shipping"], ["4", "48", "5", "53", "Add more for free shipping"], ["3", "36", "5", "41", "Add more for free shipping"], ["2", "24", "5", "29", "Add more for free shipping"], ["1", "12", "5", "17", "Add more for free shipping"], ["1", "12", "5", "17", "Add more for free shipping"]],
     "upstream": "https://docs.solidjs.com/concepts/reactivity/#try-it-a-shipping-estimate"},
    {"slug": "cart", "source": "DerivedCart.gsx",
     "initial": [1, 0, 20, 20], "expected": [2, 0, 40, 40],
     "expectedSteps": [[1, 1, 20, 18], [2, 1, 40, 36], [2, 0, 40, 40]],
     "expectedTexts": [["1", "20", "20", "Full price"], ["1", "20", "18", "Discount applied"], ["2", "40", "36", "Discount applied"], ["2", "40", "40", "Full price"]],
     "upstream": "https://docs.solidjs.com/guides/avoid-unnecessary-effects/"},
    {"slug": "props", "source": "ReactiveProps.gsx",
     "initial": [1, 12, 10], "expected": [3, 36, 20],
     "expectedSteps": [[2, 24, 15], [3, 36, 20]],
     "expectedTexts": [["1", "12", "2", "10"], ["2", "24", "3", "15"], ["3", "36", "4", "20"]],
     "upstream": "https://docs.solidjs.com/concepts/components-and-jsx/#props"},
]
env = {**os.environ, "GANDR_REPO_ROOT": str(ROOT), "GANDR_PROJECT_ROOT": str(ROOT)}

def run(command):
    global _command_index
    _command_index += 1
    result = subprocess.run([str(arg) for arg in command], cwd=ROOT, env=env,
                            text=True, capture_output=True)
    (COMMANDS / f"{_command_index:03d}.log").write_text(
        "argv=" + json.dumps([str(arg) for arg in command]) +
        f"\nexit={result.returncode}\nstdout={result.stdout}\nstderr={result.stderr}")
    if result.returncode:
        raise subprocess.CalledProcessError(result.returncode, command, result.stdout, result.stderr)
    return result.stdout

def sha(path):
    return hashlib.sha256(path.read_bytes()).hexdigest()

class TextBindingParser(HTMLParser):
    def __init__(self):
        super().__init__(); self.active = None; self.values = {}
    def handle_starttag(self, tag, attrs):
        attrs = dict(attrs)
        if "data-gs-text" in attrs:
            self.active = attrs["data-gs-text"]; self.values.setdefault(self.active, [])
    def handle_endtag(self, tag):
        if tag in ("span", "p", "strong", "em", "button", "h1", "h2", "label"):
            self.active = None
    def handle_data(self, data):
        if self.active is not None: self.values[self.active].append(data)

def text_bindings(html_path):
    parser = TextBindingParser(); parser.feed(html_path.read_text())
    return {key: "".join(value) for key, value in parser.values.items()}

for case in CASES:
    source = ROOT / "examples/reactivity/examples" / case["source"]
    directory = OUT / case["slug"]
    namespace = "catalog_" + case["slug"]
    run([ROOT / "scripts/gsxc", source, "--namespace", namespace, "--out", directory])
    manifest = json.loads((directory / "manifest.json").read_text())
    text_binding_ids = [str(item["id"]) for item in manifest["bindings"] if item.get("kind") == "text" and item.get("deps", 0) > 0]
    assert len(text_binding_ids) == len(case["expectedTexts"][0]), (case["slug"], text_binding_ids)
    field_by_name = {item["name"]: item["field"] for item in manifest["fields"]}
    def event_for_field(field):
        return next(event["id"] for event in manifest["events"]
                    if any(item.get("field") == field for item in event.get("instructions", [])))
    if case["slug"] == "shipping":
        more_candidates = [event["id"] for event in manifest["events"] if any(item.get("field") == field_by_name["quantity"] and "+" in item.get("code", "") for item in event.get("instructions", []))]
        less_candidates = [event["id"] for event in manifest["events"] if any(item.get("field") == field_by_name["quantity"] and ">" in item.get("code", "") for item in event.get("instructions", []))]
        assert len(more_candidates) == 1 and len(less_candidates) == 1, (more_candidates, less_candidates)
        more, less = more_candidates[0], less_candidates[0]
        case["events"] = [more] * 4 + [less] * 5
    elif case["slug"] == "cart":
        add = event_for_field(field_by_name["quantity"]); toggle = event_for_field(field_by_name["discounted"])
        case["events"] = [toggle, add, toggle]
    elif case["slug"] == "props":
        case["events"] = [event_for_field(field_by_name["quantity"])] * 2
    assert len(case["events"]) == len(case["expectedSteps"]) and len(case["expectedTexts"]) == len(case["events"]) + 1
    fixture = directory / "fixture.goose"
    fixture.write_text(f'''import std;
import os;
import {namespace};
fn main() {{
    let argv = args(); var image = [{namespace}::initial()];
    assert({namespace}::valid(image[0]));
    assert(write_file(argv[1], to_bytes(image)));
    var html: u8[>..] = []; {namespace}::html(html, image[0]); assert(write_file(argv[2], html));
    for index in 3..argv.len {{
        let event, ok = parse_int(argv[index]); assert(ok);
        {namespace}::apply(image[0], event as i32);
    }}
    assert({namespace}::valid(image[0]));
    assert(write_file(argv[1], to_bytes(image)));
    html = []; {namespace}::html(html, image[0]); assert(write_file(argv[2], html));
    var values: u8[>..] = []; values.append("[");
    for index in {len(case['initial'])} {{
        if index > 0 {{ values.append(","); }}
        format(values, {namespace}::read(image[0], index as i32));
    }}
    values.append("]"); print(values);
}}
''')
    binary = directory / "fixture"
    run([ROOT / "scripts/goose", "build", "--debug", "-o", binary, fixture])
    image = directory / "state.bin"; html = directory / "state.html"
    checkpoints = []; history = []
    for step, expected in enumerate([case["initial"]] + case["expectedSteps"], 0):
        step_image = directory / ("state.bin" if step == 0 else f"state-{step}.bin")
        step_html = directory / ("state.html" if step == 0 else f"state-{step}.html")
        if step: history.append(case["events"][step - 1])
        values = json.loads(run([binary, step_image, step_html, *map(str, history)]))
        assert values == expected, (case["slug"], step, values, expected)
        texts = text_bindings(step_html)
        assert sorted(texts) == sorted(text_binding_ids), (case["slug"], step, texts, text_binding_ids)
        assert [texts[key] for key in text_binding_ids] == case["expectedTexts"][step], (case["slug"], step, texts)
        checkpoints.append({"step": step, "event": history[-1] if history else None,
                            "values": values, "image": str(step_image), "html": str(step_html),
                            "imageSha256": sha(step_image), "htmlSha256": sha(step_html),
                            "texts": texts})
    wasm = directory / "app.wasm"
    run([TOOL / "bin/goosew", directory / "client.goose", "--stdlib", TOOL / "stdlib-web",
         "-O2", "--wasm-max-pages", "256", "-o", wasm])
    case.update(source=str(source.relative_to(ROOT)), directory=str(directory),
                sourceSha256=sha(source), nativeSha256=sha(binary), wasmSha256=sha(wasm),
                imageSha256=sha(image), initialTexts=checkpoints[0]["texts"],
                textBindingIds=text_binding_ids, initialCheckpoint=checkpoints[0],
                checkpoints=checkpoints[1:])

# Conditional class values use the existing source-backed core example. Build
# it fresh and provide its native-produced image to the shared JS/Wasm proof;
# this is not a duplicate source or an upstream-JS execution claim.
run(["python3", ROOT / "scripts/build-core-examples.py", "--profile", "conditional-classes"])
class_dir = ROOT / "build/core-examples/conditional-classes"
class_image = class_dir / "catalog-state.bin"
class_html = class_dir / "catalog-state.html"
run([class_dir / "fixture", class_image, class_html])
class_initial = class_html.read_text()
assert re.search(r'class="base disabled\s*"', class_initial), class_initial
class_toggled = class_dir / "catalog-toggled.html"
run([class_dir / "fixture", class_dir / "catalog-toggled.bin", class_toggled, "0"])
assert re.search(r'class="base active highlighted\s*"', class_toggled.read_text())
class_source = ROOT / "examples/reactivity/ConditionalClasses.gsx"
class_wasm = ROOT / "build/public/conditional-classes.wasm"
class_case = {"source": str(class_source.relative_to(ROOT)), "directory": str(class_dir),
              "wasm": str(class_wasm), "image": str(class_image),
              "sourceSha256": sha(class_source), "wasmSha256": sha(class_wasm),
              "nativeSha256": sha(class_dir / "fixture"), "nativeHtmlSha256": sha(class_html),
              "imageSha256": sha(class_image), "initialClasses": ["base", "disabled"],
              "toggledClasses": ["active", "base", "highlighted"]}

plan = OUT / "cases.json"
plan.write_text(json.dumps({"cases": CASES, "classCase": class_case}, indent=2) + "\n")
run(["node", ROOT / "tests/solid_example_catalog.mjs", plan])
report = {"cases": CASES, "classCase": class_case, "conditionalClassesNativeWasm": True, "nativeWasmParity": True, "upstreamJavaScriptExecuted": False,
          "fullConformance": False, "listenerStarted": False, "fullSuiteRun": False,
          "resultsWrites": False, "attempt": str(OUT)}
target = ROOT / "build/solid-example-catalog/proof.json"
target.parent.mkdir(parents=True, exist_ok=True)
target.write_text(json.dumps(report, indent=2) + "\n")
print("PASS four source-backed Solid documentation adaptations: fresh native/Wasm resumption, events and class updates")

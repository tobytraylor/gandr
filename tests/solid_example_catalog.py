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
import tempfile
import re

ROOT = Path(__file__).resolve().parents[1]
OUT = Path(tempfile.mkdtemp(prefix="solid-example-catalog-", dir=ROOT / "build"))
TOOL = ROOT / ".tools/goose-to-wasm-v2026.6-10-linux-x64"
CASES = [
    {"slug": "shipping", "source": "ShippingEstimate.gsx", "events": [1, 1, 1, 1],
     "initial": [1, 12, 5, 17], "expected": [5, 60, 0, 60],
     "upstream": "https://docs.solidjs.com/concepts/reactivity/#try-it-a-shipping-estimate"},
    {"slug": "cart", "source": "DerivedCart.gsx", "events": [1, 0],
     "initial": [1, 0, 20, 20], "expected": [2, 1, 40, 36],
     "upstream": "https://docs.solidjs.com/guides/avoid-unnecessary-effects/"},
    {"slug": "props", "source": "ReactiveProps.gsx", "events": [0],
     "initial": [1, 12, 10], "expected": [2, 24, 15],
     "upstream": "https://docs.solidjs.com/concepts/components-and-jsx/#props"},
]
env = {**os.environ, "GANDR_REPO_ROOT": str(ROOT), "GANDR_PROJECT_ROOT": str(ROOT)}

def run(command):
    return subprocess.run([str(arg) for arg in command], cwd=ROOT, env=env,
                          check=True, text=True, capture_output=True).stdout

def sha(path):
    return hashlib.sha256(path.read_bytes()).hexdigest()

for case in CASES:
    source = ROOT / "examples/reactivity/examples" / case["source"]
    directory = OUT / case["slug"]
    namespace = "catalog_" + case["slug"]
    run([ROOT / "scripts/gsxc", source, "--namespace", namespace, "--out", directory])
    fixture = directory / "fixture.goose"
    fixture.write_text(f'''import std;
import os;
import {namespace};
fn main() {{
    let argv = args(); var image = [{namespace}::initial()];
    assert({namespace}::valid(image[0]));
    assert(write_file(argv[1], to_bytes(image)));
    for index in 2..argv.len {{
        let event, ok = parse_int(argv[index]); assert(ok);
        {namespace}::apply(image[0], event as i32);
    }}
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
    image = directory / "state.bin"
    assert json.loads(run([binary, image])) == case["initial"]
    assert json.loads(run([binary, image, *map(str, case["events"])])) == case["expected"]
    wasm = directory / "app.wasm"
    run([TOOL / "bin/goosew", directory / "client.goose", "--stdlib", TOOL / "stdlib-web",
         "-O2", "--wasm-max-pages", "256", "-o", wasm])
    case.update(source=str(source.relative_to(ROOT)), directory=str(directory),
                sourceSha256=sha(source), nativeSha256=sha(binary), wasmSha256=sha(wasm),
                imageSha256=sha(image))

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

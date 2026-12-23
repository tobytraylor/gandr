#!/usr/bin/env python3
"""Focused native/Wasm bridge proof for nested imported async-view results."""
from pathlib import Path
import json
import os
import shutil
import subprocess
import tempfile
from html.parser import HTMLParser

ROOT = Path(__file__).resolve().parents[1]
SUPPORT = ROOT / "examples/async/capabilities.goose"
TOOL = ROOT / ".tools/goose-to-wasm-v2026.6-10-linux-x64"


def run(*args, cwd=ROOT, check=True, env=None):
    merged = os.environ.copy()
    if env:
        merged.update({str(k): str(v) for k, v in env.items()})
    return subprocess.run([str(v) for v in args], cwd=cwd, env=merged,
                          text=True, capture_output=True, check=check)


with tempfile.TemporaryDirectory(prefix="gandr-nested-view-") as temp:
    temp = Path(temp)
    source = temp / "source"
    out = temp / "out"
    source.mkdir()
    for name in ("NestedResultsView.gsx", "NestedResultsFunctions.gsx", "nested_result_helpers.goose"):
        shutil.copy2(ROOT / "examples/async_imports" / name, source / name)

    compiled = run(ROOT / "scripts/gsxc", source / "NestedResultsView.gsx",
                   "--async-view", "--functions", source / "NestedResultsFunctions.gsx",
                   "--support", SUPPORT, "--support-namespace", "async_support",
                   "--namespace", "nested_imported_view_model", "--out", out, check=False)
    assert compiled.returncode == 0, compiled.stdout + compiled.stderr
    manifest = json.loads((out / "manifest.json").read_text())
    binding_ids = [item["id"] for item in manifest["bindings"] if item["kind"] == "text"]
    assert binding_ids, manifest

    model = next(out.glob("*_model.goose"))
    owner = next(out.glob("*_owner.goose"))
    model_name = model.stem
    owner_name = owner.stem
    state = out / "state.bin"
    ssr = out / "ssr.html"
    probe = out / "native_probe.goose"
    probe.write_text(f'''import std;
import os;
import async_tasks from "{ROOT / "packages/runtime/tasks"}";
import async_tasks.async_values;
namespace av=async_values;
import nested_result_helpers from "{source}";
import {model_name};
import {owner_name};
namespace q=async_tasks;
fn main() {{
    var m={owner_name}::begin(); let work,ok={owner_name}::take_work(m);
    assert(ok && work.kind==q::START);
    assert({owner_name}::complete(m,work.ticket,200,"7"));
    assert(m.status==q::SUCCEEDED);
    assert(m.published.v1.inner.count==7);
    assert(av::view(m.published.v1.inner.label)=="π 🪿");
    var html:u8[>..]=[]; {model_name}::html(html,m.published);
    assert(write_file("{ssr}",html));
    let image:{model_name}::State[1]=[m.published];
    assert(write_file("{state}",to_bytes(image)));
    print("PASS nested imported result native image");
}}
''')
    binary = out / "native_probe"
    built = run(ROOT / "scripts/goose", "build", "--debug", "-o", binary, probe, check=False)
    assert built.returncode == 0, built.stdout + built.stderr
    native = run(binary, check=False)
    assert native.returncode == 0, native.stdout + native.stderr
    assert "PASS nested imported result native image" in native.stdout

    class TextSpans(HTMLParser):
        def __init__(self):
            super().__init__()
            self.values = {}
            self.current = None

        def handle_starttag(self, tag, attrs):
            attrs = dict(attrs)
            if tag == "span" and "data-gs-text" in attrs:
                self.current = attrs["data-gs-text"]

        def handle_data(self, data):
            if self.current is not None:
                self.values[self.current] = self.values.get(self.current, "") + data

        def handle_endtag(self, tag):
            if tag == "span":
                self.current = None

    parsed = TextSpans()
    parsed.feed(ssr.read_text(encoding="utf-8"))
    assert parsed.values == {"0": "7", "1": "π 🪿"}, parsed.values

    wasm = out / "client.wasm"
    wasm_build = run(TOOL / "bin/goosew", out / "client.goose", "--stdlib", TOOL / "stdlib-web",
                     "-O2", "--wasm-max-pages", "256", "-o", wasm, check=False)
    assert wasm_build.returncode == 0, wasm_build.stdout + wasm_build.stderr
    result = run("node", ROOT / "tests/async_nested_imported_view.mjs", env={
        "GANDR_NESTED_IMPORTED_VIEW_OUT": out,
        "GANDR_NESTED_IMPORTED_VIEW_BINDINGS": json.dumps(binding_ids),
        "GANDR_NESTED_IMPORTED_VIEW_INITIAL": json.dumps(parsed.values),
    }, check=False)
    assert result.returncode == 0, result.stdout + result.stderr
    print("PASS nested imported async-view result native/Wasm bridge")

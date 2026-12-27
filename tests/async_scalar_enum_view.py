#!/usr/bin/env python3
"""Native/Wasm proof for direct imported-enum async-view signals."""
from __future__ import annotations

import json
import os
import shutil
import subprocess
import tempfile
from html.parser import HTMLParser
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
SUPPORT = ROOT / "examples/async/capabilities.goose"
TOOL = ROOT / ".tools/goose-to-wasm-v2026.6-10-linux-x64"


def run(*args, cwd=ROOT, check=True, env=None):
    merged = os.environ.copy()
    if env:
        merged.update({str(k): str(v) for k, v in env.items()})
    return subprocess.run([str(value) for value in args], cwd=cwd, env=merged,
                          text=True, capture_output=True, check=check)


def prove(root_name: str) -> None:
    with tempfile.TemporaryDirectory(prefix=f"gandr-scalar-enum-{root_name.lower()}-") as raw:
        temp = Path(raw); source = temp / "source"; out = temp / "out"; source.mkdir()
        for name in ("ScalarEnumView.gsx", "ScalarEnumFunctions.gsx", "enum_modes.goose"):
            shutil.copy2(ROOT / "examples/async_records" / name, source / name)
        if root_name == "Shell":
            view = source / "ScalarEnumView.gsx"
            text = view.read_text(encoding="utf-8").replace("signal mode=", "signal mode: enum_modes::Mode =").replace("signal ready=", "signal ready: enum_modes::Mode =")
            view.write_text(text + "\nfn Shell() { return <App />; }\n", encoding="utf-8")
        compiled = run(ROOT / "scripts/gsxc", source / "ScalarEnumView.gsx", "--async-view",
                       "--functions", source / "ScalarEnumFunctions.gsx", "--support", SUPPORT,
                       "--support-namespace", "async_support", "--namespace",
                       f"scalar_enum_{root_name.lower()}_model", "--root", root_name, "--out", out,
                       check=False)
        assert compiled.returncode == 0, compiled.stdout + compiled.stderr
        manifest = json.loads((out / "manifest.json").read_text())
        bindings = [item["id"] for item in manifest["bindings"] if item["kind"] in ("text", "scalar")]
        assert len(bindings) == 2, manifest["bindings"]
        fields = {field["name"]: index for index, field in enumerate(manifest["fields"])}
        mode_index = fields["mode"]; ready_index = fields["ready"]
        model = next(out.glob("*_model.goose"), next(path for path in out.glob("*.goose") if "_owner" not in path.name and "_tasks" not in path.name and path.name != "client.goose")).stem
        owner = next(out.glob("*_owner.goose")).stem
        tasks = next(out.glob("*_tasks.goose")).stem
        ssr = out / "ssr.html"; state = out / "state.bin"
        probe = out / "native_probe.goose"
        probe.write_text(f'''import std;
import os;
import async_tasks from "{ROOT / "packages/runtime/tasks"}";
import enum_modes from "{source}";
import {model};
import {owner};
import {tasks};
namespace q=async_tasks;
namespace tasks={tasks};
namespace model={model};
fn next_start(m:{owner}::Owner&) -> q::Work {{
    for i in 64 {{ let item,ok={owner}::take_work(m); assert(ok); if item.kind==q::START {{ return item; }} }}
    assert(false); return q::Work{{}};
}}
fn main() {{
    var m={owner}::begin(); let first=next_start(m);
    assert({owner}::complete(m,first.ticket,200,"0"));
    assert(m.has_view && m.status==q::SUCCEEDED && model::valid(m.published));
    assert(m.published.v{mode_index}==enum_modes::Mode.cold && m.published.v{ready_index}==enum_modes::Mode.cold);
    var html:u8[>..]=[]; {model}::html(html,m.published);
    assert(write_file("{ssr}",html));
    let image:{model}::State[1]=[m.published];
    assert(write_file("{state}",to_bytes(image)));
    var broken={owner}::begin(); let bad=next_start(broken);
    assert(tasks::complete(broken.jobs[0].program,bad.ticket,200,"0"));
    broken.jobs[0].program.outcome.value=99; {owner}::service(broken);
    assert(broken.status==q::FAILED && broken.error.kind==q::INVALID && !broken.has_view && broken.dirty==0);
    var retained={owner}::begin(); let initial=next_start(retained);
    assert({owner}::complete(retained,initial.ticket,200,"0"));
    assert(retained.has_view); {owner}::published(retained);
    {owner}::stage(retained,0); {owner}::flush(retained); let replacement=next_start(retained);
    assert(tasks::complete(retained.jobs[0].program,replacement.ticket,200,"7"));
    retained.jobs[0].program.outcome.value=99; {owner}::service(retained);
    assert(retained.status==q::FAILED && retained.error.kind==q::INVALID && retained.has_view && retained.dirty==0 && model::valid(retained.published));
    assert(retained.published.v{mode_index}==enum_modes::Mode.cold && retained.published.v{ready_index}==enum_modes::Mode.cold);
    print("PASS scalar enum native owner validation");
}}
''', encoding="utf-8")
        binary = out / "native_probe"
        built = run(ROOT / "scripts/goose", "build", "--debug", "-o", binary, probe, check=False)
        assert built.returncode == 0, built.stdout + built.stderr
        native = run(binary, check=False)
        assert native.returncode == 0, native.stdout + native.stderr
        assert "PASS scalar enum native owner validation" in native.stdout

        portable = out / "portable_probe.goose"
        portable_source = "\n".join(line for line in probe.read_text().splitlines()
                                      if "write_file(" not in line and "import os;" not in line) + "\n"
        portable.write_text(portable_source.replace("native owner", "Wasm owner"), encoding="utf-8")
        wasm = out / "portable_probe.wasm"
        built = run(TOOL / "bin/goosew", portable, "--stdlib", TOOL / "stdlib-web", "-O2", "-o", wasm, check=False)
        assert built.returncode == 0, built.stdout + built.stderr
        runner = out / "portable_runner.mjs"
        runner.write_text('''import assert from "node:assert/strict";
import {readFileSync} from "node:fs";
import {createGooseImports} from "__RUNTIME__";
import {createMemoryAccess} from "__MEMORY__";
const state={memory:null,memory64:false,reserve:null}; let output="";
const mem=createMemoryAccess(state);
const instance=new WebAssembly.Instance(new WebAssembly.Module(readFileSync(process.env.GANDR_SCALAR_ENUM_OWNER_WASM)),{goose:createGooseImports(mem,{writeStdout:b=>output+=new TextDecoder().decode(b),writeStderr:b=>{throw Error(new TextDecoder().decode(b));}}),env:{}});
state.memory=instance.exports.memory; state.reserve=instance.exports["goose.reserve"]; instance.exports._start();
assert.match(output,/PASS scalar enum Wasm owner validation/); console.log(output.trim());
'''.replace("__RUNTIME__", str(ROOT / "packages/browser/vendor/runtime.js"))
        .replace("__MEMORY__", str(ROOT / "packages/browser/vendor/memory.js")), encoding="utf-8")
        wasm_run = run("node", runner, env={"GANDR_SCALAR_ENUM_OWNER_WASM": wasm}, check=False)
        assert wasm_run.returncode == 0, wasm_run.stdout + wasm_run.stderr

        client = out / "client.wasm"
        built = run(TOOL / "bin/goosew", out / "client.goose", "--stdlib", TOOL / "stdlib-web",
                    "-O2", "--wasm-max-pages", "256", "-o", client, check=False)
        assert built.returncode == 0, built.stdout + built.stderr
        class Spans(HTMLParser):
            def __init__(self): super().__init__(); self.values = {}; self.current = None
            def handle_starttag(self, tag, attrs):
                attrs = dict(attrs)
                if tag == "span" and "data-gs-text" in attrs: self.current = attrs["data-gs-text"]
            def handle_data(self, data):
                if self.current is not None: self.values[self.current] = self.values.get(self.current, "") + data
            def handle_endtag(self, tag):
                if tag == "span": self.current = None
        parsed = Spans(); parsed.feed(ssr.read_text(encoding="utf-8"))
        assert [parsed.values[str(item)] for item in bindings] == ["Mode.cold", "Mode.cold"]
        bridge = run("node", ROOT / "tests/async_scalar_enum_view.mjs", env={
            "GANDR_SCALAR_ENUM_VIEW_OUT": out,
            "GANDR_SCALAR_ENUM_VIEW_BINDINGS": json.dumps(bindings),
            "GANDR_SCALAR_ENUM_VIEW_INITIAL": json.dumps(parsed.values),
        }, check=False)
        assert bridge.returncode == 0, bridge.stdout + bridge.stderr


for root_name in ("App", "Shell"):
    prove(root_name)
print("PASS scalar imported-enum async-view native/Wasm owner and bridge proof")

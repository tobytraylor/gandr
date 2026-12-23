#!/usr/bin/env python3
"""Focused native/Wasm bridge proof for authored enum-record async-view values."""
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


def prove(root_name):
    with tempfile.TemporaryDirectory(prefix=f"gandr-enum-fields-{root_name.lower()}-") as temp:
        temp = Path(temp)
        source = temp / "source"
        out = temp / "out"
        source.mkdir()
        for name in ("EnumFieldsView.gsx", "EnumFieldsFunctions.gsx", "enum_modes.goose"):
            shutil.copy2(ROOT / "examples/async_records" / name, source / name)

        if root_name == "Shell":
            view = source / "EnumFieldsView.gsx"
            view.write_text(view.read_text() + "\nfn Shell() { return <App />; }\n")

        compiled = run(ROOT / "scripts/gsxc", source / "EnumFieldsView.gsx",
                       "--async-view", "--functions", source / "EnumFieldsFunctions.gsx",
                       "--support", SUPPORT, "--support-namespace", "async_support",
                       "--namespace", f"enum_fields_{root_name.lower()}_model", "--root", root_name, "--out", out, check=False)
        assert compiled.returncode == 0, compiled.stdout + compiled.stderr
        manifest = json.loads((out / "manifest.json").read_text())
        binding_ids = [item["id"] for item in manifest["bindings"] if item["kind"] in ("text", "scalar")]
        assert binding_ids, manifest

        model = next(out.glob("*_model.goose"))
        owner = next(out.glob("*_owner.goose"))
        tasks_module = next(out.glob("*_tasks.goose"))
        model_name = model.stem
        owner_name = owner.stem
        tasks_name = tasks_module.stem
        state = out / "state.bin"
        ssr = out / "ssr.html"
        probe = out / "native_probe.goose"
        probe.write_text(f'''import std;
    import os;
    import async_tasks from "{ROOT / "packages/runtime/tasks"}";
    import async_tasks.async_values;
    namespace av=async_values;
    import enum_modes from "{source}";
    import {model_name};
    import {owner_name};
    import {tasks_name};
    namespace q=async_tasks;
    namespace tasks={tasks_name};
    fn main() {{
        var m={owner_name}::begin(); let work,ok={owner_name}::take_work(m);
        assert(ok && work.kind==q::START);
        assert({owner_name}::complete(m,work.ticket,200,"7"));
        assert(m.status==q::SUCCEEDED);
        assert(m.published.v1.mode==enum_modes::Mode.cold);
        assert(m.published.v1.detail.mode==enum_modes::Mode.cold);
        assert(m.published.v1.count==7);
        assert(av::view(m.published.v1.label)=="π 🪿");
        assert(av::view(m.published.v1.detail.label)=="π 🪿");
        var html:u8[>..]=[]; {model_name}::html(html,m.published);
        assert(write_file("{ssr}",html));
        let image:{model_name}::State[1]=[m.published];
        assert(write_file("{state}",to_bytes(image)));
        var broken={owner_name}::begin(); let bad_work,bad_ok={owner_name}::take_work(broken);
        assert(bad_ok && bad_work.kind==q::START);
        assert(tasks::complete(broken.jobs[0].program,bad_work.ticket,200,"7"));
        let bad_value=broken.jobs[0].program.outcome.value;
        broken.jobs[0].program.payloads.objects[bad_value-1].cells[0]=99;
        {owner_name}::service(broken);
        assert(broken.status==q::FAILED && broken.error.kind==q::INVALID);
        assert(!broken.has_view && broken.dirty==0);
        var nested_broken={owner_name}::begin(); let nested_work,nested_ok={owner_name}::take_work(nested_broken);
        assert(nested_ok && nested_work.kind==q::START);
        assert(tasks::complete(nested_broken.jobs[0].program,nested_work.ticket,200,"7"));
        let nested_value=nested_broken.jobs[0].program.outcome.value;
        let detail_handle=nested_broken.jobs[0].program.payloads.objects[nested_value-1].cells[3];
        nested_broken.jobs[0].program.payloads.objects[detail_handle-1].cells[0]=99;
        {owner_name}::service(nested_broken);
        assert(nested_broken.status==q::FAILED && nested_broken.error.kind==q::INVALID);
        assert(!nested_broken.has_view && nested_broken.dirty==0);
        print("PASS enum-field native image");
    }}
    ''')
        binary = out / "native_probe"
        built = run(ROOT / "scripts/goose", "build", "--debug", "-o", binary, probe, check=False)
        assert built.returncode == 0, built.stdout + built.stderr
        native = run(binary, check=False)
        assert native.returncode == 0, native.stdout + native.stderr
        assert "PASS enum-field native image" in native.stdout

        # Execute the same owner/invalid-payload assertions through the portable
        # Wasm runtime.  The native probe writes SSR/state for the bridge below;
        # this conformance copy deliberately removes only those host file writes
        # and the native-only os import.
        portable_probe = out / "portable_probe.goose"
        portable_source = probe.read_text()
        portable_source = portable_source.replace("    import os;\n", "")
        portable_source = "\n".join(
            line for line in portable_source.splitlines()
            if "write_file(" not in line
        ) + "\n"
        portable_source = portable_source.replace("native image", "Wasm image")
        portable_probe.write_text(portable_source)
        portable_wasm = out / "portable_probe.wasm"
        portable_build = run(TOOL / "bin/goosew", portable_probe,
                             "--stdlib", TOOL / "stdlib-web", "-O2",
                             "-o", portable_wasm, check=False)
        assert portable_build.returncode == 0, portable_build.stdout + portable_build.stderr
        runner = out / "portable_runner.mjs"
        runner.write_text('''import assert from "node:assert/strict";
import {readFileSync} from "node:fs";
import {createGooseImports} from "__RUNTIME__";
import {createMemoryAccess} from "__MEMORY__";
const state={memory:null,memory64:false,reserve:null}; let output="";
const mem=createMemoryAccess(state);
const instance=new WebAssembly.Instance(
  new WebAssembly.Module(readFileSync(process.env.GANDR_ENUM_FIELDS_PORTABLE_WASM)),
  {goose:createGooseImports(mem,{writeStdout:b=>output+=new TextDecoder().decode(b),
    writeStderr:b=>{throw Error(new TextDecoder().decode(b));}}),env:{}});
state.memory=instance.exports.memory; state.reserve=instance.exports["goose.reserve"];
instance.exports._start();
assert.match(output,/PASS enum-field Wasm image/);
console.log(output.trim());
'''.replace("__RUNTIME__", str(ROOT / "packages/browser/vendor/runtime.js"))
            .replace("__MEMORY__", str(ROOT / "packages/browser/vendor/memory.js")))
        portable_run = run("node", runner, env={
            "GANDR_ENUM_FIELDS_PORTABLE_WASM": portable_wasm,
        }, check=False)
        assert portable_run.returncode == 0, portable_run.stdout + portable_run.stderr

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
        initial_sequence = [parsed.values[str(item)] for item in binding_ids]
        assert initial_sequence == ["Mode.cold", "7", "π 🪿", "Mode.cold"], initial_sequence

        wasm = out / "client.wasm"
        wasm_build = run(TOOL / "bin/goosew", out / "client.goose", "--stdlib", TOOL / "stdlib-web",
                         "-O2", "--wasm-max-pages", "256", "-o", wasm, check=False)
        assert wasm_build.returncode == 0, wasm_build.stdout + wasm_build.stderr
        result = run("node", ROOT / "tests/async_enum_fields_view.mjs", env={
            "GANDR_ENUM_FIELDS_VIEW_OUT": out,
            "GANDR_ENUM_FIELDS_VIEW_BINDINGS": json.dumps(binding_ids),
            "GANDR_ENUM_FIELDS_VIEW_INITIAL": json.dumps(parsed.values),
            "GANDR_ENUM_FIELDS_VIEW_INITIAL_SEQUENCE": json.dumps(initial_sequence),
        }, check=False)
        assert result.returncode == 0, result.stdout + result.stderr
        print(f"PASS enum-field {root_name} native/Wasm bridge and invalid payload rejection")

for root_name in ("App", "Shell"):
    prove(root_name)

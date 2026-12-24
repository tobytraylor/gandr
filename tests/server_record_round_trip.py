#!/usr/bin/env python3
"""B016 flat-record RPC codecs, payload ownership and optimized client delivery."""
from pathlib import Path
from html.parser import HTMLParser
import hashlib
import json
import os
import subprocess

ROOT = Path(__file__).resolve().parents[1]
OUT = Path(os.environ.get("GANDR_RECORD_ROUND_TRIP_OUT", ROOT / "build/server-record-round-trip")).resolve()
GEN = OUT / "generated"
MODEL = "server_record_round_trip_model"
EXAMPLE = ROOT / "examples/server_records"
TOOL = ROOT / ".tools/goose-to-wasm-v2026.6-10-linux-x64"
# The isolated multi-program probe has a recorded O2 activation-stack limit.
# Delivery is always compiled and executed at normal O2 below.
PROBE_OPT = os.environ.get("GANDR_RECORD_PROBE_OPT", "-O0")
assert PROBE_OPT in ("-O0", "-O2")


def main():
    GEN.mkdir(parents=True, exist_ok=True)
    commands = OUT / "commands"
    commands.mkdir(exist_ok=True)
    command_index = max([int(p.stem) for p in commands.glob("*.log") if p.stem.isdigit()] + [0])

    def run(command):
        nonlocal command_index
        command_index += 1
        result = subprocess.run(list(map(str, command)), cwd=ROOT, text=True, capture_output=True)
        log = commands / f"{command_index:03d}.log"
        log.write_text("argv=" + json.dumps(list(map(str, command))) + f"\nexit={result.returncode}\nstdout={result.stdout}\nstderr={result.stderr}")
        assert result.returncode == 0, f"{log}:\n{result.stdout}\n{result.stderr}"
        return result.stdout

    run([ROOT / "scripts/gsxc", EXAMPLE / "RoundTrip.gsx", "--async-view",
         "--functions", EXAMPLE / "Functions.gsx", "--server-functions", EXAMPLE / "Server.gsx",
         "--support", EXAMPLE / "support.goose", "--namespace", MODEL, "--out", GEN])
    registry = json.loads((GEN / "server-functions.json").read_text())
    manifest = json.loads((GEN / "manifest.json").read_text())
    endpoint = next(f for f in registry["functions"] if f["name"] == "echoProfile")
    profile = next(r for r in registry["records"] if r["name"] == "Profile")
    assert registry["format"] == 5 and endpoint["arguments"] == ["Record_Profile"] and endpoint["result"] == "Record_Profile"
    assert profile["fields"] == [{"name": "count", "type": "i64"}, {"name": "label", "type": "string"}, {"name": "active", "type": "bool"}]
    fields = {f["name"]: f for f in manifest["fields"]}
    event = next(e["id"] for e in manifest["events"] if any(i.get("field") == fields["seed"]["field"] for i in e["instructions"]))
    retry = next(e["id"] for e in manifest["events"] if any(i.get("field") == fields["profile"]["field"] for i in e["instructions"]))
    template = (ROOT / "tests/fixtures/server_record_round_trip_probe.goose.in").read_text()
    for key, value in {"MODEL": MODEL, "TASKS": str(ROOT / "packages/runtime/tasks"), "FUNCTION": endpoint["function"], "RECORD_TYPE": profile["type"]}.items():
        template = template.replace("__" + key + "__", str(value))
    probe = GEN / "round_trip_probe.goose"
    probe.write_text(template)
    oracles = OUT / "oracles"
    oracles.mkdir(exist_ok=True)
    binary = GEN / "round_trip_probe"
    run([ROOT / "scripts/goose", "build", "--debug", "-o", binary, probe])
    native_output = run([binary, oracles])
    (OUT / "native-output.log").write_text(native_output)
    probe_wasm = GEN / "round_trip_probe.wasm"
    run([TOOL / "bin/goosew", probe, "--stdlib", TOOL / "stdlib-web", PROBE_OPT, "--wasm-max-pages", "256", "-o", probe_wasm])
    portable_runner = OUT / "portable.mjs"
    portable_runner.write_text("""import fs from 'node:fs';
import {createGooseImports} from '""" + (ROOT / "packages/browser/vendor/runtime.js").as_uri() + """';
import {createMemoryAccess} from '""" + (ROOT / "packages/browser/vendor/memory.js").as_uri() + """';
const state={memory:null,memory64:false,reserve:null};let output='';
const goose=createGooseImports(createMemoryAccess(state),{writeStdout:b=>output+=new TextDecoder().decode(b),writeStderr:b=>{throw Error(new TextDecoder().decode(b));}});
const env={gs_os_arg_count:()=>0n,gs_os_arg:()=>{throw Error('unexpected portable argument');},gs_os_write_file:()=>{throw Error('unexpected portable file write');}};
const instance=new WebAssembly.Instance(new WebAssembly.Module(fs.readFileSync(process.argv[2])),{goose,env});
state.memory=instance.exports.memory;state.reserve=instance.exports['goose.reserve'];instance.exports._start();process.stdout.write(output);
""")
    assert run(["node", portable_runner, probe_wasm]) == native_output
    ssr = GEN / "ssr_fixture.goose"
    seed_field, profile_field = fields["seed"]["field"], fields["profile"]["field"]
    ssr.write_text(f'''import std; import os;
import {MODEL}; import {MODEL}_owner;
import async_tasks from "{ROOT / 'packages/runtime/tasks'}";
import async_tasks.async_values;
namespace model={MODEL}; namespace owner={MODEL}_owner; namespace q=async_tasks; namespace av=async_values;
fn main() {{
 var m=owner::begin(); assert(m.has_view && m.status==q::SUCCEEDED && model::valid(m.published));
 assert(m.published.{seed_field}==3 && m.published.{profile_field}.count==3 && m.published.{profile_field}.active==0 && av::view(m.published.{profile_field}.label)=="東京");
 var html:u8[>..]=[]; model::html(html,m.published); let a=args(); assert(a.len==3);
 assert(write_file(a[1],to_bytes([m.published])) && write_file(a[2],html));
 print("PASS pure native SSR completes without external work");
}}
''')
    run([ROOT / "scripts/goose", "build", "--debug", "-o", GEN / "ssr_fixture", ssr])
    image, html = GEN / "state.bin", GEN / "initial.html"
    run([GEN / "ssr_fixture", image, html])
    app = GEN / "client.wasm"
    run([TOOL / "bin/goosew", GEN / "client.goose", "--stdlib", TOOL / "stdlib-web", "-O2", "--wasm-max-pages", "256", "-o", app])

    class Texts(HTMLParser):
        def __init__(self):
            super().__init__(); self.active = None; self.values = {}
        def handle_starttag(self, tag, attrs):
            attrs = dict(attrs)
            if "data-gs-text" in attrs:
                self.active = attrs["data-gs-text"]; self.values[self.active] = ""
        def handle_endtag(self, tag):
            if tag == "span": self.active = None
        def handle_data(self, data):
            if self.active is not None: self.values[self.active] += data
    parser = Texts(); parser.feed(html.read_text())
    ids = [str(b["id"]) for b in manifest["bindings"] if b["kind"] == "text"]
    assert set(ids) == set(parser.values) and [parser.values[i] for i in ids] == ["3", "東京", "false"]
    malformed = [{"name": name, "responsePath": str(oracles / f"malformed-{name}.bin")} for name in ["bool", "utf8", "trailing"]]
    meta = json.loads((oracles / "runtime-meta.json").read_text())
    plan = {"appWasm": str(app), "image": str(image), "manifest": str(GEN / "manifest.json"),
            "endpoint": endpoint["url"], "scalarFieldId": fields["seed"]["id"],
            "initialValue": 3, "expectedValue": 4, "eventId": event, "retryEventId": retry,
            "textBindingIds": ids, "initialTexts": parser.values,
            "expectedTexts": dict(zip(ids, ["4", "π 🪿", "true"])),
            "requestBodyPath": str(oracles / "request4.bin"),
            "successResponsePath": str(oracles / "response4.bin"), "malformed": malformed,
            "decodeError": meta["decodeError"]}
    artifact_paths = [app, image, html, GEN / "manifest.json", GEN / "server-functions.json", Path(plan["requestBodyPath"]), Path(plan["successResponsePath"])] + [Path(c["responsePath"]) for c in malformed]
    plan["artifacts"] = {str(p): hashlib.sha256(p.read_bytes()).hexdigest() for p in artifact_paths}
    plan_path = OUT / "plan.json"
    plan_path.write_text(json.dumps(plan, ensure_ascii=False, indent=2) + "\n")
    client_output = run(["node", ROOT / "tests/server_record_round_trip.mjs", plan_path])
    (OUT / "client-output.log").write_text(client_output)
    (OUT / "checks.json").write_text(json.dumps({"native": True, "portableProbe": True,
        "portableProbeOptimization": PROBE_OPT, "deliveryClientOptimization": "-O2", "deliveryClientExecuted": True,
        "profileRequestAndResult": True, "malformedVariants": [c["name"] for c in malformed],
        "fullSuiteRun": False, "browserEngineRun": False, "listenerStarted": False}, indent=2) + "\n")
    print(native_output, end=""); print(client_output, end="")
    print("PASS B016 native/unit probe and actual O2 record RPC client")


if __name__ == "__main__":
    main()

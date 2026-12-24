#!/usr/bin/env python3
"""B014 bounded UTF-8 action-prefix source and native preparation proof."""
from pathlib import Path
import hashlib, json, os, shutil, subprocess

ROOT = Path(__file__).resolve().parents[1]
OUT = Path(os.environ.get("GANDR_ACTION_TEXT_PREFIX_OUT", ROOT / "build/b014-action-text-prefix"))
OUT.mkdir(parents=True, exist_ok=True)
SOURCE = ROOT / "examples/actions/StringProposal.gsx"
SERVER = ROOT / "examples/actions/StringProposalServer.gsx"
FUNCTIONS = ROOT / "examples/actions/StringProposalFunctions.gsx"
BACKEND = ROOT / "examples/actions/StringProposalBackend.goose"

def run(cmd, **kwargs):
    return subprocess.run([str(x) for x in cmd], cwd=ROOT, text=True, **kwargs)

command = [ROOT / "scripts/gsxc", SOURCE, "--root", "App", "--actions",
           "--functions", FUNCTIONS, "--server-functions", SERVER,
           "--support", BACKEND, "--namespace", "string_proposal_model",
           "--out", OUT / "generated"]
result = run(command, capture_output=True)
assert result.returncode == 0, result.stdout + result.stderr
manifest = json.loads((OUT / "generated/manifest.json").read_text())
assert manifest["profile"] == "actions-v1"
fields = {item["name"]: item["field"] for item in manifest["fields"]}
assert {"draft", "proposal", "counter", "confirmed", "attempted"}.issubset(fields)
assert manifest["actions"], manifest
action = manifest["actions"][0]
browser_sources = (OUT / "generated/client.goose").read_text() + (OUT / "generated/string_proposal_model_browser_tasks.goose").read_text()
assert "persistProposal" not in browser_sources and "string_proposal_model_support" not in browser_sources
assert action.get("event") is not None
edit_event = next(e["id"] for e in manifest["events"] if "newer" in json.dumps(e))
events = {"edit": edit_event, "submit": action["event"]}

source_sha = hashlib.sha256(SOURCE.read_bytes()).hexdigest()
(OUT / "manifest-proof.json").write_text(json.dumps({"sourceSha256": source_sha,
    "fields": fields, "action": action, "limits": "bounded UTF-8 prefix only"}, indent=2) + "\n")

events["input"] = next(e["id"] for e in manifest["events"] if any("__gs_event_text" in i.get("code", "") for i in e.get("instructions", [])))
fixture = OUT / "generated/native-conformance.goose"
source = (ROOT / "tests/fixtures/action_text_prefix_native.goose.in").read_text()
replacements = {"__TASKS__": str(ROOT / "packages/runtime/tasks"), "__OUT__": str(OUT.resolve()),
    "__FUNCTION__": str(action["function"]), "__TARGET__": str(action["target"]),
    "__SUBMIT__": str(action["event"]), "__EDIT__": str(events["edit"]), "__INPUT__": str(events["input"])}
for name in ["draft", "proposal", "counter", "confirmed", "attempted"]:
    replacements["__"+name.upper()+"__"] = fields[name]
    replacements["__"+name.upper()+"_ID__"] = fields[name].removeprefix("v")
for key, value in replacements.items(): source = source.replace(key, value)
assert "__OUT__" not in source and "__FUNCTION__" not in source
fixture.write_text(source)
shutil.copy2(OUT / "generated/manifest.json", OUT / "manifest.json")
native = OUT / "native-conformance"
run([ROOT / "scripts/goose", "build", "--debug", "-o", native, fixture], check=True)
native_run = run([native], capture_output=True)
(OUT / "native-output.log").write_text(native_run.stdout + native_run.stderr)
assert native_run.returncode == 0, native_run.stdout + native_run.stderr
assert "256 BYTE PROPOSAL COPIED WITHOUT ALIAS" in native_run.stdout
tool = ROOT / ".tools/goose-to-wasm-v2026.6-10-linux-x64"
run([tool / "bin/goosew", OUT / "generated/client.goose", "--stdlib", tool / "stdlib-web", "-O2", "--wasm-max-pages", "256", "-o", OUT / "client.wasm"], check=True)

if os.environ.get("B014_PREPARE_ONLY") != "1":
    run(["node", ROOT / "tests/action_text_prefix.mjs"], env={**os.environ, "GANDR_ACTION_TEXT_PREFIX_OUT": str(OUT)}, check=True)
(OUT / "qualification.json").write_text(json.dumps({"native": True, "wasmCompiled": True, "browserExecuted": os.environ.get("B014_PREPARE_ONLY") != "1", "fullSuiteRun": False}, indent=2)+"\n")
print("PASS action text-prefix native typed oracles, owned copies, guards and O2 client")

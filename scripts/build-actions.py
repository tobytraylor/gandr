#!/usr/bin/env python3
"""Build the bounded B016 typed server-action example.

The compiler owns action lowering and emits the native/browser owner modules;
this script only supplies the canonical sources and packages the browser Wasm.
"""
from pathlib import Path
import json
import subprocess
from example_profile import capture,finish

ROOT = Path(__file__).resolve().parents[1]
TOOL = ROOT / ".tools/goose-to-wasm-v2026.6-10-linux-x64"
OUT = ROOT / "build/actions"


def build():
    before,plan=capture(ROOT,"server-actions")
    OUT.mkdir(parents=True, exist_ok=True)
    subprocess.run([
        str(ROOT / "scripts/gsxc"), "examples/actions/Component.gsx", "--root", "ActionPreferences",
        "--actions", "--functions", "examples/actions/Functions.gsx",
        "--server-functions", "examples/actions/Server.gsx",
        "--support", "examples/actions/Backend.goose",
        "--namespace", "action_model", "--out", str(OUT),
    ], cwd=ROOT, check=True)
    template = (ROOT / "examples/actions/page.goose.in").read_text()
    template = template.replace("__SERVER_NAMESPACE__", "action_model_page")
    template = template.replace("__MODEL_NAMESPACE__", "action_model")
    template = template.replace("__OWNER_NAMESPACE__", "action_model_owner")
    (OUT / "action_model_page.goose").write_text(template)
    subprocess.run([
        str(TOOL / "bin/goosew"), str(OUT / "client.goose"),
        "--stdlib", str(TOOL / "stdlib-web"), "-O2", "--wasm-max-pages", "256",
        "-o", str(ROOT / "build/public/server-actions.wasm"),
    ], cwd=ROOT, check=True)
    manifest = json.loads((OUT / "manifest.json").read_text())
    (OUT / "source-manifest.json").write_text(json.dumps({
        "profile": "server-actions-v1",
        "entry": "examples/actions/Component.gsx",
        "functions": "examples/actions/Functions.gsx",
        "serverFunctions": "examples/actions/Server.gsx",
        "support": "examples/actions/Backend.goose",
        "namespace": "action_model",
        "manifest": manifest,
    }, indent=2) + "\n")
    finish(ROOT,"server-actions",before,plan)
    return manifest


if __name__ == "__main__":
    print(json.dumps(build(), indent=2))

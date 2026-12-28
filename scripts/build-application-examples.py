#!/usr/bin/env python3
"""Build source-backed application fixtures; Goose owns compilation and verdicts."""
from pathlib import Path
import argparse
import hashlib
import json
import os
import shutil
import subprocess

ROOT = Path(__file__).resolve().parents[1]
TOOL = ROOT / ".tools/goose-to-wasm-v2026.6-10-linux-x64"
PROOFS = {
    "modules": "tests/gsx_modules.py", "i18n-gsx": "scripts/build-i18n-gsx.py",
    "callback-reset": "scripts/build-callback-reset.py",
    "nested-records": "scripts/build-nested-records.py",
    "keyed-checkbox": "tests/keyed_checkbox.py",
    "indexed-draft": "scripts/build-indexed-draft.py",
    "async-checkbox": "tests/async_checkbox.py",
    "async-choice": "scripts/build-async-choice.py",
    "record-callback": "scripts/build-record-callback.py",
    "enum-callback": "scripts/build-enum-callback.py",
    "record-effect": "scripts/build-record-effect.py",
    "imported-record": "scripts/build-imported-record.py",
    "record-arguments": "scripts/build-record-arguments.py",
}

def identity(path):
    path = Path(path)
    return {"path": str(path.relative_to(ROOT)),
            "sha256": hashlib.sha256(path.read_bytes()).hexdigest()}

def plan_bytes(identifier):
    return subprocess.check_output(
        [str(ROOT / "scripts/gsexamples"), "--verification-plan", identifier], cwd=ROOT)

def output_stamp(path):
    if not path.is_file():return None
    stat=path.stat()
    return (stat.st_ino,stat.st_mtime_ns,stat.st_ctime_ns,stat.st_size)

def reuse_client(candidates, before, public):
    # These audited feature builders use the same client.goose and O2/256-page
    # options as this wrapper. Reuse only outputs produced by this proof run;
    # an unchanged file left by an older build is not evidence of a match.
    for path in candidates:
        if output_stamp(path) is None or output_stamp(path)==before[path]:continue
        data=path.read_bytes()
        if data[:8]!=b'\0asm\x01\0\0\0':raise RuntimeError('feature builder produced an invalid client: '+str(path))
        if path!=public:
            temporary=public.with_name(public.name+'.publication-tmp')
            shutil.copyfile(path,temporary);temporary.replace(public)
        print('Reused feature-builder client:',path.relative_to(ROOT))
        return True
    return False

def build(identifier):
    if identifier == "enum-callback":
        subprocess.run(["python3", "extensions/i18n/build.py", "--generate-only"], cwd=ROOT, check=True)
    raw = plan_bytes(identifier); plan = json.loads(raw)
    out = ROOT / plan["out"]; out.mkdir(parents=True, exist_ok=True)
    public = ROOT / plan["publicWasm"]; public.parent.mkdir(parents=True, exist_ok=True)
    clients=list(dict.fromkeys([public,out/'client.wasm']))
    before={path:output_stamp(path) for path in clients}
    command = ["python3", PROOFS[identifier]]; log = out / "native-proof.log"
    environment = {**os.environ, "GANDR_TEST_RESULTS_DIR": "build"}
    with log.open("w") as stream:
        subprocess.run(command, cwd=ROOT, env=environment, check=True,
                       stdout=stream, stderr=subprocess.STDOUT)
    model = out / (plan["namespace"] + ".goose")
    if identifier == "modules":
        subprocess.run([str(ROOT / "scripts/gsxc"), str(ROOT / plan["entry"]),
                        "--root", "App", "--namespace", plan["namespace"], "--out", str(out)],
                       cwd=ROOT, env=environment, check=True)
    if not model.is_file(): raise RuntimeError(f"focused builder did not emit canonical model: {model}")
    metadata = json.loads((out / "manifest.json").read_text())
    imports = "import std;\nimport os;\n"
    for package in metadata.get("goosePackages", []):
        imports += f'import {package["name"]} from {json.dumps(os.path.relpath(package["path"], out))};\n'
    imports += f'import {plan["namespace"]};\nnamespace model={plan["namespace"]};\n'
    if plan.get("functions"):
        imports += (f'import async_tasks from {json.dumps(os.path.relpath(ROOT / "packages/runtime/tasks", out))};\n'
                    f'import {plan["namespace"]}_owner;\nnamespace owner={plan["namespace"]}_owner;\n')
        initialize = """var owner_state=owner::begin(); var turns:i64=0;
    while !owner_state.has_view && turns<256 {
        let work,ok=owner::take_work(owner_state); assert(ok);
        if work.kind==async_tasks::START { assert(owner::complete(owner_state,work.ticket,200,str(work.request.key))); }
        turns++;
    }
    assert(owner_state.has_view && owner_state.status==async_tasks::SUCCEEDED);
    let state=owner_state.published;"""
    else: initialize = "let state=model::initial();"
    fixture = out / "browser_fixture.goose"
    fixture.write_text(imports + """fn main() {
    let argv=args(); assert(argv.len==3);
    """ + initialize + """
    assert(model::valid(state)); let image:model::State[1]=[state];
    assert(write_file(argv[1],to_bytes(image)));
    var html:u8[>..]=[]; model::html(html,state); assert(write_file(argv[2],html));
}
""")
    native = out / "browser-fixture"
    subprocess.run([str(ROOT / "scripts/goose"), "build", "--debug", "-o", str(native), str(fixture)],
                   cwd=ROOT, env=environment, check=True)
    state_path, html_path = out / "browser-state.bin", out / "browser-body.html"
    subprocess.run([str(native), str(state_path), str(html_path)], cwd=ROOT, env=environment, check=True)
    if identifier=='modules' or not reuse_client(clients,before,public):
        subprocess.run([str(TOOL / "bin/goosew"), str(out / "client.goose"), "--stdlib",
                        str(TOOL / "stdlib-web"), "-O2", "--wasm-max-pages", "256", "-o", str(public)],
                       cwd=ROOT, env=environment, check=True)
    if plan_bytes(identifier) != raw: raise RuntimeError(f"profile inputs changed during fixture build: {identifier}")
    (out / "source-inputs.json").write_bytes(raw)
    manifest = {"format": 1, "id": identifier, "planSha256": hashlib.sha256(raw).hexdigest(),
                "source": identity(ROOT / plan["entry"]),
                "nativeProof": {"command": command, "exitCode": 0, "log": identity(log)},
                "initial": {"state": identity(state_path), "html": identity(html_path)},
                "wasm": identity(public), "nativeBinary": identity(native)}
    (out / "browser-fixture.json").write_text(json.dumps(manifest, indent=2) + "\n")
    print(f"PASS {identifier}: actual native proof, completed state and client Wasm")

if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--profile", action="append", choices=PROOFS)
    options = parser.parse_args()
    for identifier in options.profile or PROOFS: build(identifier)

#!/usr/bin/env python3
"""Live stock-host proof for checked resource initialization."""
from pathlib import Path
import json, shutil, socket, subprocess, time, urllib.request

ROOT = Path(__file__).resolve().parents[1]
OUT = ROOT / "build/resource-contract-http"
GEN = OUT / "generated"
FRAME = OUT / "framework"
TOOLS = ROOT / ".tools/goose-v2026.6-linux-x64"
OUT.mkdir(parents=True, exist_ok=True); GEN.mkdir(exist_ok=True)
for stale in GEN.iterdir():
    if stale.is_dir(): shutil.rmtree(stale)
    else: stale.unlink()
source = ROOT / "tests/fixtures/resource-contract/Abandon.gsx"
AUTHOR = OUT / "authoring"; AUTHOR.mkdir(exist_ok=True)
close_mode = OUT / "close-mode"
adapter = (ROOT / "tests/fixtures/resource-contract/http.goose").read_text()
adapter = adapter.replace("fn close(body: i64) -> bool { assert(body == 91); closes++; return close_result; }", f'fn close(body: i64) -> bool {{ assert(body == 91); closes++; var mode:u8[>..]=[]; if read_file("{close_mode}", mode) && mode.len > 0 && mode[0] == 102 {{ return false; }} return close_result; }}')
(AUTHOR / "http.goose").write_text(adapter)
(AUTHOR / "Abandon.gsx").write_text(source.read_text())
source = AUTHOR / "Abandon.gsx"
subprocess.run([str(ROOT / "scripts/gsxc"), str(source), "--out", str(GEN), "--root", "App", "--namespace", "app_model"], cwd=ROOT, check=True)

app = (ROOT / "packages/server/application.goose").read_text()
app = app.replace("import app_model;", 'import app_model from "../generated";')
app = app.replace("import ports;", 'import ports from "./config";')
app = app.replace('import std;\n', 'import std;\nimport http from "../authoring";\n', 1)
needle = '    if clean == "/health" { reply(id, 200, 0, "ok"); return true; }'
replacement = needle
assert needle in app
app = app.replace(needle, replacement, 1)
(FRAME / "config").mkdir(parents=True, exist_ok=True)
(FRAME / "application.goose").write_text(app)
(FRAME / "transport.c").write_bytes((ROOT / "packages/server/transport.c").read_bytes())
shutil.copytree(ROOT / "packages/server/native", FRAME / "native", dirs_exist_ok=True)
shutil.copytree(ROOT / "packages/server/third_party/picohttpparser", FRAME / "third_party/picohttpparser", dirs_exist_ok=True)
(FRAME / "application.build").write_bytes((ROOT / "packages/server/application.build").read_bytes())
(FRAME / "config/ports.goose").write_bytes((ROOT / "build/config/ports.goose").read_bytes())
(FRAME / "LICENSE").write_bytes((ROOT / "LICENSE").read_bytes())
shutil.copytree(ROOT / "packages/server/development", FRAME / "development", dirs_exist_ok=True)
shutil.copy2(ROOT / "packages/browser/solid-bridge.js", OUT / "application-bridge.js")
for name in ("runtime.js", "memory.js", "float.js", "math.js"):
    (OUT / "vendor").mkdir(exist_ok=True); shutil.copy2(ROOT / "packages/browser/vendor" / name, OUT / "vendor" / name)
wasm_tool = ROOT / ".tools/goose-to-wasm-v2026.6-10-linux-x64/bin/goosew"
subprocess.run([str(wasm_tool), str(GEN / "client.goose"), "--stdlib", str(ROOT / ".tools/goose-to-wasm-v2026.6-10-linux-x64/stdlib-web"), "-O2", "--wasm-max-pages", "64", "-o", str(OUT / "app.wasm")], cwd=GEN, check=True)

native = OUT / "native"
cmd = [str(ROOT / "scripts/goose"), "build", "--debug", "--stdlib", str(TOOLS / "stdlib"), "--cc", "gcc", "-o", str(native), str(FRAME / "application.goose")]
log = OUT / "build.log"
with log.open("w") as stream:
    subprocess.run(cmd, cwd=ROOT, stdout=stream, stderr=subprocess.STDOUT, check=True)
port = 5588
proc = subprocess.Popen([str(native), str(port), "128"], cwd=OUT, stdout=subprocess.PIPE, stderr=subprocess.STDOUT, text=True)
try:
    origin = f"http://127.0.0.1:{port}"
    for _ in range(100):
        try:
            with urllib.request.urlopen(origin + "/health", timeout=.2) as response:
                if response.status == 200: break
        except Exception: time.sleep(.05)
    else: raise RuntimeError("host did not become healthy")
    def get(path):
        try:
            with urllib.request.urlopen(origin + path, timeout=2) as response:
                return response.status, response.read()
        except urllib.error.HTTPError as error:
            return error.code, error.read()
    close_mode.write_text("fail")
    health = get("/health"); failed = get("/")
    close_mode.unlink()
    success = get("/"); health_after = get("/health")
    assert health[0] == 200 and health_after[0] == 200, (health, health_after)
    assert failed[0] == 500 and b"resource initialization failed" in failed[1], failed
    assert success[0] == 200 and b"abandoned" in success[1], success
    assert b"solid-state" not in success[1] and b"application-bridge.js" not in success[1], success
    report = {"port": port, "health": health[0], "failure": failed[0], "success": success[0], "healthAfter": health_after[0], "buildLog": str(log)}
    (OUT / "report.json").write_text(json.dumps(report, indent=2) + "\n")
    print("PASS live stock host resource initialization 200/500/health lifecycle")
finally:
    proc.terminate()
    try: proc.wait(timeout=3)
    except subprocess.TimeoutExpired: proc.kill(); proc.wait()

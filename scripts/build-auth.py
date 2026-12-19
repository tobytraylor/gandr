#!/usr/bin/env python3
"""Build the B169 authenticated application action profile."""
from pathlib import Path
import json
import hashlib
import subprocess
from example_profile import capture, finish, output_path

ROOT = Path(__file__).resolve().parents[1]
TOOL = ROOT / ".tools/goose-to-wasm-v2026.6-10-linux-x64"
APP = ROOT / "examples/auth_app"


def build():
    before_raw, plan = capture(ROOT, "auth-application")
    generated = output_path(ROOT, plan, "out")
    out = generated.parent
    out.mkdir(parents=True, exist_ok=True)
    generated.mkdir(parents=True, exist_ok=True)
    subprocess.run([
        str(ROOT / "scripts/gsxc"), str(APP / "AuthApp.gsx"), "--root", "AuthApp",
        "--actions", "--functions", str(APP / "Functions.gsx"),
        "--server-functions", str(APP / "Server.gsx"),
        "--support", str(APP / "Backend.goose"),
        "--namespace", "auth_app", "--out", str(generated),
    ], cwd=ROOT, check=True)
    template = (APP / "page.goose.in").read_text()
    for placeholder, replacement in [
        ("__SERVER_NAMESPACE__", "auth_app_page"),
        ("__MODEL_NAMESPACE__", "auth_app"),
        ("__OWNER_NAMESPACE__", "auth_app_owner"),
    ]:
        template = template.replace(placeholder, replacement)
    page = generated / "auth_app_page.goose"
    page.write_text(template)
    client = generated / "client.goose"
    subprocess.run([
        str(TOOL / "bin/goosew"), str(client), "--stdlib", str(TOOL / "stdlib-web"),
        "-O2", "--wasm-max-pages", "256", "-o", str(ROOT / "build/public/auth-app.wasm"),
    ], cwd=ROOT, check=True)
    manifest = json.loads((generated / "manifest.json").read_text())
    (out / "source-manifest.json").write_text(json.dumps({
        "profile": "authenticated-actions-v1",
        "entry": "examples/auth_app/AuthApp.gsx",
        "route": "/auth-app",
        "manifest": manifest,
        "nativeRoute": "reactor auth adapter",
        "privateTicket": "cookie-only",
    }, indent=2) + "\n")
    paths=set()
    for directory in ['examples/auth_app','extensions/auth','packages/compiler','packages/formatting','packages/runtime/tasks','packages/browser']:
        paths.update(path for path in (ROOT/directory).rglob('*') if path.is_file() and '__pycache__' not in path.parts)
    paths.update(ROOT/path for path in ['scripts/build-auth.py','scripts/gsxc','scripts/goose','scripts/compiler_bootstrap.py','website/host/reactor.goose','website/host/reactor.build','packages/server/transport.c'])
    digest=lambda path:hashlib.sha256(path.read_bytes()).hexdigest()
    (out/'build-manifest.json').write_text(json.dumps({
        'profile':'local-auth-application-v1',
        'sourcesSha256':{str(path.relative_to(ROOT)):digest(path) for path in sorted(paths)},
        'outputsSha256':{str(path.relative_to(ROOT)):digest(path) for path in sorted(generated.glob('*.goose'))}|{'build/public/auth-app.wasm':digest(ROOT/'build/public/auth-app.wasm')},
        'productionHosting':False,'generalAuthContext':False,
    },indent=2)+'\n')
    finish(ROOT, "auth-application", before_raw, plan)
    return manifest


if __name__ == "__main__":
    print(json.dumps(build(), indent=2))

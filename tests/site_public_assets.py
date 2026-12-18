#!/usr/bin/env python3
"""Focused B100 public-assets proof for an external filesystem-site project."""
import hashlib
import json
import os
import shutil
import subprocess
import tempfile
import time
import urllib.request
import urllib.error
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
PROJECT = ROOT / "examples/routing/public-assets"
GANDR = Path(os.environ.get("GANDR_PUBLIC_ASSETS_GANDR", ROOT / "scripts/gandr"))
PORT = 5588


def get(url):
    try:
        with urllib.request.urlopen(url, timeout=5) as response:
            return response.status, response.headers.get_content_type(), response.read()
    except urllib.error.HTTPError as error:
        return error.code, error.headers.get_content_type(), error.read()


def wait_for_health(origin):
    for _ in range(50):
        try:
            if get(origin + "/health")[0] == 200:
                return
        except Exception:
            time.sleep(0.1)
    raise AssertionError("native filesystem-site host did not become healthy")


def main():
    subprocess.run([str(GANDR), "build", str(PROJECT)], cwd=ROOT, check=True)
    output = PROJECT / "build/gandr"
    native = output / "native"
    assert native.is_file()
    proc = subprocess.Popen([str(native), str(PORT)], cwd=output)
    try:
        origin = f"http://127.0.0.1:{PORT}"
        wait_for_health(origin)
        status, mime, body = get(origin + "/hello.txt")
        assert status == 200 and mime == "text/plain" and body == (PROJECT / "public/hello.txt").read_bytes()
        status, mime, body = get(origin + "/assets/icon.svg")
        assert status == 200 and mime == "image/svg+xml" and body == (PROJECT / "public/assets/icon.svg").read_bytes()
        status, mime, body = get(origin + "/data.bin")
        assert status == 200 and mime == "application/octet-stream" and body == b"NUL\0tail\n"
        assert get(origin + "/health")[2] == b"ok"
        assert get(origin + "/missing.txt")[0] == 404
        assert get(origin + "/application-bridge.js")[0] == 200
    finally:
        proc.terminate()
        proc.wait(timeout=5)

    subprocess.run([str(GANDR), "export", str(PROJECT)], cwd=ROOT, check=True)
    export = output / "static"
    assert export.is_dir()
    assert (export / "hello.txt").read_bytes() == (PROJECT / "public/hello.txt").read_bytes()
    assert (export / "assets/icon.svg").read_bytes() == (PROJECT / "public/assets/icon.svg").read_bytes()
    hosting = json.loads((export / "hosting.json").read_text())
    assert hosting["format"] == 2
    assets = {item["path"]: item for item in hosting["assets"]}
    for path in ("/hello.txt", "/assets/icon.svg", "/data.bin"):
        payload = (export / path.lstrip("/")).read_bytes()
        assert assets[path]["bytes"] == len(payload)
        assert assets[path]["sha256"] == hashlib.sha256(payload).hexdigest()
    assert assets["/assets/icon.svg"]["mime"] == "image/svg+xml"
    assert assets["/data.bin"]["mime"] == "application/octet-stream"
    if os.environ.get("GANDR_PUBLIC_ASSETS_TRANSACTIONAL") == "1":
        transactional_rebuild()
    if os.environ.get("GANDR_PUBLIC_ASSETS_INSTALLED_BUNDLE"):
        installed_bundle_proof(Path(os.environ["GANDR_PUBLIC_ASSETS_INSTALLED_BUNDLE"]))
    print("filesystem-site public assets native/export proof passed")


def transactional_rebuild():
    with tempfile.TemporaryDirectory(prefix="gandr-public-assets-transaction-") as temp:
        project = Path(temp) / "site with spaces"
        shutil.copytree(PROJECT, project, ignore=shutil.ignore_patterns("build"))
        subprocess.run([str(GANDR), "build", str(project)], cwd=ROOT, check=True)
        subprocess.run([str(GANDR), "export", str(project)], cwd=ROOT, check=True)
        output = project / "build/gandr"
        old_export = (output / "static/hello.txt").read_bytes()
        proc = subprocess.Popen([str(output / "native"), str(PORT)], cwd=output)
        try:
            wait_for_health(f"http://127.0.0.1:{PORT}")
            assert get(f"http://127.0.0.1:{PORT}/hello.txt")[2] == old_export
            (project / "public/hello.txt").write_bytes(b"new bytes\n")
            (project / "public/index.html").write_bytes(b"collision\n")
            failed = subprocess.run([str(GANDR), "build", str(project)], cwd=ROOT)
            assert failed.returncode != 0
            assert get(f"http://127.0.0.1:{PORT}/hello.txt")[2] == old_export
        finally:
            proc.terminate(); proc.wait(timeout=5)
        assert (output / "static/hello.txt").read_bytes() == old_export
        # Restart the old executable: keeping a process alive alone would hide
        # corruption of its captured files because it already loaded the bytes.
        proc = subprocess.Popen([str(output / "native"), str(PORT)], cwd=output)
        try:
            wait_for_health(f"http://127.0.0.1:{PORT}")
            assert get(f"http://127.0.0.1:{PORT}/hello.txt")[2] == old_export
        finally:
            proc.terminate(); proc.wait(timeout=5)
        (project / "public/index.html").unlink()
        subprocess.run([str(GANDR), "build", str(project)], cwd=ROOT, check=True)
        subprocess.run([str(GANDR), "export", str(project)], cwd=ROOT, check=True)
        assert (output / "static/hello.txt").read_bytes() == b"new bytes\n"


def installed_bundle_proof(bundle):
    with tempfile.TemporaryDirectory(prefix="gandr-public-assets-installed-") as temp:
        project = Path(temp) / "site"
        shutil.copytree(PROJECT, project, ignore=shutil.ignore_patterns("build"))
        minimal_path = Path(temp) / "path"
        minimal_path.mkdir()
        for name in ("bash", "rm", "mkdir", "mktemp", "uname", "dirname", "cat", "gcc", "as", "ld", "sed", "cp", "pkg-config"):
            source = shutil.which(name)
            if source:
                (minimal_path / name).symlink_to(source)
        env = {**os.environ, "PATH": str(minimal_path), "GOOSE_CC": shutil.which("gcc") or "gcc"}
        assert shutil.which("python3", path=env["PATH"]) is None
        assert shutil.which("node", path=env["PATH"]) is None
        for command in ("check", "build", "export"):
            subprocess.run([str(bundle / "gandr"), command, str(project)], cwd=ROOT, env=env, check=True)
        assert (project / "build/gandr/static/data.bin").read_bytes() == b"NUL\0tail\n"
    print("installed public-assets no-Python/Node consumer proof passed")


if __name__ == "__main__":
    main()

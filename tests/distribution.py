#!/usr/bin/env python3
"""Focused integrity checks for the bounded B082 native bundle."""
from __future__ import annotations

import hashlib
import json
import os
import re
import subprocess
import sys
import tempfile
import time
import urllib.error
import urllib.request
from pathlib import Path
import shutil
import socket
from datetime import datetime, timezone


ROOT = Path(__file__).resolve().parents[1]
OUT = ROOT / "build/dist"
PORTS = json.loads((ROOT / "config/ports.json").read_text())


def guard_checks() -> None:
    script = ROOT / "scripts/package-dist.py"
    def rejected(path: Path) -> None:
        result = subprocess.run(["python3", str(script), "--out", str(path)], cwd=ROOT,
                                stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
        assert result.returncode != 0, path

    rejected(ROOT / "build")
    rejected(ROOT / "build/public")
    sentinel_dir = Path(tempfile.mkdtemp(prefix=".distribution-guard-", dir=ROOT / "build"))
    sentinel = sentinel_dir / "sentinel"
    sentinel.write_text("keep")
    try:
        rejected(sentinel_dir)
        assert sentinel.read_text() == "keep"
        link = ROOT / "build/.distribution-guard-link"
        link.symlink_to(sentinel_dir, target_is_directory=True)
        try:
            rejected(link)
            assert sentinel.read_text() == "keep"
        finally:
            link.unlink()
    finally:
        shutil.rmtree(sentinel_dir)


def get(url: str) -> tuple[int, bytes]:
    try:
        with urllib.request.urlopen(url, timeout=2) as response:
            return response.status, response.read()
    except urllib.error.HTTPError as error:
        return error.code, error.read()


def smoke() -> None:
    with tempfile.TemporaryDirectory(prefix="gandr-dist-smoke-") as scratch:
        copied = Path(scratch) / "bundle"
        shutil.copytree(OUT, copied)
        port = PORTS["development"]["alternate"]
        with socket.socket() as probe:
            probe.settimeout(0.5)
            assert probe.connect_ex(("127.0.0.1", port)) != 0, f"test port {port} is already in use"
        process = subprocess.Popen([str(copied / "run"), str(port)], cwd=scratch,
                                   stdout=subprocess.PIPE, stderr=subprocess.PIPE, text=True)
        try:
            base = f"http://127.0.0.1:{port}"
            for _ in range(50):
                if process.poll() is not None:
                    raise AssertionError("relocated bundle exited before health response")
                try:
                    status, body = get(base + "/health")
                    if status == 200 and body == b"ok":
                        break
                except (OSError, urllib.error.URLError):
                    pass
                time.sleep(0.1)
            else:
                raise AssertionError("relocated bundle did not start")
            editor_manifest = json.loads((OUT / "build/vscode-downloads/manifest.json").read_text())
            status, body = get(base + "/downloads/vscode/manifest.json")
            assert status == 200 and json.loads(body) == editor_manifest
            for url, asset in editor_manifest["assets"].items():
                status, body = get(base + url)
                assert status == 200 and hashlib.sha256(body).hexdigest() == asset["sha256"], url
            sdk_manifest = json.loads((OUT / "build/sdk-downloads/manifest.json").read_text())
            for url, asset in sdk_manifest["assets"].items():
                status, body = get(base + url)
                assert status == 200 and len(body) == asset["bytes"], url
                assert hashlib.sha256(body).hexdigest() == asset["sha256"], url
            for path in ("/", "/features", "/examples/todo", "/apps/todo/", "/source"):
                status, body = get(base + path)
                assert status == 200 and body, path
            status, wasm = get(base + "/apps/todo/app.wasm")
            assert status == 200 and wasm == (copied / "build/apps/todo/app.wasm").read_bytes()
            status, logo = get(base + "/logo.png")
            assert status == 200 and logo == (copied / "website/public/logo.png").read_bytes()
            for retired in ["/roadmap/implemented", "/source/backlog", "/_content/features/" + "0" * 64 + ".html"]:
                status, _ = get(base + retired)
                assert status == 404, retired
            assert not (copied / "build/site-capabilities/fragments").exists()
            assert not (copied / "docs/design/burndown.md").exists()
            manifest_bytes = (copied / "manifest.json").read_bytes()
            report = {
                "format": 1,
                "kind": "gandr-native-distribution-smoke",
                "port": port,
                "bundleManifestSha256": hashlib.sha256(manifest_bytes).hexdigest(),
                "reactorSha256": json.loads(manifest_bytes)["sourceSha256"],
                "routes": ["/health", "/", "/features", "/examples/todo", "/apps/todo/", "/source"],
                "checks": ["relocated-process", "health", "landing", "features", "todo", "source",
                           "wasm-byte-identity", "logo-byte-identity", "private-backlog-excluded", "retired-routes-404",
                           "editor-manifest", "editor-download-byte-identity", "sdk-download-byte-identity"],
                "recordedAt": datetime.now(timezone.utc).isoformat(),
            }
            report_directory = ROOT / os.environ.get("GANDR_TEST_RESULTS_DIR", "build/distribution-checks")
            report_directory.mkdir(parents=True, exist_ok=True)
            (report_directory / "distribution-checks.json").write_text(json.dumps(report, indent=2) + "\n")
        finally:
            process.terminate()
            try:
                process.wait(timeout=3)
            except subprocess.TimeoutExpired:
                process.kill()
                process.wait()


def main() -> None:
    smoke_requested = "--smoke" in sys.argv[1:]
    guard_checks()
    subprocess.run(["python3", str(ROOT / "scripts/package-dist.py")], cwd=ROOT, check=True)
    manifest = json.loads((OUT / "manifest.json").read_text())
    assert manifest["format"] == 1
    assert manifest["launch"].startswith("./run")
    assert (OUT / "run").stat().st_mode & 0o111
    for relative, expected in manifest["files"].items():
        path = OUT / relative
        assert path.is_file(), relative
        digest = hashlib.sha256(path.read_bytes()).hexdigest()
        assert digest == expected, relative
    for relative in ("docs/design/error-boundary-review.md",
                     "build/auth-app/generated/server-functions.json",
                     "build/stream_output/client.wasm",
                     "build/async-core-batch/loading/client.wasm",
                     "examples/async/reveal.css"):
        assert relative in manifest["files"], relative
    downloads = json.loads((OUT / "build/sdk-downloads/manifest.json").read_text())
    for asset in downloads["assets"].values():
        assert manifest["files"][asset["file"]] == asset["sha256"]
        assert (OUT / asset["file"]).stat().st_size == asset["bytes"]
    for directory in ("sample-downloads", "dashboard-downloads", "filesystem-site-downloads"):
        name = "build/" + directory + "/manifest.json"
        download = json.loads((OUT / name).read_text())
        assert name in manifest["files"]
        assert download["archive"] in manifest["files"]
    # A bundle must not accidentally record an absolute checkout path in its
    # file inventory; it is intended to be copied to another directory.
    assert all(not Path(name).is_absolute() for name in manifest["files"])
    print(f"distribution integrity passed ({len(manifest['files'])} files)")
    if smoke_requested:
        smoke()
        print(f"distribution relocation smoke passed on port {PORTS['development']['alternate']}")


if __name__ == "__main__":
    main()

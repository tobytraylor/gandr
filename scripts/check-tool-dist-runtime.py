#!/usr/bin/env python3
"""Focused installed-bundle proof; contributor-side orchestration only.

The consumer bundle itself remains Goose/native. This checks that an installed
launcher works from an unrelated working directory, performs real GSX/Goose
validation, and starts the native preview with project-relative assets.
"""
from __future__ import annotations

import argparse
import os
import subprocess
import tempfile
import time
from pathlib import Path
from urllib.request import urlopen
from urllib.error import HTTPError


def main() -> None:
    parser = argparse.ArgumentParser()
    parser.add_argument("bundle", type=Path, nargs="?", default=Path("build/tool-dist"))
    parser.add_argument("--skip-dev", action="store_true")
    parser.add_argument("--browser", action="store_true", help="run contributor Chromium/Firefox CSS replacement checks")
    args = parser.parse_args()
    bundle = args.bundle.resolve() / "gandr"
    with tempfile.TemporaryDirectory(prefix="gandr-tool-dist-proof-") as temporary:
        root = Path(temporary) / "project with spaces"
        subprocess.run([str(bundle), "new", str(root)], check=True, cwd="/tmp")
        (root / "app.css").write_text("body { font-family: sans-serif; }\n")
        subprocess.run([str(bundle), "check", str(root)], check=True, cwd="/tmp")
        source = root / "src/App.gsx"
        original = source.read_text()
        source.write_text(original.replace("fn App() {", "fn App() {\n    invalid syntax;"))
        invalid = subprocess.run([str(bundle), "check", str(root)], cwd="/tmp",
                                 stdout=subprocess.PIPE, stderr=subprocess.PIPE)
        if invalid.returncode == 0:
            raise SystemExit("invalid GSX unexpectedly passed installed check")
        source.write_text(original)
        if not args.skip_dev:
            process = subprocess.Popen([str(bundle), "dev", str(root)], cwd="/tmp",
                                   stdout=subprocess.PIPE, stderr=subprocess.STDOUT,
                                   text=True)
            try:
                deadline = time.time() + 30
                response = None
                while time.time() < deadline:
                    try:
                        response = urlopen("http://127.0.0.1:5590/", timeout=1).read().decode()
                        health = urlopen("http://127.0.0.1:5590/health", timeout=1).read().decode()
                        if health != "ok":
                            raise SystemExit("unexpected health response")
                        break
                    except Exception:
                        time.sleep(0.5)
                if response is None or "<button" not in response:
                    raise SystemExit("installed dev server did not serve the counter page")
                if args.browser:
                    repository=Path(__file__).resolve().parents[1]
                    subprocess.run(["node", "tests/dev_css.mjs"], cwd=repository, check=True,
                                   env={**os.environ,"GANDR_DEV_CSS":str(root/"app.css")})
            finally:
                process.terminate()
                process.wait(timeout=10)
            print("PASS installed dev server from unrelated cwd, health, and counter HTML")

        # A normal build must omit the dev bridge and keep its CSS snapshot.
        build_environment = os.environ.copy()
        build_environment.pop("GANDR_DEV_MODE", None)
        build_environment.pop("GANDR_DEV_CSS", None)
        subprocess.run([str(bundle), "build", str(root)], check=True, cwd="/tmp", env=build_environment)
        output = root / "build/gandr"
        # Keep the assertion tied to the staged output, not a previous cache.
        if (output / "dev-css.js").is_symlink():
            raise SystemExit("normal build produced symlinked dev-css.js")
        if (output / "dev-css.js").exists():
            raise SystemExit(f"normal build leaked dev-css.js: {output / 'dev-css.js'}")
        environment = os.environ.copy()
        environment.pop("GANDR_DEV_MODE", None)
        environment.pop("GANDR_DEV_CSS", None)
        process = subprocess.Popen([str(output / "native"), "5590"], cwd=output,
                                   env=environment, stdout=subprocess.PIPE,
                                   stderr=subprocess.STDOUT, text=True)
        try:
            deadline = time.time() + 20
            page = None
            while time.time() < deadline:
                if process.poll() is not None:
                    raise RuntimeError("dev server exited: "+process.stdout.read())
                try:
                    page = urlopen("http://127.0.0.1:5590/", timeout=1).read().decode()
                    break
                except Exception:
                    time.sleep(0.5)
            if page is None or '<script type="module" src="/dev-css.js"></script>' in page:
                raise SystemExit("normal build exposed dev CSS bridge")
            if urlopen("http://127.0.0.1:5590/app.css", timeout=2).read() != (root / "app.css").read_bytes():
                raise SystemExit("normal build served unexpected CSS")
            snapshot=(root/"app.css").read_bytes()
            (root/"app.css").write_bytes(snapshot+b"\nbody{color:rgb(1,2,3)}\n")
            if urlopen("http://127.0.0.1:5590/app.css",timeout=2).read()!=snapshot:
                raise SystemExit("normal server reread development CSS source")
            for path in ("/dev-css.js", "/__gandr_dev/revision", "/__gandr_dev/css"):
                try:
                    urlopen(f"http://127.0.0.1:5590{path}", timeout=2)
                except HTTPError as error:
                    if error.code == 404:
                        continue
                    raise
                raise SystemExit(f"normal build unexpectedly served {path}")
        finally:
            process.terminate()
            process.wait(timeout=10)
        print("PASS normal bundle excludes dev CSS bridge and serves ordinary CSS")


if __name__ == "__main__":
    main()

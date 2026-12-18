#!/usr/bin/env python3
"""Compare offline export HTML with native SSR for the filesystem-site sample."""
import os
import subprocess
import tempfile
import time
import shutil
from pathlib import Path
from urllib.request import urlopen

ROOT = Path(__file__).resolve().parents[1]
with tempfile.TemporaryDirectory(prefix="gandr-export-", dir="/tmp") as temp:
    temp_root=Path(temp);project=temp_root/"filesystem-site";shutil.copytree(ROOT/"examples/apps/filesystem-site",project,ignore=shutil.ignore_patterns("build"))
    subprocess.run([str(ROOT/"scripts/gandr"),"build",str(project)],cwd=ROOT,check=True)
    cwd=project/"build/gandr";host=Path(os.environ.get("GANDR_SITE_HOST",cwd/"native"))
    export = temp_root / "static"
    subprocess.run([str(host), "--export", str(export)], cwd=cwd, check=True)
    occupied = subprocess.run([str(host), "--export", str(export)], cwd=cwd, capture_output=True, text=True)
    assert occupied.returncode != 0 and "already exists" in (occupied.stdout + occupied.stderr)
    proc = subprocess.Popen([str(host), "5590", "128"], cwd=cwd)
    try:
        for _ in range(50):
            try:
                urlopen("http://127.0.0.1:5590/health", timeout=0.2).read()
                break
            except Exception:
                time.sleep(0.1)
        for route in ("/", "/about", "/blog", "/counter", "/learn", "/learn/counter", "/learn/article"):
            native_path = route + ("" if route == "/" else "/")
            if route == "/":
                native_path = "/"
                static_path = export / "index.html"
            else:
                static_path = export / route.strip("/") / "index.html"
            native = urlopen("http://127.0.0.1:5590" + native_path).read().decode()
            exported = static_path.read_text()
            assert native == exported, route
    finally:
        proc.terminate(); proc.wait(timeout=5)
print("filesystem-site native/export HTML comparison passed")

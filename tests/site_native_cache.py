#!/usr/bin/env python3
"""Focused B291 proof: filesystem-site native host reuse and invalidation."""
from pathlib import Path
import json
import os
import shutil
import subprocess
import tempfile

ROOT = Path(__file__).resolve().parents[1]

with tempfile.TemporaryDirectory(prefix="gandr-site-native-cache-", dir=ROOT / "build") as temporary:
    project = Path(temporary) / "site"
    shutil.copytree(ROOT / "examples/apps/filesystem-site", project, ignore=shutil.ignore_patterns("build", "__pycache__"))
    env = os.environ.copy()
    env["GANDR_SOURCE_ROOT"] = str(project)

    def build():
        return subprocess.run(
            [str(ROOT / "scripts/gandr"), "build", str(project)],
            cwd=ROOT, env=env, text=True, capture_output=True,
        )

    first = build()
    assert first.returncode == 0, first.stderr
    out = project / "build/gandr"
    assert (out / "native").is_file()
    assert (out / "framework/native/compression.h").is_file()
    assert (out / "framework/native/http_policy.goose").is_file()
    assert 'import http_policy from "./framework/native";' in (out / "site_application.goose").read_text()
    assert '"framework/transport.c"' in (out / "site_application.build").read_text()
    first_report = json.loads((out / "build-report.json").read_text())
    assert first_report["native"] == "native", first_report
    assert first_report["nativeHost"] == "built", first_report
    assert first_report["reason"] in {"no-cache-marker", "missing-output"}, first_report

    second = build()
    assert second.returncode == 0, second.stderr
    second_report = json.loads((out / "build-report.json").read_text())
    assert second_report["native"] == "native", second_report
    assert second_report["nativeHost"] == "reused", second_report
    assert second_report["reason"] == "cache-hit", second_report

    route = project / "routes/index.gsx"
    route.write_text(route.read_text().replace("Home", "Changed home"))
    changed = build()
    assert changed.returncode == 0, changed.stderr
    changed_report = json.loads((out / "build-report.json").read_text())
    assert changed_report["nativeHost"] == "built", changed_report
    assert changed_report["reason"] == "inputs-changed", changed_report

    native = out / "native"
    native.write_bytes(native.read_bytes() + b"corrupt")
    corrupted = build()
    assert corrupted.returncode == 0, corrupted.stderr
    corrupted_report = json.loads((out / "build-report.json").read_text())
    assert corrupted_report["nativeHost"] == "built", corrupted_report
    assert corrupted_report["reason"] == "output-changed", corrupted_report

    real_cc = shutil.which("gcc") or shutil.which("cc")
    assert real_cc, "a C compiler is required for the native cache proof"
    wrapper = Path(temporary) / "cc-wrapper"
    wrapper.write_text(f"#!/bin/sh\nexec {real_cc} \"$@\"\n")
    wrapper.chmod(0o755)
    env["GOOSE_CC"] = str(wrapper)
    flagged = build()
    assert flagged.returncode == 0, flagged.stderr
    flagged_report = json.loads((out / "build-report.json").read_text())
    assert flagged_report["nativeHost"] == "built", flagged_report
    assert flagged_report["reason"] == "inputs-changed", flagged_report

    marker = out / "cache/site-native"
    old_marker = marker.read_bytes()
    old_native = native.read_bytes()
    fail_cc = Path(temporary) / "fail-cc"
    fail_cc.write_text("#!/bin/sh\nexit 42\n")
    fail_cc.chmod(0o755)
    env["GOOSE_CC"] = str(fail_cc)
    route.write_text(route.read_text().replace("Changed home", "Failed link"))
    failed = build()
    assert failed.returncode != 0
    assert marker.read_bytes() == old_marker
    assert native.read_bytes() == old_native

print("PASS filesystem-site native host cache reuse and invalidation")

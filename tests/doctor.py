#!/usr/bin/env python3
"""Checks the Goose-written doctor without touching real toolchain inputs."""
from pathlib import Path
import os
import subprocess

ROOT = Path(__file__).resolve().parents[1]
DOCTOR = ROOT / "build/gandr"

def run(args, env=None):
    return subprocess.run([str(DOCTOR), *args], cwd=ROOT, env=env, text=True, capture_output=True)

def main():
    subprocess.run([str(ROOT / "scripts/gandr"), "--help"], cwd=ROOT, check=True, stdout=subprocess.DEVNULL)
    help_result = run(["--help"])
    assert help_result.returncode == 0 and "gandr doctor" in help_result.stdout
    version_result = subprocess.run([str(ROOT / "scripts/gandr"), "--version"], cwd=ROOT, text=True, capture_output=True)
    assert version_result.returncode == 0 and "Goose: v2026.6" in version_result.stdout
    real = subprocess.run([str(ROOT / "scripts/gandr"), "doctor"], cwd=ROOT, text=True, capture_output=True)
    assert real.returncode == 0 and "PASS platform: Linux x86_64" in real.stdout
    good = os.environ.copy()
    good.update({"GANDR_DOCTOR_OS": "Linux", "GANDR_DOCTOR_ARCH": "x86_64", "GANDR_DOCTOR_PLATFORM": "Linux x86_64", "GANDR_DOCTOR_GOOSE": "goose v2026.6", "GANDR_DOCTOR_WASM": "goose-to-wasm v2026.6-10", "GANDR_DOCTOR_GOOSE_EXPECTED": "v2026.6", "GANDR_DOCTOR_WASM_EXPECTED": "v2026.6-10", "GANDR_DOCTOR_CC": "/fake/gcc", "GANDR_DOCTOR_PKG_CONFIG": "/fake/pkg-config", "GANDR_DOCTOR_LIBUV": "1.48.0", "GANDR_DOCTOR_PYTHON": "/fake/python3", "GANDR_DOCTOR_NODE": "missing", "GANDR_DOCTOR_PLAYWRIGHT_PACKAGE": "missing", "GANDR_DOCTOR_PLAYWRIGHT_BROWSERS": "missing"})
    assert run(["doctor"], good).returncode == 0
    wrong_version = dict(good, GANDR_DOCTOR_GOOSE="goose v0.1")
    assert run(["doctor"], wrong_version).returncode == 1 and "expected v2026.6" in run(["doctor"], wrong_version).stdout
    for invalid in ["goose v2026.60", "error: expected goose v2026.6", "goose v2026.6-rc1", "failed to execute Goose compiler"]:
        assert run(["doctor"], dict(good, GANDR_DOCTOR_GOOSE=invalid)).returncode == 1, invalid
    unsupported = dict(good, GANDR_DOCTOR_OS="Darwin", GANDR_DOCTOR_ARCH="arm64", GANDR_DOCTOR_PLATFORM="Darwin arm64")
    assert run(["doctor"], unsupported).returncode == 1
    env = os.environ.copy()
    for name in ("GANDR_DOCTOR_OS", "GANDR_DOCTOR_ARCH", "GANDR_DOCTOR_PLATFORM", "GANDR_DOCTOR_GOOSE", "GANDR_DOCTOR_WASM", "GANDR_DOCTOR_GOOSE_EXPECTED", "GANDR_DOCTOR_WASM_EXPECTED", "GANDR_DOCTOR_CC", "GANDR_DOCTOR_PKG_CONFIG", "GANDR_DOCTOR_LIBUV", "GANDR_DOCTOR_PYTHON", "GANDR_DOCTOR_NODE", "GANDR_DOCTOR_PLAYWRIGHT_PACKAGE", "GANDR_DOCTOR_PLAYWRIGHT_BROWSERS"):
        env[name] = "missing"
    missing = run(["doctor"], env)
    assert missing.returncode == 1 and "FAIL C compiler: missing" in missing.stdout and "OPTIONAL Node.js: missing" in missing.stdout
    bad = run(["not-a-command"])
    assert bad.returncode == 2 and "unknown command" in bad.stderr
    assert run(["doctor", "extra"]).returncode == 2
    assert run(["--help", "extra"]).returncode == 2
    assert run(["--version", "extra"]).returncode == 2
    print("doctor checks passed")

if __name__ == "__main__":
    main()

#!/usr/bin/env python3
"""Focused internal libuv wake adapter proof; not production server integration."""
from pathlib import Path
import subprocess

ROOT = Path(__file__).resolve().parents[1]
OUT = ROOT / "build" / "stream-native-wake"
OUT.mkdir(parents=True, exist_ok=True)
native = OUT / "native"
subprocess.run([
    str(ROOT / "scripts/goose"), "build", "--debug", "-o", str(native),
    str(ROOT / "tests/stream_native_wake.goose")
], cwd=ROOT, check=True)
run = subprocess.run([str(native)], cwd=ROOT, capture_output=True, text=True)
assert run.returncode == 0, run.stderr
assert "PASS native stream wake adapter" in run.stdout
print("PASS native libuv stream wake adapter")

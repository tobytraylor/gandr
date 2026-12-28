"""Focused B264 native/Wasm checkbox async-view proof."""
from pathlib import Path
import subprocess

ROOT=Path(__file__).resolve().parents[1]
subprocess.run(["python3",str(ROOT/"scripts/build-async-checkbox.py")],cwd=ROOT,check=True)
assert (ROOT/'build/async_checkbox/client.wasm').read_bytes()==(ROOT/'build/public/async-checkbox.wasm').read_bytes()
subprocess.run(["node",str(ROOT/"tests/async_checkbox.mjs")],cwd=ROOT,check=True)
print("B264 async checkbox checks passed")

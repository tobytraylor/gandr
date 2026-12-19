#!/usr/bin/env python3
"""Build the bounded async select/string-signal proof (B274)."""
from pathlib import Path
import subprocess
import shutil

root = Path(__file__).resolve().parents[1]
out = root / "build/async_choice"
tool = root / ".tools/goose-to-wasm-v2026.6-10-linux-x64"
out.mkdir(parents=True, exist_ok=True)

subprocess.run([
    str(root / "scripts/gsxc"), "examples/async_choice/Choice.gsx",
    "--async-view", "--functions", "examples/async_choice/Functions.gsx",
    "--support", "examples/async_choice/capabilities.goose",
    "--support-namespace", "async_choice_support",
    "--namespace", "async_choice_model", "--out", str(out),
], cwd=root, check=True)
(out / "conformance.goose").write_bytes(
    (root / "examples/async_choice/conformance.goose").read_bytes())
(out / "async_choice_server.goose").write_bytes((root / "examples/async_choice/server.goose").read_bytes())

subprocess.run([
    str(root / "scripts/goose"), "build", "--debug", "-o",
    str(out / "conformance"), str(out / "conformance.goose"),
], cwd=root, check=True)
subprocess.run([str(out / "conformance")], cwd=root, check=True)
subprocess.run([
    str(tool / "bin/goosew"), str(out / "conformance.goose"),
    "--stdlib", str(tool / "stdlib-web"), "-O2", "--wasm-max-pages", "256",
    "-o", str(out / "conformance.wasm"),
], cwd=root, check=True)
subprocess.run([
    str(tool / "bin/goosew"), str(out / "client.goose"),
    "--stdlib", str(tool / "stdlib-web"), "-O2", "--wasm-max-pages", "256",
    "-o", str(out / "client.wasm"),
], cwd=root, check=True)
public = root / "build/public"
public.mkdir(parents=True, exist_ok=True)
shutil.copyfile(out / "client.wasm", public / "async-choice.wasm")
subprocess.run(["node", "tests/async_choice.mjs"], cwd=root, check=True)
print("Built async-choice native and Wasm conformance artifacts")

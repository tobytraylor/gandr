#!/usr/bin/env python3
"""Focused native proof for the standalone Goose prompts package."""
from pathlib import Path
import subprocess
import os
import select
import time

ROOT = Path(__file__).resolve().parents[1]
GOOSE = ROOT / ".tools/goose-v2026.5-linux-x64/goose"
STDLIB = ROOT / ".tools/goose-v2026.5-linux-x64/stdlib"
OUT = ROOT / "build/scaffold-extensions/prompts"


def build(name):
    source = ROOT / "extensions/prompts/examples" / f"{name}.goose"
    binary = OUT / name.lower()
    env = os.environ.copy()
    env["GOOSE_HOME"] = str(OUT / "goose-home")
    subprocess.run([
        str(GOOSE), "build", "--debug", "--stdlib", str(STDLIB),
        "-o", str(binary), str(source)
    ], cwd=ROOT, check=True, capture_output=True, text=True, env=env)
    return binary


def main():
    OUT.mkdir(parents=True, exist_ok=True)
    env = os.environ.copy()
    env["GOOSE_HOME"] = str(OUT / "goose-home")
    basic = build("Basic")
    basic_output = subprocess.check_output([str(basic)], cwd=ROOT, text=True, env=env)
    assert "Name: Ada" in basic_output
    assert "Activations" not in basic_output
    assert "wasm" in basic_output
    conformance = build("Conformance")
    assert subprocess.check_output([str(conformance)], cwd=ROOT, text=True, env=env).strip() == "prompt conformance passed"
    native = build("Native")
    process = subprocess.Popen([str(native)], cwd=ROOT, stdin=subprocess.PIPE,
                               stdout=subprocess.PIPE, stderr=subprocess.PIPE,
                               text=True, bufsize=1, env=env)
    def wait_for(token):
        data = ""
        deadline = time.time() + 3
        while token not in data and time.time() < deadline:
            ready, _, _ = select.select([process.stdout], [], [], 0.1)
            if ready:
                data += os.read(process.stdout.fileno(), 4096).decode()
        assert token in data, (token, data)
        return data
    wait_for("Name:")
    process.stdin.write("Ada\n"); process.stdin.flush()
    wait_for("Continue?")
    process.stdin.write("y\n"); process.stdin.flush()
    wait_for("Target:")
    process.stdin.write("2\n"); process.stdin.flush()
    output, error = process.communicate(timeout=3)
    assert not error and "accepted name=Ada confirmed=true target=wasm" in output
    eof = build("NativeEof")
    eof_output = subprocess.check_output([str(eof)], cwd=ROOT, input="", text=True, env=env)
    assert eof_output.strip() == "Name: native eof passed"
    io_error = build("NativeIoError")
    # A closed descriptor exercises the adapter's ferror path, distinct from
    # clean EOF on an open pipe with no bytes.
    io_error_output = subprocess.run(
        [str(io_error)], cwd=ROOT, text=True, capture_output=True, env=env,
        preexec_fn=lambda: os.close(0), check=True,
    )
    assert io_error_output.stdout.strip() == "Name: native io error passed"
    print("prompts checks passed")


if __name__ == "__main__":
    main()

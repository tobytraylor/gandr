#!/usr/bin/env python3
"""Focused native/Wasm and sanitizer checks for the B052 owned-failure slice."""
from pathlib import Path
import os
import shutil
import subprocess
import sys

ROOT = Path(__file__).resolve().parents[1]
OUT = ROOT / "build/failure_scopes"
TOOL = ROOT / ".tools/goose-to-wasm-v2026.6-10-linux-x64"


def source() -> Path:
    text = (ROOT / "tests/fixtures/failures/conformance.goose").read_text()
    text = text.replace("__TASK_ROOT__", "../../packages/runtime/tasks")
    target = OUT / "conformance.goose"
    target.write_text(text)
    return target


def build_native(fixture: Path, output: Path, cc: str | None = None) -> None:
    cmd = [str(ROOT / "scripts/goose"), "build", "--debug"]
    if cc:
        cmd += ["--standalone", "--cc", cc]
    cmd += ["-o", str(output), str(fixture)]
    subprocess.run(cmd, cwd=ROOT, check=True)


def run_native(binary: Path, label: str, env=None) -> str:
    result = subprocess.run([str(binary)], cwd=ROOT, text=True, capture_output=True, env=env)
    if result.returncode != 0:
        raise AssertionError(f"{label} failed ({result.returncode})\n{result.stdout}\n{result.stderr}")
    if result.stderr:
        raise AssertionError(f"{label} wrote stderr: {result.stderr}")
    return result.stdout


def main() -> None:
    OUT.mkdir(parents=True, exist_ok=True)
    fixture = source()
    native = OUT / "conformance"
    build_native(fixture, native)
    expected = run_native(native, "native")
    cases = sum(line.startswith("PASS ") for line in expected.splitlines())
    if cases < 16:
        raise AssertionError(f"expected at least 16 distinct PASS-labelled cases, got {cases}")
    (OUT / "native-output.txt").write_text(expected)

    wasm = OUT / "conformance.wasm"
    subprocess.run([
        str(TOOL / "bin/goosew"), str(fixture), "--stdlib", str(TOOL / "stdlib-web"),
        "-O2", "--wasm-max-pages", "1024", "-o", str(wasm),
    ], cwd=ROOT, check=True)

    if "--sanitize" in sys.argv:
        gcc = shutil.which("gcc")
        if not gcc:
            raise RuntimeError("gcc is required for the sanitizer profile")
        wrapper = OUT / "cc-sanitize"
        wrapper.write_text(f"#!/bin/sh\nexec {gcc} -fsanitize=address,undefined -fno-omit-frame-pointer \"$@\"\n")
        wrapper.chmod(0o755)
        sanitized = OUT / "conformance-asan"
        build_native(fixture, sanitized, str(wrapper))
        env = dict(os.environ, ASAN_OPTIONS="detect_leaks=0:halt_on_error=1", UBSAN_OPTIONS="halt_on_error=1:print_stacktrace=1")
        actual = run_native(sanitized, "native ASan/UBSan", env)
        if actual != expected:
            raise AssertionError("sanitized output differed from native output")
        (OUT / "sanitizer-output.txt").write_text(actual)

    # The browser runner compares this Wasm artifact with native output through
    # the same stdout import used by the other task suites.
    report = f'{{"native":true,"wasm":"conformance.wasm","sanitized":{str("--sanitize" in sys.argv).lower()},"cases":{cases},"fullSuiteRun":false}}\n'
    (OUT / "report.json").write_text(report)
    print(f"{cases} B052 owned-failure native cases passed" + (" with ASan/UBSan" if "--sanitize" in sys.argv else ""))


if __name__ == "__main__":
    main()

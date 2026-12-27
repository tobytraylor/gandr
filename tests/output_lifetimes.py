"""Focused native/Wasm check for the output lifetime runtime.

This intentionally owns one stable build directory and does not start a site,
browser, or write results metadata.  The conformance program is the oracle;
the shared parity helper verifies the executed Wasm stdout.
"""

from pathlib import Path
import subprocess


ROOT = Path(__file__).resolve().parents[1]
OUT = ROOT / "build" / "output-lifetimes"
TOOL = ROOT / ".tools" / "goose-to-wasm-v2026.6-10-linux-x64"
SOURCE = ROOT / "packages" / "runtime" / "output" / "conformance.goose"


def run(command):
    return subprocess.run(command, cwd=ROOT, check=True)


def main():
    OUT.mkdir(parents=True, exist_ok=True)
    native = OUT / "conformance"
    wasm = OUT / "conformance.wasm"
    stdout = OUT / "native.txt"

    run([ROOT / "scripts" / "goose", "build", "--debug", "-o", native, SOURCE])
    with stdout.open("w", encoding="utf-8") as stream:
        subprocess.run([native], cwd=ROOT, check=True, stdout=stream)
    run([
        TOOL / "bin" / "goosew", SOURCE,
        "--stdlib", TOOL / "stdlib-web", "-O2", "--wasm-max-pages", "256",
        "-o", wasm,
    ])
    run(["node", ROOT / "tests" / "wasm_stdout_parity.mjs", wasm, stdout])
    print("PASS output lifetime native/Wasm conformance")


if __name__ == "__main__":
    main()

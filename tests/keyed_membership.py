"""Focused native/O2 Wasm proof for renderer-neutral keyed membership."""
from pathlib import Path
import subprocess

ROOT = Path(__file__).resolve().parents[1]
OUT = ROOT / "build" / "keyed-membership"
TOOL = ROOT / ".tools" / "goose-to-wasm-v2026.6-10-linux-x64"
SOURCE = ROOT / "examples" / "ownership" / "KeyedMembership.goose"
NESTED_SOURCE = ROOT / "examples" / "ownership" / "NestedKeyedMembership.goose"

def run(command):
    return subprocess.run(command, cwd=ROOT, check=True)

def main():
    OUT.mkdir(parents=True, exist_ok=True)
    native = OUT / "conformance"
    wasm = OUT / "conformance.wasm"
    stdout = OUT / "native.txt"
    run([ROOT / "scripts" / "goose", "build", SOURCE, "--debug", "-o", native])
    with stdout.open("w", encoding="utf-8") as stream:
        subprocess.run([native], cwd=ROOT, check=True, stdout=stream)
    run([TOOL / "bin" / "goosew", SOURCE, "--stdlib", TOOL / "stdlib-web",
         "-O2", "--wasm-max-pages", "256", "-o", wasm])
    run(["node", ROOT / "tests" / "wasm_stdout_parity.mjs", wasm, stdout])
    print("PASS keyed membership native/Wasm conformance")
    nested_out = OUT / "nested"
    nested_out.mkdir(parents=True, exist_ok=True)
    nested_native = nested_out / "conformance"
    nested_wasm = nested_out / "conformance.wasm"
    nested_stdout = nested_out / "native.txt"
    run([ROOT / "scripts" / "goose", "build", NESTED_SOURCE, "--debug", "-o", nested_native])
    with nested_stdout.open("w", encoding="utf-8") as stream:
        subprocess.run([nested_native], cwd=ROOT, check=True, stdout=stream)
    run([TOOL / "bin" / "goosew", NESTED_SOURCE, "--stdlib", TOOL / "stdlib-web",
         "-O2", "--wasm-max-pages", "256", "-o", nested_wasm])
    run(["node", ROOT / "tests" / "wasm_stdout_parity.mjs", nested_wasm, nested_stdout])
    print("PASS nested keyed membership parent authority native/Wasm conformance")

if __name__ == "__main__":
    main()

#!/usr/bin/env python3
"""Build the source-backed bounded async string-argument proof."""
from pathlib import Path
import shutil
import subprocess

ROOT = Path(__file__).resolve().parents[1]
OUT = ROOT / "build/async-string-args"
TOOL = ROOT / ".tools/goose-to-wasm-v2026.6-10-linux-x64"


def main() -> None:
    if OUT.is_symlink():
        raise SystemExit("async string argument output must not be a symlink")
    if OUT.exists():
        shutil.rmtree(OUT)
    OUT.mkdir(parents=True)
    subprocess.run([
        str(ROOT / "scripts/gsxc"), str(ROOT / "examples/async_string_args/Component.gsx"),
        "--async-view", "--functions", str(ROOT / "examples/async_string_args/Functions.gsx"),
        "--support", str(ROOT / "examples/async_string_args/capabilities.goose"),
        "--support-namespace", "async_string_args_support", "--namespace", "async_string_args_model",
        "--out", str(OUT),
    ], cwd=ROOT, check=True)
    fixture = OUT / "conformance.goose"
    fixture.write_bytes((ROOT / "examples/async_string_args/conformance.goose").read_bytes())
    # Keep the native page adapter source beside the generated model so the
    # reactor can link the same task/owner ABI used by the proof fixture.
    (OUT / "async_string_args_server.goose").write_bytes(
        (ROOT / "examples/async_string_args/page.goose").read_bytes()
    )
    subprocess.run([str(ROOT / "scripts/goose"), "build", "--debug", "--stdlib",
                    str(ROOT / ".tools/goose-v2026.6-linux-x64/stdlib"), "-o", str(OUT / "conformance"),
                    str(fixture)], cwd=OUT, check=True)
    subprocess.run([str(OUT / "conformance")], cwd=ROOT, check=True)
    subprocess.run([str(TOOL / "bin/goosew"), str(OUT / "client.goose"), "--stdlib",
                    str(TOOL / "stdlib-web"), "-O2", "--wasm-max-pages", "256",
                    "-o", str(OUT / "client.wasm")], cwd=ROOT, check=True)
    # The public artifact uses the route-specific name consumed by the page
    # adapter; keep client.wasm as the build-local canonical output as well.
    (ROOT / "build/public").mkdir(parents=True, exist_ok=True)
    (ROOT / "build/public/async-string-args.wasm").write_bytes(
        (OUT / "client.wasm").read_bytes()
    )
    subprocess.run([str(TOOL / "bin/goosew"), str(OUT / "conformance.goose"), "--stdlib",
                    str(TOOL / "stdlib-web"), "-O2", "--wasm-max-pages", "256",
                    "-o", str(OUT / "conformance.wasm")], cwd=ROOT, check=True)
    print("async string arguments: native proof, page adapter and public Wasm artifacts passed")


if __name__ == "__main__":
    main()

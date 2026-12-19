#!/usr/bin/env python3
"""Verify the optional Pixi host environment with the pinned Goose compilers."""
from pathlib import Path
import argparse
import hashlib
import json
import os
import shutil
import subprocess
import tempfile

ROOT = Path(__file__).resolve().parents[1]


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--starter", action="store_true", help="also create/check/build an external starter")
    args = parser.parse_args()
    prefix = Path(os.environ.get("CONDA_PREFIX", "/missing-pixi-environment")).resolve()
    tools = {name: Path(shutil.which(name) or "/missing-tool").resolve()
             for name in ("python3", "gcc", "pkg-config")}
    for name, tool in tools.items():
        if not tool.is_file() or not tool.is_relative_to(prefix):
            raise SystemExit(f"{name} must come from the active Pixi environment, got {tool}")
    env = os.environ.copy()
    env["GOOSE_CC"] = str(tools["gcc"])
    for name, directory in (("CPATH", "include"), ("LIBRARY_PATH", "lib"), ("LD_LIBRARY_PATH", "lib")):
        env[name] = str(prefix / directory) + (os.pathsep + env[name] if env.get(name) else "")
    work = ROOT / "build/pixi-toolchain-check"
    work.mkdir(parents=True, exist_ok=True)
    (work / "uv_probe.c").write_text(
        "#include <stdint.h>\n#include <uv.h>\n"
        "int32_t uv_probe(void) { return (int32_t)uv_version(); }\n")
    (work / "uv_probe.build").write_text('c_sources = ["uv_probe.c"];\nc_libs = ["uv"];\n')
    (work / "uv_probe.goose").write_text(
        'import std; import os;\nextern fn uv_probe() -> i32;\n'
        'fn main() { print("libuv=", uv_probe()); }\n')
    subprocess.run([str(ROOT / "scripts/goose"), "build", "--debug", "--standalone", "--cc",
                    str(tools["gcc"]), "-o", str(work / "uv_probe"),
                    str(work / "uv_probe.goose")], env=env, check=True)
    output = subprocess.check_output([str(work / "uv_probe")], env=env, text=True).strip()
    version = subprocess.check_output([str(tools["pkg-config"]), "--modversion", "libuv"], env=env, text=True).strip()
    parts = [int(value) for value in version.split(".")]
    assert output == f"libuv={(parts[0] << 16) + (parts[1] << 8) + parts[2]}", output
    libraries = subprocess.check_output(["ldd", str(work / "uv_probe")], env=env, text=True)
    assert str(prefix / "lib/libuv") in libraries, libraries
    source = work / "pure.goose"
    source.write_text("import std; import os;\nfn main() { print(6 * 7); }\n")
    wasm_tool = ROOT / ".tools/goose-to-wasm-v2026.6-10-linux-x64"
    subprocess.run([str(wasm_tool / "bin/goosew"), str(source), "--stdlib",
                    str(wasm_tool / "stdlib-web"), "-O2", "-o", str(work / "pure.wasm")], env=env, check=True)
    assert (work / "pure.wasm").read_bytes()[:8] == b"\x00asm\x01\x00\x00\x00"
    checks = ["tools resolved inside Pixi environment", "native Goose compiled with environment GCC",
              "native program calls environment libuv", "Goose-Wasm compilation succeeds"]
    if args.starter:
        with tempfile.TemporaryDirectory(prefix="gandr-pixi-starter-") as temporary:
            project = Path(temporary) / "application with spaces"
            for command in ("new", "check", "build"):
                subprocess.run([str(ROOT / "scripts/gandr"), command, str(project)],
                               cwd=temporary, env=env, check=True)
            report = json.loads((project / "build/gandr/build-report.json").read_text())
            subprocess.run([str(ROOT / "scripts/gandr"), "build", str(project)],
                           cwd=temporary, env=env, check=True)
            repeated = json.loads((project / "build/gandr/build-report.json").read_text())
            assert all(stage["status"] == "reused" for stage in repeated["stages"]), repeated
            checks.append("external starter create/check/build and unchanged rebuild pass under Pixi")
    manifest = Path(os.environ.get("PIXI_PROJECT_ROOT", str(ROOT / "tools/environments/pixi")))
    lock = manifest / "pixi.lock"
    result = {"scope": "optional Linux x64 host-environment probe with existing pinned Goose binaries",
              "defaultToolchainChanged": False, "checks": checks, "tools": {k: str(v) for k, v in tools.items()},
              "libuv": version, "nativeOutput": output, "nativeLibraries": libraries,
              "pixi": subprocess.check_output(["pixi", "--version"], text=True).strip(),
              "flags": {key: env[key] for key in ("GOOSE_CC", "CPATH", "LIBRARY_PATH", "LD_LIBRARY_PATH")},
              "lockSha256": hashlib.sha256(lock.read_bytes()).hexdigest(),
              "nativeSha256": hashlib.sha256((work / "uv_probe").read_bytes()).hexdigest(),
              "wasmSha256": hashlib.sha256((work / "pure.wasm").read_bytes()).hexdigest()}
    (ROOT / "results/pixi-toolchain-checks.json").write_text(json.dumps(result, indent=2) + "\n")
    print("Pixi toolchain checks passed:", len(checks))


if __name__ == "__main__":
    main()

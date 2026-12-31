#!/usr/bin/env python3
"""Build the optional Gandr adapter on top of the generic FTLC-Goose core.

The sibling project owns Goose/FTLC compilation. This wrapper owns only
Gandr-specific source derivation and extension linking; generated C/resources
stay under build/ftlc/gandr.
"""
from __future__ import annotations

import os
import hashlib
import json
from pathlib import Path
import shutil
import subprocess
import sys

GANDR = Path(__file__).resolve().parents[4]
if not os.environ.get("FTLC_GOOSE_ROOT"):
    raise SystemExit("FTLC_GOOSE_ROOT is required; point it at the pinned generic FTLC-Goose checkout")
FTLC = Path(os.environ["FTLC_GOOSE_ROOT"]).resolve()
EXT = Path(__file__).resolve().parent
OUT = GANDR / "build/ftlc/gandr"
OBJ = OUT / "objects"
# The root launcher fixes GOOSE_HOME; this source-generation stage needs a
# private home, so invoke the same active pinned binary directly.
GOOSE = GANDR / ".tools/goose-v2026.6-linux-x64/goose"
STDLIB = GANDR / ".tools/goose-v2026.6-linux-x64/stdlib"


def run(command: list[object], **kwargs: object) -> None:
    print("+", " ".join(str(x) for x in command), flush=True)
    subprocess.run([str(x) for x in command], check=True, **kwargs)


def build(target: Path, cc: str) -> None:
    OUT.mkdir(parents=True, exist_ok=True); OBJ.mkdir(parents=True, exist_ok=True)
    core_manifest = OUT / "core.json"
    exporter = FTLC / 'core_manifest.py'
    if not exporter.is_file():
        raise SystemExit(f"missing retained FTLC core exporter: {exporter}")
    run([sys.executable, exporter, '--output', core_manifest], cwd=FTLC)
    # The generic core is a separate, already-qualified input. Do not rebuild or
    # mutate that checkout from the Gandr adapter; validate its retained objects
    # and receipts before linking them.
    core = json.loads(core_manifest.read_text())
    if core.get('root') != str(FTLC) or core.get('format') != 1:
        raise SystemExit('FTLC core manifest root/format mismatch')
    def sha(path: Path) -> str:
        return hashlib.sha256(path.read_bytes()).hexdigest()
    shared = []
    for row in core.get('objects', []):
        obj = Path(row['path'])
        if not obj.is_file() or sha(obj) != row.get('sha256'):
            raise SystemExit(f'FTLC retained core object changed: {obj}')
        shared.append(obj)
    cxx = Path(core['linker'])
    if not cxx.is_file():
        raise SystemExit(f"missing retained FTLC linker: {cxx}")
    run([sys.executable, EXT / "prepare_frontend.py", "--output", OUT / "compiler/entry.goose"])
    env = dict(os.environ, GOOSE_HOME=str(OUT / "goose-home"))
    frontend_so = OUT / "compiler/gandr_frontend.so"
    frontend_h = OUT / "compiler/gandr_frontend.h"
    run([GOOSE, "build", "--debug", "--shared", "--header", frontend_h,
         "--stdlib", STDLIB, "-o", frontend_so, OUT / "compiler/entry.goose"], env=env)
    generated = next((OUT / "goose-home/build/prog").glob("*/entry.c"))
    frontend_c = OUT / "compiler/gandr_frontend.c"; shutil.copyfile(generated, frontend_c)
    native_root = Path(os.environ.get("GANDR_NATIVE_SOURCE_ROOT", str(EXT / "native"))).resolve()
    # The gzip Goose module is generated from the canonical server source on
    # each adapter build. Keep generated C under build/ftlc, never in the
    # authored native closure.
    gzip_out = OUT / "generated/gzip"
    gzip_out.mkdir(parents=True, exist_ok=True)
    gzip_home = OUT / "goose-home-gzip"
    gzip_so = gzip_out / "gzip_module.so"
    run([GOOSE, "build", "--debug", "--shared", "--header", gzip_out / "gzip_module.h",
         "--stdlib", STDLIB, "-o", gzip_so, GANDR / "packages/server/gzip_module.goose"],
        env=dict(os.environ, GOOSE_HOME=str(gzip_home)))
    gzip_units = list((gzip_home / "build/prog").glob("*/gzip_module.c"))
    if len(gzip_units) != 1:
        raise SystemExit("expected one generated gzip module C unit")
    shutil.copyfile(gzip_units[0], gzip_out / "gzip_module.generated.c")
    env = dict(os.environ, GANDR_REPO_ROOT=str(GANDR), GANDR_NATIVE_SOURCE_ROOT=str(native_root),
               GANDR_BUNDLE_OUTPUT=str(OUT), GANDR_GZIP_GENERATED=str(gzip_out / "gzip_module.generated.c"))
    run([sys.executable, EXT / "bundle_sources.py"], env=env)
    run([cc, "-O2", "-g0", "-ffunction-sections", "-fdata-sections",
         "-Dgoose_init=ftlc_gandr_init", "-Dgoose_exit=ftlc_gandr_exit", "-c", frontend_c,
         "-o", OBJ / "gandr_frontend.o"])
    for name in ("lsp_native", "service_native"):
        run([cc, "-O2", "-g0", "-c", GANDR / "packages/compiler" / f"{name}.c", "-o", OBJ / f"{name}.o"])
    for name in ("extension", "resources"):
        run([cxx, "-std=c++20", "-O2", "-g0", "-I", FTLC, "-I", OUT,
             "-c", EXT / f"{name}.cpp", "-o", OBJ / f"{name}.o"])
    run([cxx, *core['linkFlags'], "-o", target, *shared, OBJ / "extension.o",
         OBJ / "gandr_frontend.o", OBJ / "lsp_native.o", OBJ / "service_native.o",
         OBJ / "resources.o"])
    print("Gandr FTLC adapter ready:", target)


def main() -> None:
    if len(sys.argv) == 4 and sys.argv[1] == '--build-output':
        build(Path(sys.argv[2]), sys.argv[3])
        return
    if len(sys.argv) != 1:
        raise SystemExit('usage: build.py (set FTLC_GOOSE_ROOT)')
    OUT.mkdir(parents=True, exist_ok=True)
    exporter = FTLC / 'core_manifest.py'
    if not exporter.is_file():
        raise SystemExit(f'missing generic FTLC core exporter: {exporter}')
    run([sys.executable, exporter, '--output', OUT / 'core.json'], cwd=FTLC)
    core = json.loads((OUT / 'core.json').read_text())
    cc_name = os.environ.get('CC', 'gcc')
    cc = shutil.which(cc_name)
    if not cc:
        raise SystemExit(f'missing C bootstrap compiler: {cc_name}')
    cc = str(Path(cc).resolve())
    context = OUT / 'bootstrap-environment.json'
    values = {name: os.environ.get(name, '') for name in (
        'CPATH', 'C_INCLUDE_PATH', 'CPLUS_INCLUDE_PATH', 'COMPILER_PATH',
        'GCC_EXEC_PREFIX', 'LIBRARY_PATH', 'CFLAGS', 'CXXFLAGS', 'LDFLAGS',
        'GANDR_NATIVE_SOURCE_ROOT')}
    context.write_text(json.dumps(values, sort_keys=True) + '\n')
    inputs = [
        GANDR / 'packages/compiler', GANDR / 'packages/highlight',
        GANDR / 'packages/runtime', GANDR / 'packages/server',
        GANDR / 'build/compiler-guides', GANDR / 'build/config/ports.goose',
        GANDR / 'LICENSE', EXT / 'native',
        EXT / 'prepare_frontend.py', EXT / 'bundle_sources.py', Path(__file__),
        EXT / 'extension.cpp', EXT / 'resources.cpp', EXT / 'resources.h',
        OUT / 'core.json', context, FTLC / 'compiler_api.h',
        FTLC / 'upstream/goose-2026.6/src/runtime/goose.h', STDLIB,
    ]
    if values['GANDR_NATIVE_SOURCE_ROOT']:
        inputs.append(Path(values['GANDR_NATIVE_SOURCE_ROOT']).resolve())
    command = [sys.executable, GANDR / 'scripts/compiler_bootstrap.py',
               '--output', OUT / 'gandr-native']
    for path in inputs:
        command += ['--input', path]
    for path in [GOOSE, GANDR / '.tools/goose-v2026.6-linux-x64/goose',
                 Path(cc), Path(core['linker']), Path(sys.executable).resolve()]:
        command += ['--tool', path]
    command += ['--', sys.executable, Path(__file__).resolve(),
                '--build-output', '{output}', cc]
    run(command)
    print('Gandr FTLC adapter ready:', OUT / 'gandr-native')


if __name__ == '__main__':
    main()

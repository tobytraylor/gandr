#!/usr/bin/env python3
"""Compile the real Errored example and compare native/Wasm lifecycles."""
from pathlib import Path
import importlib.util
import os
import shutil
import subprocess
import sys

ROOT = Path(__file__).resolve().parents[1]
spec = importlib.util.spec_from_file_location('builder', ROOT/'scripts/build-errored.py')
builder = importlib.util.module_from_spec(spec)
spec.loader.exec_module(builder)
OUT = builder.OUT


def main():
    builder.build()
    # The builder resolves task imports and manifest-derived event IDs into
    # build/errored/conformance.goose. Never overwrite that generated fixture
    # with the source template here.
    assert (OUT/'conformance.goose').exists()
    subprocess.run([str(ROOT/'scripts/goose'), 'build', '--debug', '-o', str(OUT/'conformance'), str(OUT/'conformance.goose')], cwd=ROOT, check=True)
    native = subprocess.run([str(OUT/'conformance'),str(OUT/'pending.bin'),str(OUT/'error.bin'),str(OUT/'ready.bin')], cwd=ROOT, capture_output=True, text=True)
    (OUT/'native-output.txt').write_text(native.stdout)
    print(native.stdout, end=''); print(native.stderr, end='', file=sys.stderr)
    assert native.returncode == 0, native.returncode
    subprocess.run([str(builder.TOOL/'bin/goosew'), str(OUT/'conformance.goose'), '--stdlib', str(builder.TOOL/'stdlib-web'), '-O2', '--wasm-max-pages', '1024', '-o', str(OUT/'conformance.wasm')], cwd=ROOT, check=True)
    if '--sanitize' in sys.argv:
        cc = shutil.which('gcc'); assert cc
        wrapper = OUT/'cc-sanitize'
        wrapper.write_text('#!/bin/sh\nexec '+cc+' -fsanitize=address,undefined -fno-omit-frame-pointer "$@"\n'); wrapper.chmod(0o755)
        subprocess.run([str(ROOT/'scripts/goose'), 'build', '--debug', '--standalone', '--cc', str(wrapper), '-o', str(OUT/'conformance-asan'), str(OUT/'conformance.goose')], cwd=ROOT, check=True)
        checked = subprocess.run([str(OUT/'conformance-asan')], env=dict(os.environ, ASAN_OPTIONS='detect_leaks=0:halt_on_error=1', UBSAN_OPTIONS='halt_on_error=1:print_stacktrace=1'), capture_output=True, text=True, check=True)
        assert checked.stdout == native.stdout and not checked.stderr, checked.stderr
        (OUT/'sanitizer-output.txt').write_text(checked.stdout)
    print('Errored native/Wasm build and sanitizer preparation passed')


if __name__ == '__main__':
    main()

#!/usr/bin/env python3
"""Exercise generated record/row state under native ASan/UBSan."""
from pathlib import Path
import json
import os
import shlex
import shutil
import subprocess

root = Path(__file__).resolve().parent.parent
out = root / "build/keyed_users"
cc = shutil.which("gcc")
if not cc:
    raise SystemExit("GCC is required for the keyed sanitizer check")
wrapper = out / "cc-sanitize"
wrapper.write_text("#!/bin/sh\nexec " + shlex.quote(cc) + ' -fsanitize=address,undefined -fno-omit-frame-pointer "$@"\n')
wrapper.chmod(0o755)
binary = out / "fixture-asan"
subprocess.run([str(root / "scripts/goose"), "build", "--debug", "--standalone", "--cc", str(wrapper),
                "-o", str(binary), str(out / "fixture.goose")], cwd=root, check=True)
env = dict(os.environ, ASAN_OPTIONS="detect_leaks=0:halt_on_error=1", UBSAN_OPTIONS="halt_on_error=1:print_stacktrace=1")
cases = [
    ("initial record/row layout", []),
    ("edit, reorder and local state", ["7:1", "0", "1", "8:1", "0"]),
    ("removal, slot reuse and stale generation", ["2", "4", "7:1", "7:2"]),
    ("duplicate keys retain the collection", ["6"]),
    ("clear and reinsert", ["5", "4"]),
    ("repeated bounded reuse", ["5", "4"] * 60),
    ("new record in a released slot", ["2", "3", "7:1", "7:2"]),
]
checks = []
for name, sequence in cases:
    result = subprocess.run([str(binary), *sequence], cwd=root, env=env, text=True, capture_output=True, check=True)
    actual = json.loads(result.stdout)
    expected = json.loads(subprocess.check_output([str(out / "fixture"), *sequence], cwd=root, text=True))
    if actual != expected or result.stderr:
        raise AssertionError((name, result.stderr))
    checks.append({"name": name, "events": len(sequence)})
    print("PASS ASan/UBSan:", name)
(root / "results/keyed-sanitizer-checks.json").write_text(json.dumps({
    "checks": checks, "sanitizers": ["address", "undefined"],
    "leakSanitizer": "disabled: unsupported in the existing test environment; not a leak-free claim",
}, indent=2) + "\n")

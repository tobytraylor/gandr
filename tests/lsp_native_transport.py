#!/usr/bin/env python3
"""Compile and execute the bounded native LSP transport harness."""
import json, pathlib, subprocess

root = pathlib.Path(__file__).resolve().parents[1]
out = root / "build/lsp-cancellation"
out.mkdir(parents=True, exist_ok=True)
binary = out / "native-transport"
subprocess.run(["cc", "-std=c11", "-Wall", "-Wextra", "-Werror", "-o", str(binary),
                str(root / "tests/lsp_native_transport.c")], cwd=root, check=True)
subprocess.run([str(binary)], cwd=root, check=True)
(out / "native-transport-report.json").write_text(json.dumps({
    "format": 1,
    "checks": ["simultaneous-ready stdin priority", "partial worker output", "formatter worker-only polling", "abort kill and wait", "fixed deadline after EOF", "quiet poll timeout", "bounded FIFO overflow cleanup", "exact 1MiB body plus header", "unterminated header limit"],
    "queueCapacity": 16,
    "frameBodyLimit": 1048576,
    "headerLimit": 4096,
    "listenerStarted": False,
    "fullSuiteRun": False,
}, indent=2) + "\n")
print("native transport harness passed: priority, partial output, formatter polling, abort, deadline and overflow")

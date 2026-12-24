#!/usr/bin/env python3
"""B008: text cleanup is explicitly fail-closed outside the default profile."""
from pathlib import Path
import shutil
import subprocess
import tempfile

ROOT = Path(__file__).resolve().parents[1]
source = ROOT / "examples/reactivity/EffectTextCleanup.gsx"
support = ROOT / "examples/async/capabilities.goose"
with tempfile.TemporaryDirectory(dir=ROOT / "build") as tmp:
    out = Path(tmp)
    functions = out / "functions.gsx"
    functions.write_text("async fn constant() -> i64 { return 1; }\n")
    server = out / "server.gsx"
    server.write_text("server async fn serverConstant() -> i64 { return 1; }\n")
    cases = [
        (["--collections", "--support", str(support)], "client profile"),
        (["--async-view", "--functions", str(functions), "--support", str(support)], "async-view profile"),
        (["--actions", "--functions", str(functions), "--server-functions", str(server), "--support", str(support)], "actions profile"),
    ]
    for index, (flags, label) in enumerate(cases):
        result = subprocess.run([str(ROOT / "scripts/gsxc"), str(source), *flags, "--namespace", f"text_cleanup_reject_{index}", "--out", str(out / f"out-{index}")], cwd=ROOT, text=True, capture_output=True)
        message = result.stdout + result.stderr
        assert result.returncode != 0, f"{label} unexpectedly accepted text cleanup"
        assert ("async-view cleanup captures support only i64 or bool" if label.startswith("async-view") else "including owned UTF-8 cleanup captures") in message, (label, message)
print("B008 text cleanup profile gates reject collections, async-view and actions")

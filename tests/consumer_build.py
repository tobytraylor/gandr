#!/usr/bin/env python3
"""Focused proof for the Goose-owned native/Wasm consumer build entry."""
from __future__ import annotations

import os
import pty
import select
import termios
import shutil
import subprocess
import tempfile
import time
import hashlib
import json
from datetime import datetime, timezone
from urllib.request import urlopen
from pathlib import Path


ROOT = Path(__file__).resolve().parents[1]
GOOSE = ROOT / ".tools/goose-v2026.6-linux-x64/goose"
WASM = ROOT / ".tools/goose-to-wasm-v2026.6-10-linux-x64/bin/goosew"


def main() -> None:
    with tempfile.TemporaryDirectory(prefix="gandr-consumer-build-") as tmp:
        project = Path(tmp) / "app spaced ' literal $() `tick`"
        # The contributor test may use the repository launcher to create the
        # fixture; the consumer build itself runs the compiled Goose command.
        subprocess.run([str(ROOT / "scripts/gandr"), "new", str(project)], cwd=ROOT, check=True, stdout=subprocess.DEVNULL)
        # Exercise the complete native/Wasm pipeline with built-in defaults.
        (project / "build.goose").unlink()
        tool_bin = Path(tmp) / "tools"
        tool_bin.mkdir()
        for name in ("gcc", "as", "ld", "sed", "cp", "mkdir"):
            target = shutil.which(name)
            assert target, name
            (tool_bin / name).symlink_to(target)
        env = {
            "HOME": os.environ.get("HOME", "/tmp"),
            "GOOSE_HOME": str(ROOT / ".goose-home"),
            "GANDR_PROJECT_ROOT": str(project),
            "GANDR_REPO_ROOT": str(ROOT),
            "GANDR_GSXC": str(ROOT / "build/gsxc"),
            "GANDR_GOOSE": str(GOOSE),
            "GANDR_WASM": str(WASM),
            "GANDR_NATIVE_STDLIB": str(ROOT / ".tools/goose-v2026.6-linux-x64/stdlib"),
            "GANDR_WASM_STDLIB": str(ROOT / ".tools/goose-to-wasm-v2026.6-10-linux-x64/stdlib-web"),
            "GANDR_CC": os.environ.get("GOOSE_CC", shutil.which("gcc") or "gcc"),
            # Deliberately expose only the tools needed by this bounded native
            # build. This avoids accidentally inheriting Python or Node from a
            # broad system PATH.
            "PATH": str(tool_bin),
        }
        assert shutil.which("python3", path=env["PATH"]) is None
        assert shutil.which("python", path=env["PATH"]) is None
        assert shutil.which("node", path=env["PATH"]) is None
        assert shutil.which("npm", path=env["PATH"]) is None
        # Reuse this real build to verify progress wiring, rather than adding
        # another native/Wasm build just for terminal presentation.
        master, slave = pty.openpty()
        termios.tcsetwinsize(slave, (24, 100))
        interactive_env = dict(env, TERM="xterm-256color")
        interactive_env.pop("GANDR_TRACE_BUILD", None)
        builder = subprocess.Popen([str(ROOT / "build/gandr"), "build-goose"],
                                   cwd=project, env=interactive_env,
                                   stdout=subprocess.PIPE, stderr=slave)
        os.close(slave)
        progress = bytearray()
        deadline = time.monotonic() + 900
        try:
            while True:
                assert time.monotonic() < deadline, "consumer build timed out"
                if not select.select([master], [], [], 1)[0]:
                    continue
                try:
                    part = os.read(master, 16384)
                except OSError:
                    break
                if not part:
                    break
                progress.extend(part)
            assert builder.wait(timeout=10) == 0, bytes(progress)
            assert builder.stdout is not None
            summary = builder.stdout.read()
            assert b"\x1b" not in summary and b"Built Goose consumer app:" in summary, summary
        finally:
            os.close(master)
            if builder.poll() is None:
                builder.terminate(); builder.wait(timeout=10)
        assert b"\r\x1b[2K" in progress and b"4/4" in progress, bytes(progress)
        assert all(stage in progress for stage in (b"GSX", b"Browser Wasm", b"Native host", b"Assets"))
        output = project / "build/gandr"
        assert (output / "native").is_file() and os.access(output / "native", os.X_OK)
        wasm = output / "app.wasm"
        assert wasm.read_bytes()[:4] == b"\0asm"
        for relative in ("App.gsx", "app.css", "application-bridge.js", "vendor/runtime.js", "vendor/memory.js", "vendor/float.js", "vendor/math.js"):
            assert (output / relative).is_file(), relative
        server = subprocess.Popen([str(output / "native"), "5590"], cwd=output, env=env, stdout=subprocess.PIPE, stderr=subprocess.PIPE)
        html_ok = False
        wasm_http_ok = False
        try:
            body = None
            for _ in range(40):
                try:
                    with urlopen("http://127.0.0.1:5590/", timeout=0.2) as response:
                        assert response.status == 200
                        body = response.read().decode("utf-8")
                        break
                except Exception:
                    time.sleep(0.05)
            assert body is not None
            assert "solid-state" in body and "/app.wasm" in body
            html_ok = True
            with urlopen("http://127.0.0.1:5590/app.wasm", timeout=1) as response:
                assert response.status == 200 and response.read(4) == b"\0asm"
                wasm_http_ok = True
            # Repeated SSR must clear the reusable response workspace.
            with urlopen("http://127.0.0.1:5590/", timeout=1) as response:
                assert response.status == 200 and response.read().decode("utf-8") == body
        finally:
            server.terminate()
            try:
                server.wait(timeout=2)
            except subprocess.TimeoutExpired:
                server.kill()
                server.wait(timeout=2)
        # The compiled Goose executor owns the stage cache. A no-op preserves
        # all four output timestamps, while a CSS-only edit rebuilds assets
        # without relowering, recompiling Wasm, or relinking native output.
        stage_mtimes = {relative: (output / relative).stat().st_mtime_ns
                        for relative in ("native", "generated/app.wasm", "App.gsx", "app.css")}
        time.sleep(0.02)
        subprocess.run([str(ROOT / "build/gandr"), "build-goose"], cwd=ROOT, env=env, check=True,
                       stdout=subprocess.DEVNULL)
        report = json.loads((output / "build-report.json").read_text())
        assert all((output / relative).stat().st_mtime_ns == stamp
                   for relative, stamp in stage_mtimes.items()), (stage_mtimes, report)
        assert [stage["status"] for stage in report["stages"]] == ["reused"] * 4, report
        wasm_marker = project / "build/gandr/cache/wasm"
        marker_before_failure = wasm_marker.read_bytes()
        failed_env = dict(env)
        failed_env["GANDR_WASM"] = str(project / "missing-goosew")
        failed = subprocess.run([str(ROOT / "build/gandr"), "build-goose"], cwd=ROOT,
                                env=failed_env, stdout=subprocess.DEVNULL,
                                stderr=subprocess.DEVNULL)
        assert failed.returncode != 0
        assert wasm_marker.read_bytes() == marker_before_failure
        fake_wasm = project / "zero-exit-no-output"
        fake_wasm.write_text("#!/bin/sh\nexit 0\n")
        fake_wasm.chmod(0o755)
        generated_wasm = output / "generated/app.wasm"
        generated_wasm.unlink()
        fake_env = dict(env)
        fake_env["GANDR_WASM"] = str(fake_wasm)
        fake_result = subprocess.run([str(ROOT / "build/gandr"), "build-goose"], cwd=ROOT,
                                     env=fake_env, stdout=subprocess.DEVNULL,
                                     stderr=subprocess.DEVNULL)
        assert fake_result.returncode != 0
        assert wasm_marker.read_bytes() == marker_before_failure
        assert not generated_wasm.exists()
        include_root = project / "native include"
        nested_include = include_root / "nested"
        nested_include.mkdir(parents=True)
        nested_file = nested_include / "probe.h"
        nested_file.write_text("#define GANDR_CACHE_PROBE 1\n")
        env_context = dict(env)
        env_context["CPATH"] = str(include_root)
        subprocess.run([str(ROOT / "build/gandr"), "build-goose"], cwd=ROOT, env=env_context,
                       check=True, stdout=subprocess.DEVNULL)
        report = json.loads((output / "build-report.json").read_text())
        assert [stage["status"] for stage in report["stages"]] == ["built", "built", "built", "reused"], report
        nested_file.write_text("#define GANDR_CACHE_PROBE 2\n")
        subprocess.run([str(ROOT / "build/gandr"), "build-goose"], cwd=ROOT, env=env_context,
                       check=True, stdout=subprocess.DEVNULL)
        report = json.loads((output / "build-report.json").read_text())
        assert [stage["status"] for stage in report["stages"]] == ["reused", "reused", "built", "reused"], report
        native_after_context = (output / "native").stat().st_mtime_ns
        (project / "app.css").write_text("button { color: red; }\n")
        time.sleep(0.02)
        subprocess.run([str(ROOT / "build/gandr"), "build-goose"], cwd=ROOT, env=env_context, check=True,
                       stdout=subprocess.DEVNULL)
        report = json.loads((output / "build-report.json").read_text())
        assert [stage["status"] for stage in report["stages"]] == ["reused", "reused", "reused", "built"], report
        assert (output / "native").stat().st_mtime_ns == native_after_context
        output_wasm = output / "generated/app.wasm"
        (output / "app.wasm").unlink()
        subprocess.run([str(ROOT / "build/gandr"), "build-goose"], cwd=ROOT, env=env_context, check=True,
                       stdout=subprocess.DEVNULL)
        report = json.loads((output / "build-report.json").read_text())
        assert [stage["status"] for stage in report["stages"]] == ["reused", "reused", "reused", "built"], report
        assert output_wasm.read_bytes()[:4] == b"\0asm"
        report_dir = ROOT / "build/consumer-build-review"
        report_dir.mkdir(parents=True, exist_ok=True)
        proof = report_dir / "proof-app"
        if proof.exists():
            shutil.rmtree(proof)
        shutil.copytree(output, proof)
        proof_native = proof / "native"
        proof_wasm = proof / "app.wasm"
        report = {
            "version": 1,
            "timestamp": datetime.now(timezone.utc).isoformat(),
            "profile": "resumable",
            "pythonOnPath": shutil.which("python3", path=env["PATH"]) is not None,
            "nodeOnPath": shutil.which("node", path=env["PATH"]) is not None,
            "pathSentinel": "spaces-apostrophe-dollar-parentheses-backticks",
            "proofApp": str(proof.relative_to(ROOT)),
            "nativeSha256": hashlib.sha256(proof_native.read_bytes()).hexdigest(),
            "wasmSha256": hashlib.sha256(proof_wasm.read_bytes()).hexdigest(),
            "httpHtml": html_ok,
            "httpWasm": wasm_http_ok,
            "interactiveStageProgress": True,
        }
        report_path = report_dir / "consumer-build.json"
        report_path.write_text(json.dumps(report, indent=2, sort_keys=True) + "\n")
        assert report["pythonOnPath"] is False and report["nodeOnPath"] is False
        assert report["httpHtml"] and report["httpWasm"]
    print("consumer build: pass (Goose native/Wasm path without Python or Node)")


if __name__ == "__main__":
    main()

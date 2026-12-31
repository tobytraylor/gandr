#!/usr/bin/env python3
"""Correctness checks for the conservative B045 stage cache."""
from pathlib import Path
import hashlib
import sys
import subprocess
import tempfile

sys.path.insert(0, str(Path(__file__).resolve().parents[1]))
from scripts.gandr_build_cache import run_cached_stage


def main() -> None:
    with tempfile.TemporaryDirectory(prefix="gandr-cache-") as name:
        root = Path(name)
        source = root / "src"; helper = root / "support"; source.mkdir(); helper.mkdir()
        main = source / "main.goose"; shared = helper / "shared.goose"; output = root / "out.txt"
        main.write_text("one\n"); shared.write_text("shared\n")
        runs = []

        def build():
            runs.append("run")
            output.write_text(main.read_text() + shared.read_text())

        first = run_cached_stage("fixture", inputs=[source, helper], outputs=[str(output)],
                                context={"profile": "native", "options": ["-O2"], "tool": "goose-v1"},
                                run=build, root=root, cache_dir=root / "cache")
        assert first.status == "built" and first.reason == "cache-entry-missing" and len(runs) == 1
        second = run_cached_stage("fixture", inputs=[source, helper], outputs=[output],
                                 context={"profile": "native", "options": ["-O2"], "tool": "goose-v1"},
                                 run=build, root=root, cache_dir=root / "cache")
        assert second.status == "reused" and len(runs) == 1
        main.write_text("two\n")
        changed = run_cached_stage("fixture", inputs=[source, helper], outputs=[output],
                                   context={"profile": "native", "options": ["-O2"], "tool": "goose-v1"},
                                   run=build, root=root, cache_dir=root / "cache")
        assert changed.status == "built" and changed.reason == "declared-input-changed" and len(runs) == 2
        shared.write_text("changed\n")
        changed_shared = run_cached_stage("fixture", inputs=[source, helper], outputs=[output],
                                context={"profile": "native", "options": ["-O2"], "tool": "goose-v1"},
                                run=build, root=root, cache_dir=root / "cache")
        assert changed_shared.status == "built" and changed_shared.reason == "declared-input-changed"
        output.unlink()
        missing_output = run_cached_stage("fixture", inputs=[source, helper], outputs=[output],
                                context={"profile": "native", "options": ["-O2"], "tool": "goose-v1"},
                                run=build, root=root, cache_dir=root / "cache")
        assert missing_output.status == "built" and missing_output.reason == "output-missing"
        changed_context = run_cached_stage("fixture", inputs=[source, helper], outputs=[output],
                                context={"profile": "native", "options": ["-O3"], "tool": "goose-v1"},
                                run=build, root=root, cache_dir=root / "cache")
        assert changed_context.status == "built" and changed_context.reason == "build-context-changed"
        marker = root / "cache/fixture.json"; before = marker.read_bytes()

        def fail():
            raise RuntimeError("compiler failed")
        try:
            run_cached_stage("fixture", inputs=[source, helper], outputs=[output],
                             context={"profile": "native", "options": ["-O9"], "tool": "goose-v1"},
                             run=fail, root=root, cache_dir=root / "cache")
        except RuntimeError:
            pass
        else:
            raise AssertionError("failed stage did not fail")
        assert marker.read_bytes() == before
        marker.write_text('{"format": 1, "key": "broken", "outputs": []}\n')
        invalid_marker = run_cached_stage("fixture", inputs=[source, helper], outputs=[output],
                                context={"profile": "native", "options": ["-O9"], "tool": "goose-v1"},
                                run=build, root=root, cache_dir=root / "cache")
        assert invalid_marker.status == "built" and invalid_marker.reason == "declared-input-changed"

        cached_input = hashlib.sha256(main.read_bytes()).hexdigest()
        def concurrent_edit():
            output.write_text("partial")
            main.write_text("changed while building\n")
        try:
            run_cached_stage("concurrent", inputs=[main], outputs=[output], context={},
                             run=concurrent_edit, root=root, cache_dir=root / "cache",
                             input_digest=lambda path: cached_input)
        except RuntimeError as error:
            assert "changed during build" in str(error)
        else:
            raise AssertionError("concurrent input mutation was accepted")
        assert not (root / "cache/concurrent.json").exists()

    # Exercise the same cache helper with the actual pinned native and Wasm
    # compilers, while keeping all outputs in an isolated temporary project.
    project = Path(tempfile.mkdtemp(prefix="gandr-cache-real-"))
    try:
        source = project / "main.goose"; helper = project / "shared.goose"
        native = project / "main-native"; wasm = project / "main.wasm"
        source.write_text('import std; fn main() { print("cache fixture one"); }\n')
        helper.write_text('// declared support input for the stage\n')
        root = Path(__file__).resolve().parents[1]
        goose = root / ".tools/goose-v2026.6-linux-x64/goose"
        goosew = root / ".tools/goose-to-wasm-v2026.6-10-linux-x64/bin/goosew"
        stdlib = root / ".tools/goose-to-wasm-v2026.6-10-linux-x64/stdlib-web"
        tools = [goose, goosew, *stdlib.rglob("*")]
        runs = []

        def compile_real():
            runs.append("real")
            subprocess.run([str(goose), "build", "--debug", "-o", str(native), str(source)],
                           cwd=project, check=True, stdout=subprocess.DEVNULL)
            subprocess.run([str(goosew), str(source), "--stdlib", str(stdlib), "-O2",
                            "--wasm-max-pages", "32", "-o", str(wasm)],
                           cwd=project, check=True, stdout=subprocess.DEVNULL)

        context = {"profile": "native-and-wasm", "options": ["--debug", "-O2"],
                   "goose": str(goose), "goosew": str(goosew)}
        real_inputs = [source, helper, *tools]
        result = run_cached_stage("real", inputs=real_inputs, outputs=[native, wasm],
                                  context=context, run=compile_real, root=project,
                                  cache_dir=project / "cache")
        assert result.status == "built" and len(runs) == 1
        native_hash = native.read_bytes(); wasm_hash = wasm.read_bytes()
        native_mtime = native.stat().st_mtime_ns; wasm_mtime = wasm.stat().st_mtime_ns
        result = run_cached_stage("real", inputs=real_inputs, outputs=[native, wasm],
                                  context=context, run=compile_real, root=project,
                                  cache_dir=project / "cache")
        assert result.status == "reused" and len(runs) == 1
        assert native.read_bytes() == native_hash and wasm.read_bytes() == wasm_hash
        assert native.stat().st_mtime_ns == native_mtime and wasm.stat().st_mtime_ns == wasm_mtime
        source.write_text('import std; fn main() { print("cache fixture two"); }\n')
        result = run_cached_stage("real", inputs=real_inputs, outputs=[native, wasm],
                                  context=context, run=compile_real, root=project,
                                  cache_dir=project / "cache")
        assert result.status == "built" and len(runs) == 2
        assert native.read_bytes() != native_hash and wasm.read_bytes() != wasm_hash
        helper.write_text('// shared support changed\n')
        assert run_cached_stage("real", inputs=real_inputs, outputs=[native, wasm],
                                context=context, run=compile_real, root=project,
                                cache_dir=project / "cache").status == "built"
        assert len(runs) == 3
        print("real Goose native/Wasm stage cache checks passed")
    finally:
        import shutil
        shutil.rmtree(project, ignore_errors=True)
    print("build cache checks passed")


if __name__ == "__main__":
    main()

#!/usr/bin/env python3
"""Execute the source-backed async dependency lessons with controlled completions."""
from pathlib import Path
import hashlib
import json
import subprocess

ROOT = Path(__file__).resolve().parents[1]
OUT = ROOT / "build/async-dependencies"
TOOL = ROOT / ".tools/goose-to-wasm-v2026.6-10-linux-x64"
CASES = ["Wrapped", "Pipeline", "Arguments", "Sequenced", "Branch", "Joined"]


def run(*args):
    subprocess.run([str(arg) for arg in args], cwd=ROOT, check=True)


def main():
    OUT.mkdir(parents=True, exist_ok=True)
    fixture = ROOT / "tests/fixtures/async-dependencies/conformance.goose.in"
    report = {"cases": [], "timingBenchmark": False}
    for index, name in enumerate(CASES):
        source = ROOT / "examples/async_dependencies" / (name + ".gsx")
        target = OUT / name.lower()
        run("scripts/gsxc", source, "--async", "--support",
            "examples/async/capabilities.goose", "--namespace",
            "dependency_model", "--out", target)
        code = fixture.read_text().replace("__TASKS__", str(ROOT / "packages/runtime/tasks"))
        code = code.replace("__CASE__", str(index))
        harness = target / "conformance.goose"
        harness.write_text(code)
        run("scripts/goose", "build", "--debug", "-o", target / "conformance", harness)
        result = subprocess.run([str(target / "conformance")], cwd=ROOT,
                                check=True, capture_output=True, text=True)
        (target / "native-output.txt").write_text(result.stdout)
        print(name + ":\n" + result.stdout, end="", flush=True)
        run(TOOL / "bin/goosew", harness, "--stdlib", TOOL / "stdlib-web",
            "-O2", "--reachable-program", "--wasm-max-pages", "256",
            "-o", target / "conformance.wasm")
        run("node", "tests/stream_reveal.mjs", target / "conformance.wasm")
        report["cases"].append({"name": name, "source": str(source.relative_to(ROOT)),
                                "sourceSha256": hashlib.sha256(source.read_bytes()).hexdigest(),
                                "native": "passed", "wasm": "passed",
                                "stdout": result.stdout})
    run("node", "tests/async_dependencies_js.mjs")
    (OUT / "report.json").write_text(json.dumps(report, indent=2) + "\n")


if __name__ == "__main__":
    main()

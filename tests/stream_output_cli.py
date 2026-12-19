#!/usr/bin/env python3
"""Focused CLI contract checks for the compiler-generated stream-output profile."""
from pathlib import Path
import shutil
import subprocess
import tempfile

ROOT = Path(__file__).resolve().parents[1]
COMPILER_ARGS = [
    "--async-view", "--stream-output",
    "--functions", str(ROOT / "examples/async/Parallel.gsx"),
    "--support", str(ROOT / "examples/streaming/support.goose"),
    "--support-namespace", "stream_model_support",
    "--namespace", "stream_model",
]
base = (ROOT / "examples/streaming/Component.gsx").read_text()
checks = []

def reject(name, source, diagnostic):
    with tempfile.TemporaryDirectory(prefix="gandr-stream-cli-") as directory:
        work = Path(directory)
        component = work / "Component.gsx"
        component.write_text(source)
        result = subprocess.run(
            [str(ROOT / "scripts/gsxc"), str(component), *COMPILER_ARGS,
             "--out", str(work / "out")],
            cwd=ROOT, text=True, capture_output=True,
        )
        assert result.returncode != 0, (name, result.stdout, result.stderr)
        assert diagnostic in result.stderr, (name, result.stderr)
    checks.append(f"reject:{name}")

reject("attributes", base.replace(
    "<h1>Streaming output</h1>", '<h1 class="x">Streaming output</h1>', 1),
    "--stream-output supports only static")
reject("output-region-capacity", 'fn App(){signal input=17;signal result=loadPair(input);return <main>'+('<p>Item</p>'*33)+'</main>;}','at most 32 output regions')
reject("Loading-without-fallback", base.replace(
    "<Metric value={first} />", "<Loading><Metric value={first} /></Loading>", 1),
    "stream Loading requires fallback=")
reject("For", base.replace(
    "<Metric value={first} />", "<For each={first}><Metric value={first} /></For>", 1),
    "--stream-output does not support keyed lists")
reject("dynamic-string", base.replace(
    "signal input = 17;", 'signal input = 17;\n    signal label = "dynamic";'
).replace("<h1>Streaming output</h1>", "<h1>{label}</h1>"),
    "--stream-output dynamic values currently require i64 or bool")

# A nontrivial expression is accepted and compiled into the generated stream;
# build and execute the real native conformance against that generated module.
accepted = base.replace("<Metric value={total} />", "<Metric value={first + second} />", 1)
out = ROOT / "build/stream-output-cli/expression"
out.mkdir(parents=True, exist_ok=True)
with tempfile.TemporaryDirectory(prefix="gandr-stream-accepted-") as directory:
    component = Path(directory) / "Component.gsx"
    component.write_text(accepted)
    subprocess.run(
        [str(ROOT / "scripts/gsxc"), str(component), *COMPILER_ARGS,
         "--out", str(out)], cwd=ROOT, check=True,
    )
conformance = out / "conformance.goose"
conformance_source = (ROOT / "examples/streaming/conformance.goose").read_text()
conformance.write_text(
    conformance_source
    .replace('from "../../packages/runtime/tasks"', f'from "{ROOT / "packages/runtime/tasks"}"')
    .replace('from "../../packages/runtime/output"', f'from "{ROOT / "packages/runtime/output"}"')
)
native = out / "conformance"
subprocess.run([
    str(ROOT / "scripts/goose"), "build", "--debug", "--stdlib",
    str(ROOT / ".tools/goose-v2026.6-linux-x64/stdlib"), "-o", str(native),
    str(conformance),
], cwd=out, check=True)
run = subprocess.run([str(native)], cwd=out, text=True, capture_output=True, check=True)
assert "PASS generated output stream" in run.stdout, run.stdout
checks.append("accept:general-expression-native-conformance")

log = ROOT / "build/stream-output-cli/checks.log"
log.parent.mkdir(parents=True, exist_ok=True)
log.write_text("\n".join(f"PASS {check}" for check in checks) + "\n")
print(f"{len(checks)} stream-output CLI checks passed; log: {log}")

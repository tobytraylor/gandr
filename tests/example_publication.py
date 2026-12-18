"""Mutation checks for atomic example publication in an isolated checkout."""
import json
import shutil
import subprocess
import tempfile
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
PUBLISHER = ROOT / "build/gsexamples"


def prepare() -> Path:
    if not PUBLISHER.is_file():
        raise AssertionError("build/gsexamples is missing; build the publisher first")
    tmp = Path(tempfile.mkdtemp(prefix="gandr-example-publication-"))
    for name in ("bindings", "docs", "examples", "scripts", "src", "tests", "tools", "website"):
        (tmp / name).symlink_to(ROOT / name, target_is_directory=True)
    (tmp / "build").mkdir()
    for name in ("doc-examples", "example-verification", "component_callbacks"):
        shutil.copytree(ROOT / "build" / name, tmp / "build" / name)
    for receipt_path in (tmp / "build/example-verification").glob("*.json"):
        receipt = json.loads(receipt_path.read_text())
        if receipt.get("version") != 2: continue
        for entry in receipt["examples"]:
            for item in [entry["sourcePlan"], *entry["artifacts"]]:
                destination = tmp / item["path"]
                destination.parent.mkdir(parents=True, exist_ok=True)
                shutil.copy2(ROOT / item["path"], destination)
    return tmp


def run(tmp: Path):
    return subprocess.run([str(PUBLISHER)], cwd=tmp, text=True, capture_output=True)


def assert_rejected_without_overwrite(mutate):
    tmp = prepare()
    try:
        output = tmp / "build/site-examples"
        output.mkdir()
        baseline = run(tmp)
        assert baseline.returncode == 0, baseline.stdout + baseline.stderr
        sentinel = output / "sentinel"
        sentinel.write_text("previous publication\n")
        prior_manifest = (output / "manifest.json").read_bytes()
        prior_display = (output / "examples.gsx").read_bytes()
        mutate(tmp)
        result = run(tmp)
        assert result.returncode != 0, result.stdout + result.stderr
        assert sentinel.read_text() == "previous publication\n"
        assert (output / "manifest.json").read_bytes() == prior_manifest
        assert (output / "examples.gsx").read_bytes() == prior_display
    finally:
        shutil.rmtree(tmp)


def mutate_artifact(tmp: Path):
    artifact = tmp / "build/component_callbacks/callbacks.wasm"
    artifact.write_bytes(artifact.read_bytes() + b"mutation\n")


def mutate_deleted_artifact(tmp: Path):
    (tmp / "build/component_callbacks/callbacks.wasm").unlink()


def mutate_failed_test(tmp: Path):
    receipt = tmp / "build/example-verification/callbacks.json"
    value = json.loads(receipt.read_text())
    value["examples"][0]["tests"][0]["status"] = "failed"
    receipt.write_text(json.dumps(value) + "\n")


def mutate_wrong_target(tmp: Path):
    receipt = tmp / "build/example-verification/callbacks.json"
    value = json.loads(receipt.read_text())
    value["examples"][0]["tests"][0]["target"] = "other"
    receipt.write_text(json.dumps(value) + "\n")


for mutation in (mutate_artifact, mutate_deleted_artifact, mutate_failed_test, mutate_wrong_target):
    assert_rejected_without_overwrite(mutation)
print("example publication mutation checks passed")

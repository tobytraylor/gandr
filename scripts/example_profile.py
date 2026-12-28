#!/usr/bin/env python3
"""B001 orchestration for canonical Goose-written verification plans.

This module deliberately contains orchestration only.  Profile selection,
field policy, declared-input discovery, and semantic validation remain in the
Goose implementation behind ``scripts/gsexamples``.
"""
from __future__ import annotations

import json
import os
import os
from pathlib import Path
import subprocess
import tempfile
from typing import Any


class ProfilePlanError(RuntimeError):
    """The canonical plan changed or could not be consumed safely."""


def _emit(root: Path, profile_id: str) -> tuple[bytes, dict[str, Any]]:
    command = [str(root / "scripts/gsexamples"), "--verification-plan", profile_id]
    completed = subprocess.run(command, cwd=root, check=True, capture_output=True)
    raw = completed.stdout
    try:
        parsed = json.loads(raw)
    except (UnicodeDecodeError, json.JSONDecodeError) as exc:
        raise ProfilePlanError("gsexamples returned non-JSON verification output") from exc
    if not isinstance(parsed, dict):
        raise ProfilePlanError("verification plan must be a JSON object")
    if parsed.get("format") != 1 or parsed.get("id") != profile_id or parsed.get("coverage") != "declared-source-inputs":
        raise ProfilePlanError("verification plan identity, format or coverage is unsupported")
    return raw, parsed


def capture(root: Path, profile_id: str) -> tuple[bytes, dict[str, Any]]:
    """Capture the canonical raw plan and its parsed view before a build."""
    return _emit(root, profile_id)



def output_path(root: Path, plan: dict[str, Any], field: str) -> Path:
    """Check ownership of generated paths before any builder writes them."""
    value = plan.get(field)
    if not isinstance(value, str):
        raise ProfilePlanError(f"canonical plan is missing {field}")
    relative = Path(value)
    if relative.is_absolute() or ".." in relative.parts or not relative.parts or relative.parts[0] != "build":
        raise ProfilePlanError(f"canonical {field} must be a relative build/ path")
    path = root / relative
    for candidate in (path, *path.parents):
        if candidate.is_symlink():
            raise ProfilePlanError(f"generated output path must not contain symlinks: {candidate}")
        if candidate == root:
            break
    return path


def finish(root: Path, profile_id: str, before_raw: bytes, plan: dict[str, Any]) -> None:
    """Re-emit after success, then atomically publish the unchanged raw plan.

    No marker is removed or replaced when the build or re-emission fails.  The
    caller invokes this only after all build steps have succeeded.
    """
    after_raw, after = _emit(root, profile_id)
    if after_raw != before_raw or after != plan:
        raise ProfilePlanError(
            "canonical verification plan changed during the build; refusing marker"
        )
    out = output_path(root, plan, "out")
    out.mkdir(parents=True, exist_ok=True)
    marker = out / "source-inputs.json"
    if marker.is_symlink():
        raise ProfilePlanError("source-input marker must not be a symlink")
    if marker.is_file() and marker.read_bytes() == before_raw:
        return
    # Named temporary file in the destination makes os.replace atomic and
    # leaves a pre-existing source-inputs.json intact on every failure path.
    fd, temporary = tempfile.mkstemp(prefix=".source-inputs.", suffix=".tmp", dir=out)
    try:
        with os.fdopen(fd, "wb") as stream:
            stream.write(before_raw)
            stream.flush()
            os.fsync(stream.fileno())
        os.replace(temporary, marker)
    except BaseException:
        try:
            os.unlink(temporary)
        except FileNotFoundError:
            pass
        raise


def build_test_fixtures() -> bool:
    """Website producer subprocesses need served artifacts, not test binaries."""
    return os.environ.get("GANDR_WEBSITE_ARTIFACTS_ONLY") != "1"

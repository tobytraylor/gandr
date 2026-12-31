#!/usr/bin/env python3
"""Conservative, content-addressed stage cache for Gandr build orchestration.

The cache records output hashes; it does not copy artifacts or infer a dependency
graph. Callers must declare every source, support file, compiler/runtime input,
and option that can affect a stage. A directory input is recursively hashed, so
declaring a source/library root is a safe first slice when import discovery is
not available.
"""
from __future__ import annotations

from dataclasses import dataclass
import hashlib
import json
import os
from pathlib import Path
import re
import tempfile
from typing import Callable, Iterable, Mapping, Sequence


FORMAT = 1
_STAGE = re.compile(r"^[A-Za-z0-9._-]+$")


@dataclass(frozen=True)
class StageResult:
    stage: str
    status: str                 # "built" or "reused"
    reason: str
    key: str
    outputs: tuple[str, ...]

    def report(self) -> dict[str, object]:
        return {"stage": self.stage, "status": self.status, "reason": self.reason,
                "key": self.key, "outputs": list(self.outputs)}


def _canonical(value: object) -> object:
    if isinstance(value, Mapping):
        return {str(k): _canonical(value[k]) for k in sorted(value, key=lambda x: str(x))}
    if isinstance(value, (list, tuple)):
        return [_canonical(item) for item in value]
    if isinstance(value, Path):
        return str(value)
    if isinstance(value, (str, int, float, bool)) or value is None:
        return value
    raise TypeError(f"unsupported cache context value: {type(value).__name__}")


def _relative(path: Path, root: Path) -> str:
    try:
        return path.resolve().relative_to(root.resolve()).as_posix()
    except ValueError as error:
        raise ValueError(f"cache path is outside project root: {path}") from error


def _identity(path: Path, root: Path) -> str:
    """Return a stable project-relative or explicitly external identity."""
    try:
        return _relative(path, root)
    except ValueError:
        return "@external/" + path.as_posix()


def _digest_file(path: Path) -> str:
    digest = hashlib.sha256()
    with path.open("rb") as stream:
        for block in iter(lambda: stream.read(1024 * 1024), b""):
            digest.update(block)
    return digest.hexdigest()


def _snapshot(paths: Iterable[Path], root: Path, *, digest_file: Callable[[Path], str] = _digest_file) -> dict[str, str]:
    entries: dict[str, str] = {}
    for raw in paths:
        path = Path(raw)
        if not path.is_absolute():
            path = root / path
        path = path.resolve()
        if path.is_file():
            entries[_identity(path, root)] = digest_file(path)
        elif path.is_dir():
            entries[_identity(path, root) + "/"] = "directory"
            files = sorted(item for item in path.rglob("*") if item.is_file())
            for item in files:
                entries[_identity(item, root)] = digest_file(item)
        else:
            raise FileNotFoundError(f"declared cache input is missing: {path}")
    return entries


def _output_hashes(paths: Sequence[Path], root: Path, directories: frozenset[Path] = frozenset()) -> dict[str, str]:
    result: dict[str, str] = {}
    for path in paths:
        if path in directories:
            if not path.is_dir():
                raise FileNotFoundError(f"stage output directory is missing: {path}")
            # A generated directory is an output tree: additions, removals,
            # bytes and executable bits all affect its identity.
            tree = {}
            for child in sorted(path.rglob("*")):
                if child.is_symlink():
                    raise ValueError(f"stage output tree contains a symlink: {child}")
                if child.is_file():
                    tree[child.relative_to(path).as_posix()] = [
                        _digest_file(child), child.stat().st_mode & 0o111]
            data = json.dumps(tree, sort_keys=True, separators=(",", ":")).encode()
            result[_relative(path, root)] = "directory:" + hashlib.sha256(data).hexdigest()
        elif path.is_file():
            result[_relative(path, root)] = _digest_file(path)
        else:
            raise FileNotFoundError(f"stage output is missing: {path}")
    return result


def _atomic_json(path: Path, value: object) -> None:
    path.parent.mkdir(parents=True, exist_ok=True)
    fd, temporary = tempfile.mkstemp(prefix=f".{path.name}.", dir=path.parent)
    try:
        with os.fdopen(fd, "w", encoding="utf-8") as stream:
            json.dump(value, stream, indent=2, sort_keys=True)
            stream.write("\n")
            stream.flush()
            os.fsync(stream.fileno())
        os.replace(temporary, path)
    finally:
        try:
            os.unlink(temporary)
        except FileNotFoundError:
            pass


def run_cached_stage(
    stage: str,
    *,
    inputs: Iterable[Path],
    outputs: Iterable[Path],
    context: Mapping[str, object],
    run: Callable[[], None],
    root: Path = Path.cwd(),
    cache_dir: Path = Path("build/cache/stages"),
    version: int = FORMAT,
    force: bool = False,
    output_dirs: Iterable[Path] = (),
    input_digest: Callable[[Path], str] = _digest_file,
) -> StageResult:
    """Run a stage only when its declared inputs or outputs changed.

    `inputs` should include source/support roots and all compiler/runtime/toolchain
    files. `context` should include profile, compiler flags, tool versions and
    external options. `run` owns the actual build and must write every output.
    outputs declares files; output_dirs explicitly declares generated trees, so
    existing file-output checks stay strict. Directory identities include
    their file inventory, bytes and executable bits. force=True executes even
    with a valid entry and refreshes the same cache identity.
    The callback is never called for a valid cache entry unless forced. Inputs are snapshotted
    before and after the callback; a concurrent edit rejects the stage and does
    not publish metadata.
    input_digest may reuse content already checked by this invocation. Closing
    input snapshots always read bytes afresh, including on a cache hit.
    """
    root = Path(root).resolve()
    cache_dir = Path(cache_dir)
    if not cache_dir.is_absolute():
        cache_dir = root / cache_dir
    if not _STAGE.fullmatch(stage):
        raise ValueError(f"invalid cache stage name: {stage!r}")
    input_paths = tuple(Path(item) for item in inputs)
    output_paths = tuple((Path(item) if Path(item).is_absolute() else root / Path(item)).resolve()
                         for item in outputs)
    directory_paths = tuple((Path(item) if Path(item).is_absolute() else root / Path(item)).resolve()
                            for item in output_dirs)
    directory_set = frozenset(directory_paths)
    output_paths = (*output_paths, *directory_paths)
    if len(set(output_paths)) != len(output_paths):
        raise ValueError("a cached stage cannot declare the same output twice")
    for output in output_paths:
        try:
            output.relative_to(root)
        except ValueError as error:
            raise ValueError(f"stage output is outside project root: {output}") from error
    if not output_paths:
        raise ValueError("a cached stage must declare at least one output")
    input_snapshot = _snapshot(input_paths, root, digest_file=input_digest)
    output_names = tuple(_relative(item, root) for item in output_paths)
    key_payload = {"format": version, "stage": stage, "inputs": input_snapshot,
                   "outputs": output_names, "context": _canonical(context)}
    if directory_paths:
        key_payload["outputDirectories"] = tuple(_relative(item, root) for item in directory_paths)
    key_bytes = json.dumps(key_payload, sort_keys=True, separators=(",", ":")).encode()
    key = hashlib.sha256(key_bytes).hexdigest()
    marker = cache_dir / f"{stage}.json"
    miss_reason = "cache-entry-missing"
    try:
        record = json.loads(marker.read_text(encoding="utf-8"))
        if not isinstance(record, dict):
            miss_reason = "cache-entry-invalid"
        elif record.get("format") != version:
            miss_reason = "cache-format-changed"
        elif record.get("inputs") != input_snapshot:
            miss_reason = "declared-input-changed"
        elif record.get("context") != _canonical(context):
            miss_reason = "build-context-changed"
        elif not isinstance(record.get("outputs"), dict):
            miss_reason = "cache-entry-invalid"
        elif tuple(record["outputs"].keys()) != output_names:
            miss_reason = "declared-output-changed"
        elif record.get("key") != key:
            miss_reason = "cache-key-changed"
        else:
            # The declaration and build context match.  If the marker's
            # output digest does not, the developer changed or removed a
            # generated file outside the orchestrator.
            miss_reason = "output-changed"
        recorded_outputs = record.get("outputs")
        if (isinstance(record, dict) and isinstance(recorded_outputs, dict)
                and record.get("format") == version and record.get("key") == key
                and record.get("inputs") == input_snapshot
                and recorded_outputs.keys() == set(output_names)):
            expected = recorded_outputs
            try:
                actual = _output_hashes(output_paths, root, directory_set)
            except FileNotFoundError:
                miss_reason = "output-missing"
                actual = {}
            # Close the small race between the initial input snapshot and the
            # output verification. A source edit during this window must force
            # a build rather than returning a stale hit.
            if not force and actual == expected and _snapshot(input_paths, root) == input_snapshot:
                return StageResult(stage, "reused", "inputs-and-outputs-unchanged", key, output_names)
            if actual == expected:
                miss_reason = "input-changed-during-check"
    except (OSError, ValueError, KeyError, TypeError, AttributeError):
        if not marker.exists():
            miss_reason = "cache-entry-missing"
        elif miss_reason == "cache-entry-missing":
            miss_reason = "cache-entry-invalid"

    if force:
        miss_reason = "forced"
    run()
    after = _snapshot(input_paths, root)
    if after != input_snapshot:
        raise RuntimeError(f"stage inputs changed during build: {stage}")
    actual_outputs = _output_hashes(output_paths, root, directory_set)
    _atomic_json(marker, {"format": version, "stage": stage, "key": key,
                          "inputs": input_snapshot, "outputs": actual_outputs,
                          "context": _canonical(context)})
    return StageResult(stage, "built", miss_reason, key, output_names)

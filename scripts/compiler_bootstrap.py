#!/usr/bin/env python3
"""Coordinate native tool creation; application/compiler semantics stay in Goose."""
from __future__ import annotations

import argparse
import fcntl
import hashlib
import json
import os
from pathlib import Path
import shutil
import shlex
import signal
import stat
import subprocess
import sys
import tempfile
import time

FORMAT = 3


class Interrupted(Exception):
    def __init__(self, signum: int):
        self.status = 128 + signum


def absolute(path: Path) -> Path:
    return Path(os.path.abspath(path))


def reject_links(path: Path) -> None:
    for candidate in (path, *path.parents):
        if candidate.is_symlink():
            raise ValueError(f"bootstrap paths must not contain symlinks: {candidate}")


def regular(path: Path, *, missing: bool = False) -> bool:
    try:
        mode = path.lstat().st_mode
    except FileNotFoundError:
        if missing:
            return False
        raise
    if not stat.S_ISREG(mode):
        raise ValueError(f"bootstrap file must be regular: {path}")
    return True


def digest(path: Path) -> str:
    regular(path)
    result = hashlib.sha256()
    with path.open("rb") as stream:
        for block in iter(lambda: stream.read(1024 * 1024), b""):
            result.update(block)
    return result.hexdigest()


def snapshot(items: list[Path]) -> dict[str, str]:
    result = {}
    for raw in items:
        path = absolute(raw)
        reject_links(path)
        if path.is_dir():
            result[str(path) + "/"] = "directory"
            for child in sorted(path.rglob("*")):
                if child.is_symlink():
                    raise ValueError(f"bootstrap input symlinks are unsupported: {child}")
                if child.is_dir():
                    result[str(child) + "/"] = "directory"
                else:
                    result[str(child)] = digest(child)
        else:
            result[str(path)] = digest(path)
    return result


def atomic_json(path: Path, value: dict) -> None:
    descriptor, temporary = tempfile.mkstemp(prefix=f".{path.name}.", dir=path.parent)
    try:
        with os.fdopen(descriptor, "w", encoding="utf-8") as stream:
            json.dump(value, stream, sort_keys=True, indent=2)
            stream.write("\n")
            stream.flush()
            os.fsync(stream.fileno())
        os.replace(temporary, path)
    finally:
        Path(temporary).unlink(missing_ok=True)


def stop_group(child: subprocess.Popen) -> None:
    # The build gets its own process group. End descendants as well as its
    # immediate driver; a canceled compiler must not outlive its bootstrap.
    try:
        os.killpg(child.pid, signal.SIGTERM)
    except ProcessLookupError:
        pass
    try:
        child.wait(timeout=1)
    except subprocess.TimeoutExpired:
        pass
    finally:
        try:
            os.killpg(child.pid, signal.SIGKILL)
        except ProcessLookupError:
            pass
        child.wait()


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--output", type=Path, required=True)
    parser.add_argument("--input", type=Path, action="append", required=True)
    parser.add_argument("--tool", type=Path, action="append", default=[])
    parser.add_argument("--checked-opt", action="store_true", help="Explicitly select the checked C-O2 tool profile (the default for Goose tool builds)")
    parser.add_argument("command", nargs=argparse.REMAINDER)
    args = parser.parse_args()
    if not args.command or args.command[0] != "--":
        parser.error("a build command is required after --")
    command = args.command[1:]
    # Every first-party native Goose tool uses checked optimized C by default.
    # Keep this generic helper usable by non-Goose fixture builders and respect
    # an explicitly selected compiler (for example a sanitizer wrapper).
    goose_tool_build = "build" in command and "--debug" in command and any(str(arg).endswith(".goose") for arg in command)
    checked_optimization = args.checked_opt or (goose_tool_build and "--cc" not in command)
    if command.count("{output}") != 1:
        parser.error("the build command must contain exactly one standalone {output} argument")

    target = absolute(args.output)
    metadata = target.with_name(target.name + ".bootstrap.json")
    lock_path = target.with_name(target.name + ".lock")
    inputs = [*args.input, *args.tool, Path(__file__)]
    context = None
    wrapper = None
    wrapper_bytes = b""
    if checked_optimization:
        if "--debug" not in command or "--cc" in command:
            parser.error("--checked-opt requires --debug and owns the C compiler selection")
        probe = subprocess.run([command[0], "toolchain", "--json"], capture_output=True, text=True)
        if probe.returncode:
            raise ValueError("cannot select checked compiler toolchain: " + probe.stderr.strip())
        try:
            cc = json.loads(probe.stdout)["cc"]
            if cc["style"] != "cc" or cc["name"] not in {"gcc", "clang"}:
                raise ValueError("checked tool optimization requires GCC or Clang")
            real_cc = Path(cc["path"]).resolve(strict=True)
        except (KeyError, TypeError, json.JSONDecodeError) as error:
            raise ValueError("invalid native toolchain report") from error
        inputs.append(real_cc)
        context = {"profile": "checked-O2-v1", "cc": cc, "realCompiler": str(real_cc), "extraFlags": ["-O2"]}
        wrapper = target.with_name(target.name + ".checked-cc")
        wrapper_bytes = ("#!/bin/sh\nexec " + shlex.quote(str(real_cc)) + ' "$@" -O2\n').encode()
        command = [*command, "--cc", str(wrapper)]
    for source in inputs:
        path = absolute(source)
        if path == target or (path.is_dir() and target.is_relative_to(path)):
            parser.error("bootstrap outputs must be outside declared input files/directories")

    def check_outputs() -> None:
        for path in (target, metadata, lock_path, *([wrapper] if wrapper else [])):
            reject_links(path)
            regular(path, missing=True)

    check_outputs()
    target.parent.mkdir(parents=True, exist_ok=True)
    interrupted = 0

    def on_signal(signum, _frame):
        nonlocal interrupted
        # Do not raise inside Popen's spawn handshake: retain its PID so the
        # normal cleanup can always terminate and reap the owned build.
        if not interrupted:
            interrupted = signum

    def check_interruption() -> None:
        if interrupted:
            raise Interrupted(interrupted)

    previous = {number: signal.signal(number, on_signal)
                for number in (signal.SIGINT, signal.SIGTERM)}
    try:
        descriptor = os.open(lock_path, os.O_CREAT | os.O_RDWR | os.O_NOFOLLOW, 0o600)
        with os.fdopen(descriptor, "r+") as lock:
            while True:
                check_interruption()
                try:
                    fcntl.flock(lock, fcntl.LOCK_EX | fcntl.LOCK_NB)
                    break
                except BlockingIOError:
                    time.sleep(0.02)
            check_outputs()
            before = snapshot(inputs)
            check_interruption()
            try:
                # Oversized/corrupt metadata is a cache miss, not a reason to
                # discard the previous executable or read an unbounded file.
                record = (json.loads(metadata.read_text())
                          if metadata.stat().st_size <= 4 * 1024 * 1024 else {})
            except (OSError, ValueError, RecursionError):
                record = {}
            if not isinstance(record, dict):
                record = {}
            fresh = (record.get("format") == FORMAT and record.get("inputs") == before
                     and record.get("command") == command
                     and record.get("buildContext") == context
                     and target.is_file() and target.stat().st_size > 0
                     and os.access(target, os.X_OK) and record.get("output") == digest(target))
            check_interruption()
            if fresh:
                return 0

            if wrapper:
                descriptor, name = tempfile.mkstemp(prefix=".checked-cc-", dir=target.parent)
                try:
                    with os.fdopen(descriptor, "wb") as stream:
                        stream.write(wrapper_bytes)
                        stream.flush()
                        os.fsync(stream.fileno())
                    os.chmod(name, 0o755)
                    os.replace(name, wrapper)
                finally:
                    Path(name).unlink(missing_ok=True)

            directory = Path(tempfile.mkdtemp(prefix=f".{target.name}.bootstrap-", dir=target.parent))
            temporary = directory / target.name
            child = None
            try:
                check_interruption()
                expanded = [str(temporary) if part == "{output}" else part for part in command]
                child = subprocess.Popen(expanded, start_new_session=True)
                while True:
                    check_interruption()
                    try:
                        status = child.wait(timeout=0.05)
                        break
                    except subprocess.TimeoutExpired:
                        pass
                check_interruption()
                if status:
                    return status if status > 0 else 128 - status
                regular(temporary)
                if temporary.stat().st_size == 0 or not os.access(temporary, os.X_OK):
                    raise ValueError("bootstrap command did not create a nonempty executable output")
                after = snapshot(inputs)
                check_interruption()
                if after != before:
                    raise ValueError("bootstrap inputs changed during compiler build")
                if wrapper and wrapper.read_bytes() != wrapper_bytes:
                    raise ValueError("checked compiler wrapper changed during build")
                output_hash = digest(temporary)
                check_outputs()
                check_interruption()
                # Executable replacement is the commit point. Receipt failure
                # leaves a valid new executable; a subsequent call rebuilds
                # because the previous receipt does not match its bytes.
                os.replace(temporary, target)
                atomic_json(metadata, {"format": FORMAT, "inputs": after,
                                       "output": output_hash, "command": command, "buildContext": context})
                return 0
            finally:
                if child is not None:
                    stop_group(child)
                shutil.rmtree(directory)
    except Interrupted as error:
        return error.status
    finally:
        for number, handler in previous.items():
            signal.signal(number, handler)


if __name__ == "__main__":
    try:
        raise SystemExit(main())
    except (OSError, ValueError) as error:
        print(f"compiler bootstrap: {error}", file=sys.stderr)
        raise SystemExit(1)

#!/usr/bin/env python3
"""Verify compiler-embedded guidance cards without a project or checkout.

The test deliberately invokes a copied compiler from an empty temporary
directory. The card service must be self-contained in the executable; source
documentation, SDK environment variables, Python, Node and a project must not
be required at query time.
"""
from __future__ import annotations

import hashlib
import json
import os
from pathlib import Path
import shutil
import subprocess
import tempfile


ROOT = Path(__file__).resolve().parents[1]
OUT = ROOT / "build/compiler-guides-check"


def digest(data: bytes) -> str:
    return hashlib.sha256(data).hexdigest()


def compiler_path() -> Path:
    candidates = []
    explicit = os.environ.get("GANDR_GUIDE_COMPILER")
    if explicit:
        candidates.append(Path(explicit))
    sdk = os.environ.get("GANDR_GUIDE_SDK")
    if sdk:
        base = Path(sdk)
        candidates.extend((base / "bin/gsxc", base / "gsxc"))
    candidates.extend((ROOT / "build/gsxc", ROOT / "build/tool-dist/bin/gsxc"))
    for candidate in candidates:
        if candidate.is_file() and os.access(candidate, os.X_OK):
            return candidate.resolve()
    raise AssertionError("no compiler found; set GANDR_GUIDE_COMPILER or GANDR_GUIDE_SDK")


def sdk_paths() -> tuple[Path, Path] | None:
    sdk = os.environ.get("GANDR_GUIDE_SDK")
    if not sdk:
        return None
    root = Path(sdk).resolve()
    gandr_candidates = (root / "gandr", root / "bin/gandr")
    gsxc_candidates = (root / "bin/gsxc", root / "gsxc")
    gandr = next((path for path in gandr_candidates if path.is_file() and os.access(path, os.X_OK)), None)
    gsxc = next((path for path in gsxc_candidates if path.is_file() and os.access(path, os.X_OK)), None)
    if gandr is None or gsxc is None:
        raise AssertionError(f"GANDR_GUIDE_SDK is missing gandr and/or gsxc: {root}")
    return gandr, gsxc


def clean_env(hostile_sdk_version: str | None = None, path: str = "") -> dict[str, str]:
    env = {
        key: value
        for key, value in os.environ.items()
        if key not in {
            "GANDR_HOME", "GANDR_SDK", "GANDR_SDK_VERSION", "GANDR_PROJECT_ROOT",
            "GANDR_REPO_ROOT", "GANDR_TEMPLATE_ROOT", "GANDR_GUIDE_COMPILER",
            "GANDR_GUIDE_SDK", "GANDR_SOURCE_ROOT", "GANDR_GSXC",
        }
    }
    env["PATH"] = path
    if hostile_sdk_version is not None:
        env["GANDR_SDK_VERSION"] = hostile_sdk_version
    return env


def run(
    binary: Path,
    cwd: Path,
    *args: str,
    json_error: bool = False,
    hostile_sdk_version: str | None = None,
) -> subprocess.CompletedProcess[bytes]:
    # An empty PATH proves that card lookup does not launch an auxiliary tool.
    env = clean_env(hostile_sdk_version)
    command = [str(binary), "--guide", *args]
    if json_error:
        command.append("--json")
    return subprocess.run(command, cwd=cwd, env=env, stdout=subprocess.PIPE, stderr=subprocess.PIPE, timeout=20)


def run_sdk(binary: Path, cwd: Path, *args: str, path: str) -> subprocess.CompletedProcess[bytes]:
    # Keep only the shell helpers required by the launcher. The guide fast path
    # must not inspect VERSION, docs, toolchains, or the project environment.
    return subprocess.run(
        [str(binary), "guide", *args],
        cwd=cwd,
        env=clean_env(path=path),
        stdout=subprocess.PIPE,
        stderr=subprocess.PIPE,
        timeout=20,
    )


def snapshot(directory: Path) -> dict[str, str]:
    return {
        path.relative_to(directory).as_posix(): digest(path.read_bytes())
        for path in directory.rglob("*")
        if path.is_file()
    }


def generated_cards() -> tuple[Path, dict]:
    generated = ROOT / "build/compiler-guides"
    manifest_path = generated / "manifest.json"
    assert manifest_path.is_file(), f"missing generated guide manifest: {manifest_path}"
    manifest = json.loads(manifest_path.read_text())
    assert manifest.get("format") == 1
    assert len(manifest.get("compilerBuildId", "")) == 64
    assert len(manifest.get("guideSetHash", "")) == 64
    assert generated.joinpath("guide_data.goose").is_file()
    assert generated.joinpath("examples.json").is_file()
    cards = generated / "cards"
    assert cards.is_dir()
    return generated, manifest


def isolated_guide(binary: Path, *args: str) -> subprocess.CompletedProcess[bytes]:
    bwrap = shutil.which("bwrap")
    assert bwrap, "GANDR_GUIDE_ISOLATE=1 requires bubblewrap"
    command = [
        bwrap,
        "--unshare-all",
        "--die-with-parent",
        "--ro-bind", "/usr", "/usr",
        "--symlink", "usr/lib", "/lib",
        "--symlink", "usr/lib64", "/lib64",
        "--dir", "/etc",
        "--ro-bind", "/etc/ld.so.cache", "/etc/ld.so.cache",
        "--dir", "/tmp",
        "--proc", "/proc",
        "--dev", "/dev",
        "--chdir", "/tmp",
        "--clearenv",
        "--ro-bind", str(binary), "/compiler",
        "--setenv", "PATH", "",
        "--", "/compiler", "--guide", *args,
    ]
    return subprocess.run(command, stdout=subprocess.PIPE, stderr=subprocess.PIPE, timeout=20)


def verify_isolation(binary: Path, generated: Path, manifest: dict, topics: list[dict]) -> dict:
    index = isolated_guide(binary, "list", "--json")
    assert index.returncode == 0, index.stderr.decode(errors="replace")
    index_json = json.loads(index.stdout)
    assert index_json["schemaVersion"] == 1
    assert index_json["kind"] == "index"
    assert index_json["compilerBuildId"] == manifest["compilerBuildId"]
    assert index_json["guideSetHash"] == manifest["guideSetHash"]
    assert [topic["id"] for topic in index_json["topics"]] == [topic["id"] for topic in topics]
    for topic in topics:
        result = isolated_guide(binary, "--json", topic["id"])
        assert result.returncode == 0, result.stderr.decode(errors="replace")
        payload = json.loads(result.stdout)
        assert payload["schemaVersion"] == 1
        assert payload["kind"] == "card"
        assert payload["compilerBuildId"] == manifest["compilerBuildId"]
        assert payload["guideSetHash"] == manifest["guideSetHash"]
        assert payload["topic"]["id"] == topic["id"]
        expected = (generated / "cards" / f"{topic['id']}.md").read_bytes()
        assert payload["body"].encode() == expected
        assert payload["topic"]["bytes"] == len(expected)
        assert payload["topic"]["sha256"] == digest(expected)
    unknown = isolated_guide(binary, "does-not-exist", "--json")
    assert unknown.returncode == 2
    error = json.loads(unknown.stderr)
    assert error["schemaVersion"] == 1
    assert error["compilerBuildId"] == manifest["compilerBuildId"]
    assert error["guideSetHash"] == manifest["guideSetHash"]
    assert error["kind"] == "error"
    assert error["error"]["code"] == "unknown-topic"
    return {"enabled": True, "topics": len(topics), "checkoutUnavailable": True}


def main() -> None:
    binary = compiler_path()
    generated, manifest = generated_cards()
    generated_before = snapshot(generated)
    topics = manifest.get("topics", [])
    assert topics, "generated guide index is empty"
    by_id = {topic["id"]: topic for topic in topics}
    assert len(by_id) == len(topics), "duplicate embedded guide topic"
    for topic in topics:
        assert topic["id"] and topic["title"] and topic["summary"]
        assert isinstance(topic.get("profiles"), list)
        assert topic["bytes"] <= topic.get("maxBytes", topic["bytes"])
        card = generated / "cards" / f"{topic['id']}.md"
        assert card.is_file(), card
        body = card.read_bytes()
        assert len(body) == topic["bytes"]
        assert digest(body) == topic["sha256"]

    OUT.mkdir(parents=True, exist_ok=True)
    isolation_report = None
    with tempfile.TemporaryDirectory(prefix="gandr-guide-", dir=OUT) as raw:
        work = Path(raw)
        copied = work / "gsxc"
        shutil.copy2(binary, copied)
        copied.chmod(0o755)
        compiler_before = digest(copied.read_bytes())
        query_before = snapshot(work)

        index = run(copied, work, "list", "--json")
        assert index.returncode == 0, index.stderr.decode(errors="replace")
        index_json = json.loads(index.stdout)
        assert index_json["schemaVersion"] == 1
        assert index_json["kind"] == "index"
        assert index_json["compilerBuildId"] == manifest["compilerBuildId"]
        assert index_json["guideSetHash"] == manifest["guideSetHash"]
        assert [topic["id"] for topic in index_json["topics"]] == [topic["id"] for topic in topics]

        default = run(copied, work)
        assert default.returncode == 0, default.stderr.decode(errors="replace")
        assert default.stdout == (generated / "cards/start.md").read_bytes()

        selected_id = topics[0]["id"]
        # Exercise the other accepted option order (`--json` before the topic).
        selected = run(copied, work, "--json", selected_id)
        assert selected.returncode == 0, selected.stderr.decode(errors="replace")
        selected_json = json.loads(selected.stdout)
        assert selected_json["kind"] == "card"
        assert selected_json["topic"]["id"] == selected_id
        assert selected_json["body"].encode() == (generated / "cards" / f"{selected_id}.md").read_bytes()
        assert selected_json["topic"]["sha256"] == digest(selected_json["body"].encode())

        hostile = run(
            copied,
            work,
            selected_id,
            "--json",
            hostile_sdk_version="hostile-sdk-version-that-must-not-replace-embedded-id",
        )
        assert hostile.returncode == 0
        hostile_json = json.loads(hostile.stdout)
        assert hostile_json["compilerBuildId"] == manifest["compilerBuildId"]
        assert hostile_json["guideSetHash"] == manifest["guideSetHash"]

        unknown = run(copied, work, "does-not-exist", json_error=True)
        assert unknown.returncode == 2
        error = json.loads(unknown.stderr)
        assert error["schemaVersion"] == 1
        assert error["compilerBuildId"] == manifest["compilerBuildId"]
        assert error["guideSetHash"] == manifest["guideSetHash"]
        assert error["kind"] == "error"
        assert error["error"]["code"] == "unknown-topic"
        assert "does-not-exist" in error["error"]["message"]
        assert "available topics:" in error["error"]["message"]
        assert all(topic["id"] in error["error"]["message"] for topic in topics)

        bad_flag = run(copied, work, "--not-a-guide-option", json_error=True)
        assert bad_flag.returncode == 2
        bad_json = json.loads(bad_flag.stderr)
        assert bad_json["kind"] == "error"
        assert bad_json["error"]["code"] == "invalid-arguments"
        for arguments in [("--json", "--json"), ("start", "profiles"), ("start", "--out", "should-not-exist")]:
            rejected = run(copied, work, *arguments, json_error=True)
            assert rejected.returncode == 2
            assert json.loads(rejected.stderr)["error"]["code"] == "invalid-arguments"
        assert snapshot(work) == query_before, "guide queries wrote files"

        sdk = sdk_paths()
        sdk_report = None
        if sdk is not None:
            sdk_gandr, sdk_gsxc = sdk
            minimal_bin = work / "minimal-bin"
            minimal_bin.mkdir()
            for name in ("bash", "dirname"):
                helper = shutil.which(name)
                assert helper, f"missing shell helper for SDK relocation test: {name}"
                (minimal_bin / name).symlink_to(helper)
            # Test the launcher once in the stricter two-file relocation; a
            # second pass against the complete SDK adds no distinct coverage.
            relocated = work / "relocated-sdk"
            (relocated / "bin").mkdir(parents=True)
            shutil.copy2(sdk_gandr, relocated / "gandr")
            shutil.copy2(sdk_gsxc, relocated / "bin/gsxc")
            (relocated / "gandr").chmod(0o755)
            (relocated / "bin/gsxc").chmod(0o755)
            relocated_index = run_sdk(relocated / "gandr", work, "list", "--json", path=str(minimal_bin))
            assert relocated_index.returncode == 0, relocated_index.stderr.decode(errors="replace")
            relocated_json = json.loads(relocated_index.stdout)
            assert relocated_json["compilerBuildId"] == manifest["compilerBuildId"]
            assert relocated_json["guideSetHash"] == manifest["guideSetHash"]
            relocated_card = run_sdk(relocated / "gandr", work, "--json", topics[0]["id"], path=str(minimal_bin))
            assert relocated_card.returncode == 0, relocated_card.stderr.decode(errors="replace")
            relocated_card_json = json.loads(relocated_card.stdout)
            assert relocated_card_json["topic"]["id"] == topics[0]["id"]
            assert relocated_card_json["body"].encode() == (generated / "cards" / f"{topics[0]['id']}.md").read_bytes()
            sdk_report = {"provider": str(sdk_gandr), "relocated": True}

        if os.environ.get("GANDR_GUIDE_ISOLATE") == "1":
            isolation_report = verify_isolation(copied, generated, manifest, topics)
        # Querying cards must not rewrite the copied provider; the harness's
        # own relocation files are intentionally below work.
        assert digest(copied.read_bytes()) == compiler_before
        assert snapshot(generated) == generated_before

    (OUT / "report.json").write_text(json.dumps({
        "status": "passed",
        "compiler": str(binary),
        "compilerBuildId": manifest["compilerBuildId"],
        "guideSetHash": manifest["guideSetHash"],
        "topics": [topic["id"] for topic in topics],
        "offline": True,
        "outsideCheckout": True,
        "checkoutUnavailable": isolation_report is not None,
        "projectUnavailable": True,
        "sourceWrites": False,
        "sdkProvider": sdk_report,
        "isolation": isolation_report,
    }, indent=2) + "\n")
    print(f"PASS compiler guidance cards: {len(topics)} topics, offline standalone compiler")


if __name__ == "__main__":
    main()

#!/usr/bin/env python3
"""Verify an installed SDK resolves project paths before invoking its tools.

This intentionally runs the SDK as a consumer would: from inside the project,
with only native shell/build prerequisites on PATH and no repository checkout
mounted into the project.
"""

import hashlib
import json
import os
from pathlib import Path
import shutil
import subprocess
import tempfile


ROOT = Path(__file__).resolve().parents[1]
SDK = Path(os.environ.get("GANDR_PROJECT_ROOT_TEST_SDK", ROOT / "build/tool-dist")).resolve()
OUT = Path(os.environ.get("GANDR_PROJECT_ROOT_TEST_OUT", ROOT / "build/sdk-project-root")).resolve()


def main():
    if not SDK.is_dir() or not (SDK / "gandr").is_file():
        raise SystemExit(f"SDK launcher not found: {SDK / 'gandr'}")
    if not OUT.is_relative_to(ROOT / "build") or OUT == ROOT / "build":
        raise SystemExit("output must be below build/")
    if OUT.is_relative_to(SDK) or SDK.is_relative_to(OUT):
        raise SystemExit("output must not overlap the SDK")
    OUT.mkdir(parents=True, exist_ok=True)
    attempt = OUT / "attempt"
    suffix = 0
    while attempt.exists():
        suffix += 1
        attempt = OUT / f"attempt-{suffix}"
    attempt.mkdir()
    logs = attempt / "logs"
    logs.mkdir()

    # Keep the proof independent of consumer Python/Node installations.
    tool_bin = attempt / "native-tools"
    tool_bin.mkdir()
    for name in (
        "bash", "dirname", "uname", "pwd", "mkdir", "cp", "mv", "rm", "mktemp",
        "sed", "cat", "find", "readlink", "chmod", "sha256sum", "gcc", "cc",
        "as", "ld", "ar", "tar", "gzip", "pkg-config",
    ):
        target = shutil.which(name)
        if target:
            (tool_bin / name).symlink_to(target)
    env = os.environ.copy()
    env["PATH"] = str(tool_bin)
    assert shutil.which("python3", path=env["PATH"]) is None
    assert shutil.which("node", path=env["PATH"]) is None

    def run(label, cwd, *args, ok=True):
        result = subprocess.run(
            [str(SDK / "gandr"), *map(str, args)],
            cwd=cwd,
            env=env,
            capture_output=True,
            timeout=900,
        )
        (logs / f"{label}.stdout").write_bytes(result.stdout)
        (logs / f"{label}.stderr").write_bytes(result.stderr)
        if ok:
            result.check_returncode()
        else:
            assert result.returncode != 0, (label, result.stdout, result.stderr)
        return result

    # Deliberately include shell metacharacters in the filesystem name. They
    # must remain ordinary path bytes because launcher arguments are quoted.
    workspace = Path(tempfile.mkdtemp(prefix="gandr workspace $() `literal` "))
    project = workspace / "project with spaces $()"
    run("new", workspace, "new", project, "--template=minimal")
    project = project.resolve()
    alias_cwd = workspace / "nested cwd"
    alias_cwd.mkdir()
    relative_project = "./../project with spaces $()"

    # The project root is the default target. Keep explicit `.` and parent
    # paths covered too, because scripts and agents often use them while
    # moving between projects.
    run("check-current", project, "check")
    run("plan-current", project, "plan")
    run("build-current", project, "build")
    run("check-dot", project, "check", ".")
    run("plan-dot", project, "plan", ".")
    run("build-dot", project, "build", ".")
    run("check-parent-relative", alias_cwd, "check", relative_project)
    run("plan-parent-relative", alias_cwd, "plan", relative_project)
    run("build-parent-relative", alias_cwd, "build", relative_project)

    generated = project / "build/gandr/generated"
    imports = "\n".join(path.read_text(errors="replace") for path in generated.rglob("*.goose"))
    assert "../../../../src/helpers" not in imports, "launcher retained non-canonical project root"
    assert "../../../src/helpers" in imports, "helper import was not rooted at canonical project"
    assert (project / "build/gandr/native").is_file()
    assert (project / "build/gandr/app.wasm").is_file()

    site = workspace / "filesystem site"
    run("new-site", workspace, "new", site, "--template=filesystem-site")
    run("check-site-current", site, "check")
    run("build-site-current", site, "build")
    run("export-site-current", site, "export")
    assert (site / "build/gandr/static/index.html").is_file()

    missing = workspace / "missing project"
    def snapshot():
        return {path.relative_to(workspace).as_posix(): hashlib.sha256(path.read_bytes()).hexdigest()
                for path in workspace.rglob("*") if path.is_file()}
    before = snapshot()
    result = run("missing-project", workspace, "check", "./missing project", ok=False)
    assert b"project directory does not exist" in result.stderr
    after = snapshot()
    assert not missing.exists() and before == after

    # An empty directory is rejected without creating files, regardless of
    # which compatible project-definition diagnostic the SDK chooses.
    empty = workspace / "empty project"
    empty.mkdir()
    empty_before = snapshot()
    run("empty-project", empty, "check", ok=False)
    assert snapshot() == empty_before

    report = {
        "status": "passed",
        "sdk": str(SDK),
        "sdkManifestSha256": hashlib.sha256((SDK / "manifest.json").read_bytes()).hexdigest()
        if (SDK / "manifest.json").is_file() else None,
        "project": str(project),
        "pathForms": ["current-directory", ".", "./../project with spaces $()"],
        "canonicalProjectRoot": str(project),
        "helperImport": "../../../src/helpers",
        "nativeBuild": True,
        "wasmBuild": True,
        "filesystemSiteNoPath": True,
        "emptyProjectNoWrites": True,
        "missingProjectNoWrites": True,
        "consumerPythonNode": False,
        "outsideCheckout": not workspace.is_relative_to(ROOT),
        "fullSuiteRun": False,
    }
    (attempt / "report.json").write_text(json.dumps(report, indent=2) + "\n")
    print("PASS installed SDK project-root canonicalization, native/Wasm build, and safe missing-path handling")


if __name__ == "__main__":
    main()

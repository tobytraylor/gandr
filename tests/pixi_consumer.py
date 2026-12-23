#!/usr/bin/env python3
"""Proof of the optional Pixi workflow for an installed Gandr application.

This is contributor-side orchestration. The application commands themselves
remain the installed Goose/Gandr binaries and do not use Python or Node.
"""
from pathlib import Path
import json
import hashlib
import io
import os
import shutil
import subprocess
import tarfile
import argparse

ROOT = Path(__file__).resolve().parents[1]
OUT = ROOT / "build/pixi-consumer"
TEMPLATE = ROOT / "templates/pixi-gandr"
APP_TEMPLATE = ROOT / "templates/filesystem-site"
VERSION_A = "0.1.0-beta.1"
VERSION_B = "0.1.0-beta.2"


def make_metadata_only_fixture(mirror):
    """Make a second test pin while reusing the release's compiled binaries."""
    source = mirror / VERSION_A / "gandr-linux-x86_64.tar.gz"
    target_dir = mirror / VERSION_B
    target_dir.mkdir()
    members = {}
    with tarfile.open(source, "r:gz") as archive:
        for member in archive.getmembers():
            if member.isfile():
                members[member.name] = (member, archive.extractfile(member).read())
            else:
                members[member.name] = (member, None)
    version_name = "sdk/VERSION"
    members[version_name] = (members[version_name][0], (VERSION_B + "\n").encode())
    manifest_name = "sdk/manifest.json"
    manifest = json.loads(members[manifest_name][1])
    manifest["components"]["gandr"]["version"] = VERSION_B
    manifest["files"]["VERSION"] = {
        "bytes": len(VERSION_B) + 1,
        "sha256": hashlib.sha256((VERSION_B + "\n").encode()).hexdigest(),
    }
    members[manifest_name] = (members[manifest_name][0],
                              (json.dumps(manifest, indent=2) + "\n").encode())
    output = target_dir / "gandr-linux-x86_64.tar.gz"
    with tarfile.open(output, "w:gz") as archive:
        for name, (original, payload) in members.items():
            member = tarfile.TarInfo(name)
            member.mode = original.mode
            member.mtime = original.mtime
            member.type = original.type
            if payload is not None:
                member.size = len(payload)
                archive.addfile(member, io.BytesIO(payload))
            else:
                archive.addfile(member)
    digest = hashlib.sha256(output.read_bytes()).hexdigest()
    (target_dir / "SHA256SUMS").write_text(f"{digest}  gandr-linux-x86_64.tar.gz\n")


def run(command, cwd, env, label):
    result = subprocess.run(command, cwd=cwd, env=env, text=True,
                            stdout=subprocess.PIPE, stderr=subprocess.STDOUT)
    (OUT / f"{label}.log").write_text(result.stdout)
    if result.returncode:
        raise AssertionError(f"{label} failed ({result.returncode})\n{result.stdout[-4000:]}")
    return result.stdout


def main():
    parser = argparse.ArgumentParser(description="Prove the optional Pixi consumer workflow")
    parser.add_argument("--release-root", type=Path,
                        default=Path(os.environ.get("GANDR_PIXI_RELEASE_ROOT",
                                                  ROOT / "build/sdk-downloads")),
                        help="local SDK download mirror (default: GANDR_PIXI_RELEASE_ROOT or build/sdk-downloads)")
    args = parser.parse_args()
    release = args.release_root.resolve()
    pixi = shutil.which("pixi")
    if not pixi:
        raise SystemExit("Pixi is required for this focused proof")
    archive = release / VERSION_A / "gandr-linux-x86_64.tar.gz"
    sums = release / VERSION_A / "SHA256SUMS"
    installer = release / "install.sh"
    for path in (archive, sums, installer):
        if not path.is_file():
            raise SystemExit(f"Missing release fixture {path}; pass --release-root /path/to/downloads")
    installer_script = (TEMPLATE / "scripts/install-gandr-pixi.sh").read_text()
    assert "https://github.com/tobytraylor/gandr/releases/download/beta/install.sh" in installer_script
    assert "gh release download" in installer_script
    assert "mktemp" in installer_script and "GANDR_PIXI_HOME" in installer_script
    if OUT.exists():
        shutil.rmtree(OUT)
    OUT.mkdir(parents=True)
    mirror = OUT / "mirror"
    shutil.copytree(release, mirror)
    make_metadata_only_fixture(mirror)
    project_a = OUT / "project-a"
    project_b = OUT / "project-b"
    for project in (project_a, project_b):
        shutil.copytree(APP_TEMPLATE, project)
        shutil.copytree(TEMPLATE / "scripts", project / "scripts")
        shutil.copy2(TEMPLATE / "pixi.toml", project / "pixi.toml")
        (project / "README-pixi.md").write_text((TEMPLATE / "README.md").read_text())
        (project / ".gitignore").write_text(".pixi/gandr/\nbuild/\n")
    base = "file://" + str(mirror)
    env = dict(os.environ)
    env["PIXI_HOME"] = str(OUT / "pixi-home")
    # Keep this contributor proof self-contained.  Pixi otherwise uses the
    # user's global rattler cache, which may be read-only in a managed runner.
    env["PIXI_CACHE_DIR"] = str(OUT / "pixi-cache")
    global_home = OUT / "global-sentinel"
    global_home.mkdir()
    (global_home / "do-not-touch").write_text("ambient installation sentinel\n")
    env["GANDR_HOME"] = str(global_home)
    env["GANDR_INSTALLER_URL"] = "file://" + str(mirror / "install.sh")
    env["GANDR_DIST_URL"] = base
    for project, version in ((project_a, VERSION_A), (project_b, VERSION_B)):
        env["GANDR_VERSION"] = version
        run([pixi, "install", "--manifest-path", str(project / "pixi.toml")], project, env, project.name + "-pixi-install")
        run([pixi, "run", "--manifest-path", str(project / "pixi.toml"), "install"], project, env, project.name + "-gandr-install")
        run([pixi, "run", "--manifest-path", str(project / "pixi.toml"), "check"], project, env, project.name + "-check")
        run([pixi, "run", "--manifest-path", str(project / "pixi.toml"), "build"], project, env, project.name + "-build")
        run([pixi, "run", "--manifest-path", str(project / "pixi.toml"), "export"], project, env, project.name + "-export")
        assert (project / ".pixi/gandr/bin/gandr").is_file()
        assert (project / ".gandr-version").read_text().strip() == version
        assert (project / "build/gandr/static/index.html").is_file()
        assert (global_home / "do-not-touch").read_text() == "ambient installation sentinel\n"
        assert not (project / ".pixi/gandr").samefile(global_home)
    version_a = run([pixi, "run", "--manifest-path", str(project_a / "pixi.toml"), "gandr", "--version"], project_a, env, "project-a-version").strip()
    version_b = run([pixi, "run", "--manifest-path", str(project_b / "pixi.toml"), "gandr", "--version"], project_b, env, "project-b-version").strip()
    assert VERSION_A in version_a and VERSION_B in version_b
    for project, version in ((project_a, VERSION_A), (project_b, VERSION_B)):
        direct = run([pixi, "run", "--manifest-path", str(project / "pixi.toml"),
                      "bash", "-c", "command -v gandr && gandr --version"],
                     project, env, project.name + "-direct-activation")
        assert str(project / ".pixi/gandr/bin/gandr") in direct
        assert version in direct
    # A stale pin must fail closed instead of silently selecting the ambient SDK.
    stale = project_a / ".gandr-version"
    stale.write_text(VERSION_B + "\n")
    failed = subprocess.run([pixi, "run", "--manifest-path", str(project_a / "pixi.toml"), "check"], cwd=project_a, env=env, text=True, stdout=subprocess.PIPE, stderr=subprocess.STDOUT)
    assert failed.returncode != 0 and "not installed" in failed.stdout
    stale.write_text(VERSION_A + "\n")
    run([pixi, "run", "--manifest-path", str(project_a / "pixi.toml"), "gandr", "sdk", "use", VERSION_A, "."], project_a, env, "project-a-repin")
    assert (project_a / "pixi.lock").is_file() and (project_b / "pixi.lock").is_file()
    report = {
        "format": 1,
        "versions": [VERSION_A, VERSION_B],
        "projects": 2,
        "pixiLockFiles": True,
        "projectLocalSdkPins": True,
        "sdkIdentityOutsidePixiLock": True,
        "tasks": ["install", "check", "build", "export", "dev"],
        "consumerPythonNode": False,
        "releaseArchiveSha256": __import__("hashlib").sha256(archive.read_bytes()).hexdigest(),
        "secondFixtureSharesCompiledBinaries": True,
        "secondVersionIsUnpublishedTestFixture": True,
        "globalGandrHomeUnchanged": True,
        "stalePinRejected": True,
        "githubInstallerDefaultConfigured": True,
        "authenticatedGhFallbackConfigured": True,
        "temporaryInstallerDownload": True,
        "pixiActivationSelectsLocalSdk": True,
        "fullSuiteRun": False,
    }
    (OUT / "report.json").write_text(json.dumps(report, indent=2) + "\n")
    print("PASS Pixi installed two isolated Gandr projects with pinned SDKs, check/build/export tasks")


if __name__ == "__main__":
    main()

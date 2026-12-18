#!/usr/bin/env python3
"""Focused B319 website/application boundary and installed-SDK proof.

This deliberately does not start a server or run the repository site.  It
checks the source/package boundary, then asks the already-built installed
consumer command to check, build, and export a tiny external project that has
no website files.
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
OUT = ROOT / "build" / "website-boundary"
# A contributor can select a relocated bundle without baking a personal checkout
# path into this test. The default is the current checkout's installed bundle.
BUNDLE = Path(os.environ.get("GANDR_INSTALLED_TOOL_DIST", str(ROOT / "build/tool-dist")))


def run(label: str, *args: str, cwd: Path, env: dict[str, str]) -> subprocess.CompletedProcess[bytes]:
    result = subprocess.run(args, cwd=cwd, env=env, stdout=subprocess.PIPE, stderr=subprocess.PIPE)
    (OUT / f"{label}.stdout").write_bytes(result.stdout)
    (OUT / f"{label}.stderr").write_bytes(result.stderr)
    if result.returncode:
        raise AssertionError(f"{label} failed ({result.returncode}): {result.stderr.decode(errors='replace')}")
    return result


def main() -> None:
    OUT.mkdir(parents=True, exist_ok=True)

    # The website-owned composition root is the only place allowed to know
    # about this repository's demo application.  The framework reactor source
    # remains reusable and must not import the website or generated demos.
    host = ROOT / "website/host/reactor.goose"
    host_build = ROOT / "website/host/reactor.build"
    assert host.is_file(), "missing website-owned reactor entry"
    assert host_build.is_file(), "missing website-owned reactor build descriptor"
    forbidden = ("../../website", "../../examples/", "../../build/", "../../packages/")
    host_text = host.read_text(encoding="utf-8")
    assert "website" in host_text or "build/" in host_text, "website host has no application assembly"
    # During the move the old reactor path may be removed entirely.  If a
    # compatibility shell remains, it must still be generic; the canonical
    # reusable server modules are checked regardless of that choice.
    old_reactor = ROOT / "packages/server/reactor.goose"
    reusable = [ROOT / "packages/server/application.goose", ROOT / "packages/server/site_application.goose", ROOT / "packages/server/transport.c"]
    if old_reactor.is_file():
        reusable.append(old_reactor)
    for source in reusable:
        text = source.read_text(encoding="utf-8")
        leaked = [token for token in forbidden if token in text]
        assert not leaked, f"reusable server source imports application modules ({source}): {leaked}"

    site_build = (ROOT / "website/build.py").read_text(encoding="utf-8")
    assert "reactor.goose" in site_build and "website/host" in site_build
    wrapper_help = subprocess.run(
        [os.sys.executable, str(ROOT / "scripts/build-reactor.py"), "--help"],
        cwd=ROOT, stdout=subprocess.PIPE, stderr=subprocess.PIPE, check=True,
    ).stdout
    direct_help = subprocess.run(
        [os.sys.executable, str(ROOT / "website/build.py"), "--help"],
        cwd=ROOT, stdout=subprocess.PIPE, stderr=subprocess.PIPE, check=True,
    ).stdout
    assert wrapper_help == direct_help, "root reactor command differs from website build"
    assert b"--bootstrap-examples" in wrapper_help and b"--sanitize" in wrapper_help

    for template in ("editor_downloads.goose.in", "sample_downloads.goose.in"):
        assert (ROOT / "website/host" / template).is_file(), template
        assert not (ROOT / "packages/server" / template).exists(), template

    # The installed tool bundle carries framework machinery, not this site's
    # authored application.  Check both the source manifest and the actual
    # copied tree so a future packaging refactor cannot hide a website import.
    tool_packager = (ROOT / "scripts/package-tool-dist.py").read_text(encoding="utf-8")
    assert "website/" not in tool_packager, "tool packaging must not hard-code website assets"
    assert BUNDLE.is_dir(), "build/tool-dist is required for the installed-SDK proof"
    manifest = json.loads((BUNDLE / "manifest.json").read_text(encoding="utf-8"))
    for relative, record in manifest["files"].items():
        path = BUNDLE / relative
        assert path.is_file(), relative
        assert path.stat().st_size == record["bytes"], relative
        assert hashlib.sha256(path.read_bytes()).hexdigest() == record["sha256"], relative
        assert not relative.startswith("website/"), relative

    source_matches = {}
    for relative in manifest["files"]:
        if relative.startswith("framework/"):
            source = ROOT / relative[len("framework/"):]
            shipped = BUNDLE / relative
            source_matches[str(source.relative_to(ROOT))] = source.is_file() and shipped.read_bytes() == source.read_bytes()

    # Restrict the consumer PATH to the native tools used by the installed
    # command.  In particular, Python/Node are absent from the consumer
    # environment; the project is authored outside the Gandr checkout.
    work = Path(tempfile.mkdtemp(prefix="gandr-b319-consumer-"))
    try:
        prerequisites = work / "prerequisites"
        prerequisites.mkdir()
        for name in ("bash", "dirname", "uname", "pkg-config", "gcc", "as", "ld", "sed", "cp", "mkdir", "mktemp", "rm"):
            source = shutil.which(name)
            assert source, name
            (prerequisites / name).symlink_to(source)
        env = {**os.environ, "PATH": str(prerequisites), "GANDR_TEST_RESULTS_DIR": str(ROOT / "build")}
        assert shutil.which("python3", path=env["PATH"]) is None
        assert shutil.which("node", path=env["PATH"]) is None
        project = work / "external-sample"
        run("consumer-new", str(BUNDLE / "gandr"), "new", str(project), "--template=filesystem-site", cwd=work, env=env)
        # Make the sample unmistakably external and prove no website source is
        # needed by the compiler/build path.
        app = project / "routes/index.gsx"
        app.write_text('fn Page() { return <main><h1>External sample</h1></main>; }\n', encoding="utf-8")
        assert not any(project.rglob("website"))
        run("consumer-check", str(BUNDLE / "gandr"), "check", str(project), cwd=work, env=env)
        run("consumer-build", str(BUNDLE / "gandr"), "build", str(project), cwd=work, env=env)
        run("consumer-export", str(BUNDLE / "gandr"), "export", str(project), cwd=work, env=env)
        exported = project / "build/gandr/static/index.html"
        assert exported.is_file() and "External sample" in exported.read_text()
        report = {
            "format": 1,
            "kind": "b319-website-boundary",
            "coreReactorHasNoApplicationImports": True,
            "toolManifestFiles": len(manifest["files"]),
            "toolManifestSha256": hashlib.sha256((BUNDLE / "manifest.json").read_bytes()).hexdigest(),
            "sdkProof": "current-source-installed-bundle" if all(source_matches.values()) else "prebuilt-installed-bundle; current source boundary audited separately",
            "shippedSourceMatches": source_matches,
            "externalProject": True,
            "consumerPythonNode": False,
            "checks": ["website-host-entry", "core-import-audit", "tool-manifest", "consumer-check", "consumer-build", "consumer-export"],
            "fullSuiteRun": False,
            "listenerStarted": False,
        }
        (OUT / "report.json").write_text(json.dumps(report, indent=2) + "\n", encoding="utf-8")
        print("B319 website boundary and installed external consumer checks passed")
    finally:
        shutil.rmtree(work, ignore_errors=True)


if __name__ == "__main__":
    main()

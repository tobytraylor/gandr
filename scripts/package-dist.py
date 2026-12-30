#!/usr/bin/env python3
"""Package the already-built native site into a relocatable developer bundle.

This is deliberately a packaging step, not a compiler or dependency manager.
The native reactor still needs the host's libuv and SQLite runtimes and the bundle is tied
to the platform/ABI of the executable that was built.  The important property
here is that the executable and its runtime file inputs travel together, so
the site can be started from an unrelated working directory.
"""
from __future__ import annotations

import argparse
import hashlib
import json
import platform
import re
import shutil
import stat
import tempfile
import sys
from pathlib import Path


ROOT = Path(__file__).resolve().parents[1]


def copy_file(root: Path, stage: Path, relative: str) -> None:
    source = root / relative
    if not source.is_file():
        raise SystemExit(f"missing package input: {relative}")
    destination = stage / relative
    destination.parent.mkdir(parents=True, exist_ok=True)
    expected = sha256(source)
    shutil.copy2(source, destination)
    if sha256(source) != expected or sha256(destination) != expected:
        raise SystemExit(f"package input changed while copying: {relative}")


def copy_tree(root: Path, stage: Path, relative: str) -> None:
    source = root / relative
    if not source.is_dir():
        raise SystemExit(f"missing package directory: {relative}")
    for path in sorted(source.rglob("*")):
        if path.is_file():
            copy_file(root, stage, str(path.relative_to(root)))


def sha256(path: Path) -> str:
    digest = hashlib.sha256()
    with path.open("rb") as handle:
        for block in iter(lambda: handle.read(1024 * 1024), b""):
            digest.update(block)
    return digest.hexdigest()


def main() -> None:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--out", default="build/dist", help="bundle directory")
    parser.add_argument("--reactor", default="build/reactor", help="native reactor executable")
    args = parser.parse_args()
    publication = ROOT/'build/website-build.json'
    if args.reactor == 'build/reactor' and publication.is_file():
        sys.path.insert(0, str(ROOT/'website'))
        from buildtools.native_bundle import package
        package(ROOT, args.out, json.loads(publication.read_text()))
        return

    raw_out = Path(args.out)
    lexical_out = raw_out if raw_out.is_absolute() else ROOT / raw_out
    # Check each lexical component before resolving: resolving first would
    # turn an output symlink into its target and make the safety check moot.
    if lexical_out.is_absolute():
        try:
            relative_parts = lexical_out.relative_to(ROOT).parts
        except ValueError:
            relative_parts = ()
    else:
        relative_parts = lexical_out.parts
    cursor = ROOT
    for part in relative_parts:
        cursor = cursor / part
        if cursor.is_symlink():
            raise SystemExit("--out must not traverse a symbolic link")
    out = lexical_out.resolve()
    reactor = (ROOT / args.reactor).resolve()
    if not reactor.is_file():
        raise SystemExit(f"missing native reactor; run make build first: {reactor}")
    build_root = (ROOT / "build").resolve()
    if out == build_root or not out.is_relative_to(build_root):
        raise SystemExit("--out must be a directory below build/ (build itself is not allowed)")
    if out.exists() and out.is_symlink():
        raise SystemExit("--out must not be a symbolic link")
    input_paths = [
        (ROOT / "build/public").resolve(),
        (ROOT / "build/apps/todo").resolve(),
        (ROOT / "build/vscode-downloads").resolve(),
        (ROOT / "build/sdk-downloads").resolve(),
        (ROOT / "build/sample-downloads").resolve(),
        (ROOT / "build/dashboard-downloads").resolve(),
        (ROOT / "build/filesystem-site-downloads").resolve(),
        (ROOT / "build/benchmark-site").resolve(),
    ]
    if any(out == item or out in item.parents or item in out.parents for item in [reactor, *input_paths]):
        raise SystemExit("--out must not overlap the reactor or a packaged input tree")
    if out.exists() and not out.is_dir():
        raise SystemExit("--out must be a directory")
    if out.exists():
        try:
            existing = json.loads((out / "manifest.json").read_text())
        except (OSError, ValueError):
            raise SystemExit("refusing to replace an existing directory without a Gandr distribution manifest")
        if existing.get("format") != 1 or existing.get("name") != "gandr-native-site":
            raise SystemExit("refusing to replace an unrecognized distribution directory")

    stage = Path(tempfile.mkdtemp(prefix="gandr-dist-", dir=ROOT / "build"))
    moved = False
    try:
        reactor_hash = sha256(reactor)
        shutil.copy2(reactor, stage / "reactor")
        if sha256(stage / "reactor") != reactor_hash:
            raise SystemExit("native reactor changed while copying")
        (stage / "reactor").chmod((stage / "reactor").stat().st_mode | stat.S_IXUSR)

        # These are the paths read by the compiled reactor at startup or by
        # its bounded benchmark/static asset handlers.  Keep the source paths
        # intact because the current native host deliberately uses relative
        # paths; a later server package can replace that contract cleanly.
        for relative in (
            "website/site.css",
            "build/site-nav/navbar.html",
            "build/site-examples/source-map/sources.json",
            "build/site-examples/source-map/revision.txt",
            "website/public/logo.png",
            "website/public/github.svg",
            "website/public/docs-sidebar.js",
            "website/public/word-reveal.js",
            "website/public/OCTICONS-LICENSE",
            "website/public/document-clock.js",
            "website/public/preview-layout.js",
            "website/public/preview-layout.css",
            "website/public/landing-brand.js",
            "website/public/site-graphics.js",
            "website/visualizations/async-execution.css",
            "examples/async/reveal.css",
            "website/routes/index.gsx",
            "docs/learn/index.md",
            "website/components.gsx",
            "website/server.goose",
            "packages/browser/site-chrome.js",
            "README.md",
            "LICENSE",
            "NOTICE",
            "docs/design/release-plan.md",
            "docs/executable-examples.md",
            "docs/design/error-boundary-review.md",
            "build/auth-app/generated/server-functions.json",
            "build/stream_output/client.wasm",
            "build/async-core-batch/loading/client.wasm",
        ):
            copy_file(ROOT, stage, relative)

        # The compiled reactor also exposes the standalone runtime examples.
        # They are loaded eagerly by the native preview, so package their
        # generated Wasm and browser assets as one coherent set.
        copy_tree(ROOT, stage, "build/public")
        copy_tree(ROOT, stage, "build/site-examples/source-map/payloads")
        copy_tree(ROOT, stage, "packages/browser")
        copy_tree(ROOT, stage, "website/public/graphics")
        copy_tree(ROOT, stage, "website/host/demo-assets")

        # Completed work stays in the repository Markdown history; it is not
        # a runtime website asset and must not inflate the site distribution.
        editor_manifest = json.loads((ROOT / "build/vscode-downloads/manifest.json").read_text())
        copy_file(ROOT, stage, "build/vscode-downloads/manifest.json")
        for asset in editor_manifest["assets"].values():
            relative_asset = Path(asset["file"])
            if relative_asset.is_absolute() or ".." in relative_asset.parts:
                raise SystemExit("editor download asset must have a relative build path")
            asset_path = ROOT / relative_asset
            if not asset_path.resolve().is_relative_to((ROOT / "build").resolve()):
                raise SystemExit("editor download asset is outside build/")
            if sha256(asset_path) != asset["sha256"] or asset_path.stat().st_size != asset["bytes"]:
                raise SystemExit("editor download asset changed; rebuild the site")
            copy_file(ROOT, stage, asset["file"])
        # Package only the fixed download assets named by their manifests,
        # not older retained SDK releases or build/conformance directories.
        sdk_manifest_path = "build/sdk-downloads/manifest.json"
        sdk_manifest = json.loads((ROOT / sdk_manifest_path).read_text())
        copy_file(ROOT, stage, sdk_manifest_path)
        for asset in sdk_manifest["assets"].values():
            relative = Path(asset["file"])
            if relative.is_absolute() or ".." in relative.parts or not (ROOT / relative).resolve().is_relative_to((ROOT / "build/sdk-downloads").resolve()):
                raise SystemExit("SDK download asset must remain under build/sdk-downloads")
            path = ROOT / relative
            if sha256(path) != asset["sha256"] or path.stat().st_size != asset["bytes"]:
                raise SystemExit("SDK download asset changed; rebuild the site")
            copy_file(ROOT, stage, str(relative))
        for directory in ("sample-downloads", "dashboard-downloads", "filesystem-site-downloads"):
            manifest_path = "build/" + directory + "/manifest.json"
            download = json.loads((ROOT / manifest_path).read_text())
            archive = Path(download["archive"])
            if archive.is_absolute() or ".." in archive.parts or not (ROOT / archive).resolve().is_relative_to((ROOT / "build" / directory).resolve()):
                raise SystemExit("sample archive must remain inside its download directory")
            copy_file(ROOT, stage, manifest_path)
            copy_file(ROOT, stage, str(archive))

        # The Todo app is part of the public examples and is served by the
        # same reactor.  Its generated manifest is useful for provenance.
        copy_tree(ROOT, stage, "build/apps/todo")

        # Benchmark data is intentionally selected from the generated allowlist
        # rather than copying the entire historical results tree.
        benchmark_source = ROOT / "build/benchmark-site/benchmark_assets.goose"
        paths = sorted(set(re.findall(r'read_file\("(results/framework-benchmark/runs/[^"]+)"',
                                      benchmark_source.read_text())))
        for relative in paths:
            copy_file(ROOT, stage, relative)

        launcher = stage / "run"
        launcher.write_text(
            "#!/bin/sh\n"
            "set -eu\n"
            "bundle_dir=$(CDPATH= cd -- \"$(dirname -- \"$0\")\" && pwd)\n"
            "cd \"$bundle_dir\"\n"
            "exec \"$bundle_dir/reactor\" \"$@\"\n"
        )
        launcher.chmod(launcher.stat().st_mode | stat.S_IXUSR)

        files = {}
        for path in sorted(p for p in stage.rglob("*") if p.is_file()):
            files[str(path.relative_to(stage))] = sha256(path)
        manifest = {
            "format": 1,
            "name": "gandr-native-site",
            "platform": platform.platform(),
            "source": str(reactor.relative_to(ROOT)) if reactor.is_relative_to(ROOT) else reactor.name,
            "sourceSha256": reactor_hash,
            "hostDependencies": [
                "libuv (system dependency; not embedded)",
                "SQLite (native database demo; system dependency, not embedded)",
                "libc and libm (native executable ABI dependencies)",
            ],
            "licenses": ["LICENSE", "NOTICE", "build/public/vendor/LICENSE", "build/apps/todo/vendor/LICENSE"],
            "workingDirectory": "bundle root (run wrapper sets this automatically)",
            "launch": "./run [port [capacity]]",
            "files": files,
            "limitations": [
                "This is a developer-preview bundle for the platform that built the reactor.",
                "The native host still requires compatible libuv and SQLite runtimes.",
                "This is the runnable website bundle, not an unpacked developer-tool installation; selected source samples and SDK download archives are included.",
            ],
        }
        (stage / "manifest.json").write_text(json.dumps(manifest, indent=2) + "\n")
        if sha256(reactor) != reactor_hash:
            raise SystemExit("native reactor changed during packaging; rebuild the bundle")
        if out.exists():
            shutil.rmtree(out)
        out.parent.mkdir(parents=True, exist_ok=True)
        stage.rename(out)
        moved = True
        print(f"Packaged {len(files) + 1} files into {out}")
    finally:
        if not moved:
            shutil.rmtree(stage, ignore_errors=True)


if __name__ == "__main__":
    main()

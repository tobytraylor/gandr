#!/usr/bin/env python3
"""Validate the private VSIX/download manifest without a Node runtime.

The optional GANDR_VSCODE_DOWNLOAD_ORIGIN check is used by the native site
HTTP suite once the site allowlist is wired.  Package checks stay build-only so
they are safe to run without a listener.
"""
from __future__ import annotations

import hashlib
import json
import os
import tempfile
import sys
from pathlib import Path
from urllib.request import urlopen
from zipfile import ZipFile

ROOT = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(ROOT / "scripts"))
from vscode_package_validation import validate_archive
MANIFEST = ROOT / "build/vscode-downloads/manifest.json"


def digest(path: Path) -> str:
    h = hashlib.sha256()
    with path.open("rb") as stream:
        for block in iter(lambda: stream.read(1024 * 1024), b""):
            h.update(block)
    return h.hexdigest()


def fail(message: str) -> None:
    raise SystemExit(message)


def main() -> None:
    if not MANIFEST.is_file():
        fail("missing build/vscode-downloads/manifest.json; run scripts/package-vscode.py")
    manifest = json.loads(MANIFEST.read_text())
    if manifest.get("format") != 1 or manifest.get("name") != "gandr-vscode-downloads":
        fail("unrecognized VS Code download manifest")
    extension = manifest.get("extension", {})
    source_package = json.loads((ROOT / "editors/vscode/package.json").read_text())
    if extension.get("version") != source_package.get("version") or extension.get("license") != "Apache-2.0":
        fail("download manifest has stale extension metadata")
    assets = manifest.get("assets", {})
    if "/downloads/vscode/gandr-gsx.vsix" not in assets:
        fail("download manifest has no VSIX asset")
    for url, item in assets.items():
        path = ROOT / item["file"]
        if not path.is_file():
            fail(f"missing download asset: {path}")
        if path.stat().st_size != item["bytes"] or digest(path) != item["sha256"]:
            fail(f"stale or tampered download asset: {path}")
    raw_sources = {
        "gandr-gsx-language-configuration.json": ROOT / "editors/vscode/language-configuration.json",
        "gandr-goose.tmLanguage.json": ROOT / "editors/vscode/syntaxes/goose.tmLanguage.json",
        "gandr-gsx.tmLanguage.json": ROOT / "editors/vscode/syntaxes/gsx.tmLanguage.json",
        "gandr-markdown.tmLanguage.json": ROOT / "editors/vscode/syntaxes/markdown.tmLanguage.json",
    }
    for name, source in raw_sources.items():
        if (ROOT / "build/vscode-downloads" / name).read_bytes() != source.read_bytes():
            fail(f"raw editor asset is stale: {name}")

    vsix = ROOT / assets["/downloads/vscode/gandr-gsx.vsix"]["file"]
    validate_archive(vsix, ROOT / "editors/vscode", source_package)

    # A deliberately mutated copy must fail the same checksum contract used
    # by the server. This guards against accidentally publishing stale output.
    probe = vsix.read_bytes()
    with tempfile.TemporaryDirectory(prefix="gandr-vsix-tamper-") as directory:
        tampered = Path(directory) / "tampered.vsix"
        with ZipFile(vsix) as source_archive, ZipFile(tampered, "w") as target_archive:
            for item in source_archive.infolist():
                data = source_archive.read(item.filename)
                if item.filename == "extension/README.md":
                    data += b"\nTAMPERED\n"
                target_archive.writestr(item, data)
        if digest(tampered) == assets["/downloads/vscode/gandr-gsx.vsix"]["sha256"]:
            fail("tamper probe unexpectedly preserved VSIX checksum")
        try:
            validate_archive(tampered, ROOT / "editors/vscode", source_package)
        except ValueError:
            pass
        else:
            fail("tampered VSIX unexpectedly passed the package validator")
        stale = Path(directory) / "stale.vsix"
        with ZipFile(vsix) as source_archive, ZipFile(stale, "w") as target_archive:
            for item in source_archive.infolist():
                data = source_archive.read(item.filename)
                if item.filename == "extension/package.json":
                    changed = dict(source_package)
                    changed["version"] = "stale"
                    data = (json.dumps(changed, indent=2) + "\n").encode()
                target_archive.writestr(item, data)
        try:
            validate_archive(stale, ROOT / "editors/vscode", source_package)
        except ValueError:
            pass
        else:
            fail("stale VSIX unexpectedly passed the package validator")

    origin = os.environ.get("GANDR_VSCODE_DOWNLOAD_ORIGIN")
    if origin:
        for url, item in assets.items():
            with urlopen(origin.rstrip("/") + url, timeout=3) as response:
                body = response.read()
                if response.status != 200 or len(body) != item["bytes"]:
                    fail(f"HTTP asset mismatch: {url}")
                if hashlib.sha256(body).hexdigest() != item["sha256"]:
                    fail(f"HTTP asset checksum mismatch: {url}")
        print("PASS VSIX HTTP assets")
    print(f"PASS VSIX package/download integrity ({len(assets)} assets)")


if __name__ == "__main__":
    main()

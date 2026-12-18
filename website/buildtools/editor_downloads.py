#!/usr/bin/env python3
"""Assemble the website-owned VS Code download assets and serving module."""
from __future__ import annotations

import hashlib
import json
import shutil
from pathlib import Path


ROOT = Path(__file__).resolve().parents[2]


def sha256(path: Path) -> str:
    digest = hashlib.sha256()
    with path.open("rb") as handle:
        for block in iter(lambda: handle.read(1024 * 1024), b""):
            digest.update(block)
    return digest.hexdigest()


def build_downloads(source: Path, package: dict, output: Path) -> Path:
    """Publish validated VSIX/raw assets and generate the website module."""
    downloads = ROOT / "build" / "vscode-downloads"
    downloads.mkdir(parents=True, exist_ok=True)
    raw = {
        "gandr-gsx-language-configuration.json": source / "language-configuration.json",
        "gandr-goose.tmLanguage.json": source / "syntaxes/goose.tmLanguage.json",
        "gandr-gsx.tmLanguage.json": source / "syntaxes/gsx.tmLanguage.json",
        "gandr-markdown.tmLanguage.json": source / "syntaxes/markdown.tmLanguage.json",
    }
    assets = {}
    for name, asset_source in raw.items():
        target = downloads / name
        expected = sha256(asset_source)
        shutil.copy2(asset_source, target)
        if sha256(asset_source) != expected or sha256(target) != expected:
            raise SystemExit("raw editor asset changed while copying: " + name)
        assets["/downloads/vscode/" + name] = {
            "file": str(target.relative_to(ROOT)), "contentType": "application/json",
            "bytes": target.stat().st_size, "sha256": expected,
        }
    output = output.resolve()
    assets["/downloads/vscode/gandr-gsx.vsix"] = {
        "file": str(output.relative_to(ROOT)), "contentType": "application/octet-stream",
        "bytes": output.stat().st_size, "sha256": sha256(output),
    }
    module = downloads / "editor_downloads.goose"
    template = (ROOT / "website/host/editor_downloads.goose.in").read_text()
    replacements = {
        "MANIFEST_PATH": "build/vscode-downloads/manifest.json", "MANIFEST_HASH": "__MANIFEST_HASH__",
        "VSIX_PATH": output.relative_to(ROOT).as_posix(), "VSIX_HASH": assets["/downloads/vscode/gandr-gsx.vsix"]["sha256"],
        "LANGUAGE_PATH": "build/vscode-downloads/gandr-gsx-language-configuration.json", "LANGUAGE_HASH": assets["/downloads/vscode/gandr-gsx-language-configuration.json"]["sha256"],
        "GOOSE_PATH": "build/vscode-downloads/gandr-goose.tmLanguage.json", "GOOSE_HASH": assets["/downloads/vscode/gandr-goose.tmLanguage.json"]["sha256"],
        "GSX_PATH": "build/vscode-downloads/gandr-gsx.tmLanguage.json", "GSX_HASH": assets["/downloads/vscode/gandr-gsx.tmLanguage.json"]["sha256"],
        "MARKDOWN_PATH": "build/vscode-downloads/gandr-markdown.tmLanguage.json", "MARKDOWN_HASH": assets["/downloads/vscode/gandr-markdown.tmLanguage.json"]["sha256"],
    }
    for key, value in replacements.items():
        template = template.replace("@@" + key + "@@", value)
    module.write_text(template)
    manifest = {
        "format": 1, "name": "gandr-vscode-downloads",
        "extension": {"name": package["name"], "displayName": package["displayName"],
                       "publisher": package["publisher"], "version": package["version"],
                       "license": package["license"], "private": package.get("private", False)},
        "assets": assets,
        "install": "Download the VSIX, then run: code --install-extension gandr-gsx.vsix",
        "formatter": "The VSIX does not bundle gsxfmt; configure gsx.formatter.path to a trusted scripts/gsxfmt executable.",
        "serverModule": str(module.relative_to(ROOT)),
    }
    (downloads / "manifest.json").write_text(json.dumps(manifest, indent=2) + "\n")
    manifest_hash = sha256(downloads / "manifest.json")
    module.write_text(module.read_text().replace("__MANIFEST_HASH__", manifest_hash))
    return downloads / "manifest.json"

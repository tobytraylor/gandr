#!/usr/bin/env python3
"""Validate a Gandr static export before handing it to Cloudflare Assets.

This deliberately validates artifacts; it does not build, upload, or rewrite
the export.  A mixed export belongs behind a server/Worker route and must not
be presented as a static-only deployment.
"""

from __future__ import annotations

import argparse
import hashlib
import json
from pathlib import Path, PurePosixPath


def safe_file(root: Path, value: object, label: str) -> Path:
    if not isinstance(value, str) or not value or value.startswith("/"):
        raise ValueError(f"{label} must be a relative path")
    if "\\" in value or any(ord(c) < 32 or ord(c) == 127 for c in value):
        raise ValueError(f"{label} contains an unsafe path: {value}")
    relative = PurePosixPath(value)
    if ".." in relative.parts or "." in relative.parts or relative.as_posix() != value:
        raise ValueError(f"{label} contains an unsafe path: {value}")
    target = (root / Path(*relative.parts)).resolve()
    if not target.is_relative_to(root.resolve()):
        raise ValueError(f"{label} escapes the export: {value}")
    if not target.is_file():
        raise ValueError(f"{label} is missing from the export: {value}")
    return target


def check_hash(path: Path, value: object, label: str) -> None:
    if not isinstance(value, str) or len(value) != 64:
        raise ValueError(f"{label} has no valid SHA-256")
    actual = hashlib.sha256(path.read_bytes()).hexdigest()
    if actual != value.lower():
        raise ValueError(f"{label} SHA-256 does not match the exported file")


def safe_asset(root: Path, value: object, label: str) -> Path:
    if not isinstance(value, str) or not value.startswith("/"):
        raise ValueError(f"{label} must be an absolute public URL path")
    return safe_file(root, value[1:], label)


def validate(root: Path) -> dict[str, int]:
    manifest_path = root / "hosting.json"
    if not manifest_path.is_file():
        raise ValueError("static export is missing hosting.json")
    try:
        manifest = json.loads(manifest_path.read_text())
    except (OSError, json.JSONDecodeError) as exc:
        raise ValueError(f"cannot read hosting.json: {exc}") from exc
    if not isinstance(manifest, dict):
        raise ValueError("hosting.json must be an object")
    if type(manifest.get("format")) is not int or manifest["format"] not in (1, 2):
        raise ValueError("hosting.json has an unsupported format")
    if manifest.get("serverFallback") is not False:
        raise ValueError(
            "export requires a server fallback; use a Worker/native host instead "
            "of a static-only Cloudflare deployment"
        )
    routes = manifest.get("routes")
    if not isinstance(routes, list) or not routes:
        raise ValueError("hosting.json has no routes")

    # This inventory is emitted from the actual export writes, including Wasm,
    # CSS and browser runtime modules, rather than a second asset configuration.
    files = manifest.get("files")
    if not isinstance(files, list) or not files:
        raise ValueError("export has no complete file inventory; rerun gandr export with current tooling")
    inventory: dict[str, dict] = {}
    for entry in files:
        if not isinstance(entry, dict):
            raise ValueError("hosting.json contains an invalid file entry")
        path = safe_file(root, entry.get("path"), "file inventory")
        size = entry.get("bytes")
        if type(size) is not int or size < 0 or path.stat().st_size != size:
            raise ValueError(f"file inventory size does not match: {entry.get('path')}")
        name = path.relative_to(root.resolve()).as_posix()
        if name in inventory:
            if entry != inventory[name]:
                raise ValueError(f"conflicting file inventory entries: {name}")
            continue
        check_hash(path, entry.get("sha256"), f"file {name}")
        inventory[name] = entry

    def declared(path: Path, entry: dict, label: str) -> None:
        name = path.relative_to(root.resolve()).as_posix()
        recorded = inventory.get(name)
        if recorded is None or entry.get("sha256") != recorded["sha256"]:
            raise ValueError(f"{label} does not match the file inventory")
        if "bytes" in entry and (type(entry["bytes"]) is not int or entry["bytes"] != recorded["bytes"]):
            raise ValueError(f"{label} size does not match the file inventory")

    route_paths: set[str] = set()
    for route in routes:
        if not isinstance(route, dict) or route.get("mode") != "static":
            path = route.get("path", "<unknown>") if isinstance(route, dict) else "<invalid>"
            raise ValueError(f"route {path} is not static")
        route_label = f"route {route.get('path', '<unknown>')}"
        route_path = route.get("path")
        if not isinstance(route_path, str) or not route_path.startswith("/") or route_path in route_paths:
            raise ValueError(f"{route_label} has an invalid or duplicate URL")
        route_paths.add(route_path)
        expected = "index.html" if route_path == "/" else route_path[1:] + "/index.html"
        if route.get("file") != expected:
            raise ValueError(f"{route_label} file does not match its exported URL")
        route_file = safe_file(root, route.get("file"), f"{route_label} file")
        declared(route_file, route, f"{route_label} file")
        for encoding in ("gzip", "br"):
            variant = route.get(encoding)
            if variant is not None and (not isinstance(variant, dict) or "file" not in variant):
                raise ValueError(f"{route_label} has an invalid {encoding} representation")
            if isinstance(variant, dict):
                variant_file = safe_file(root, variant["file"], f"{route_label} {encoding} file")
                declared(variant_file, variant, f"{route_label} {encoding} file")

    assets = manifest.get("assets", [])
    if assets and manifest.get("format") != 2:
        raise ValueError("hosting.json assets require format 2")
    if not isinstance(assets, list):
        raise ValueError("hosting.json assets must be an array")
    for asset in assets:
        if not isinstance(asset, dict):
            raise ValueError("hosting.json contains an invalid asset entry")
        asset_file = safe_asset(root, asset.get("path"), "asset")
        declared(asset_file, asset, f"asset {asset.get('path', '<unknown>')}")
    return {"routes": len(routes), "files": len(inventory)}


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("export", type=Path, help="gandr export directory containing hosting.json")
    args = parser.parse_args()
    try:
        summary = validate(args.export)
    except (ValueError, OSError) as exc:
        parser.error(str(exc))
    print(f"PASS static export: {summary['routes']} routes, {summary['files']} files")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())

#!/usr/bin/env python3
"""Build the canonical typed Markdown example as a native static artifact."""
from hashlib import sha256
from pathlib import Path
import json
import subprocess

ROOT = Path(__file__).resolve().parents[1]
SOURCE = ROOT / "examples/content/typed-meta.md"
LAYOUT = ROOT / "examples/content/TypedMeta.gsx"
OUT = ROOT / "build/typed-content"
PUBLIC = ROOT / "build/public/typed-content.html"


def digest(path: Path) -> str:
    return sha256(path.read_bytes()).hexdigest()


def main() -> None:
    OUT.mkdir(parents=True, exist_ok=True)
    generated = OUT / "typed_meta_example"
    subprocess.run([
        str(ROOT / "scripts/gsxc"), str(SOURCE), "--layout", str(LAYOUT),
        "--root", "Page", "--namespace", "typed_meta_example", "--out", str(generated),
    ], cwd=ROOT, check=True)

    renderer = OUT / "render.goose"
    renderer.write_text(
        'import std; import typed_meta_example from "' + str(generated) + '"; '
        'fn main() { var body:u8[>..]=[]; let state=typed_meta_example::initial(); '
        'typed_meta_example::html(body,state); print(body); }\n'
    )
    native = OUT / "render"
    subprocess.run([str(ROOT / "scripts/goose"), "build", "--debug", "-o", str(native), str(renderer)], cwd=ROOT, check=True)
    body = subprocess.run([str(native)], cwd=ROOT, check=True, capture_output=True).stdout
    PUBLIC.parent.mkdir(parents=True, exist_ok=True)
    PUBLIC.write_bytes(
        b'<!doctype html><html lang="en"><head><meta charset="utf-8">'
        b'<meta name="viewport" content="width=device-width,initial-scale=1">'
        b'<title>Typed Markdown frontmatter</title></head><body>' + body +
        b'</body></html>\n'
    )
    manifest = {
        "format": 1,
        "source": {"path": str(SOURCE.relative_to(ROOT)), "sha256": digest(SOURCE)},
        "layout": {"path": str(LAYOUT.relative_to(ROOT)), "sha256": digest(LAYOUT)},
        "output": {"path": str(PUBLIC.relative_to(ROOT)), "bytes": PUBLIC.stat().st_size, "sha256": digest(PUBLIC)},
    }
    (OUT / "manifest.json").write_text(json.dumps(manifest, indent=2) + "\n")
    print(PUBLIC)


if __name__ == "__main__":
    main()

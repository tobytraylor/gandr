#!/usr/bin/env python3
"""Focused proof for gsroutes --manifest-only."""
from __future__ import annotations

import hashlib
import json
import os
from pathlib import Path
import shutil
import subprocess
import tempfile


ROOT = Path(__file__).resolve().parents[1]
TOOL = ROOT / "scripts/gsroutes"


def run(routes: Path, output: Path, public: Path, *options: str) -> subprocess.CompletedProcess[str]:
    env = {**os.environ, "GANDR_SOURCE_ROOT": str(ROOT)}
    return subprocess.run(
        [str(TOOL), str(routes), str(output), str(public), *options],
        cwd=ROOT, env=env, text=True, stdout=subprocess.PIPE,
        stderr=subprocess.PIPE,
    )


def main() -> None:
    fixture = Path(tempfile.mkdtemp(prefix=".route-manifest-", dir=ROOT / "website"))
    try:
        routes = fixture / "routes"
        routes.mkdir(parents=True)
        page = routes / "index.gsx"
        page.write_text("fn Page() { return (<main>fixture</main>); }\n")
        out = fixture / "out"
        public = fixture / "public"
        module = "page_" + hashlib.sha256(b"/").hexdigest()
        compiled = out / module
        compiled.mkdir(parents=True)

        manifest = {"head": {"title": "Fixture"}, "events": [], "effects": [], "dependencies": []}
        (compiled / "manifest.json").write_text(json.dumps(manifest) + "\n")
        result = run(routes, out, public, "--manifest-only")
        assert result.returncode == 0, result.stderr
        published = json.loads((out / "manifest.json").read_text())
        assert published["routes"][0]["path"] == "/"
        assert published["routes"][0]["title"] == "Fixture"
        assert published["routes"][0]["sources"][0]["path"].endswith("/index.gsx")
        assert not (out / "routes.goose").exists(), "manifest-only emitted dispatcher"

        # The normal production mode sees the same route metadata and does emit
        # its dispatcher. Its manifest remains byte-equivalent to the lighter
        # mode, proving the optimization only removes serialization work.
        production = fixture / "production"
        shutil.copytree(out, production)
        result = run(routes, production, public, "--emit")
        assert result.returncode == 0, result.stderr
        assert (production / "routes.goose").is_file()
        assert json.loads((production / "manifest.json").read_text()) == published

        # A tampered imported dependency must fail in the lightweight mode just
        # as it does in production; provenance is not weakened by skipping the
        # native dispatcher.
        tampered = fixture / "tampered"
        shutil.copytree(out, tampered)
        bad_manifest = dict(manifest)
        bad_manifest["dependencies"] = [{"path": str(page), "sha256": "0" * 64}]
        (tampered / module / "manifest.json").write_text(json.dumps(bad_manifest) + "\n")
        result = run(routes, tampered, public, "--manifest-only")
        assert result.returncode != 0
        assert "changed after compilation" in result.stderr or "changed after compilation" in result.stdout
        print("PASS manifest-only routing: metadata/source parity, dispatcher omission, tamper rejection")
    finally:
        shutil.rmtree(fixture)


if __name__ == "__main__":
    main()

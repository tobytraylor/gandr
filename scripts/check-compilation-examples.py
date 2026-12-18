#!/usr/bin/env python3
"""Check source fidelity and execution evidence for compilation examples."""
from __future__ import annotations

import hashlib
import json
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
OUT = ROOT / "build/compilation"


def sha(path: Path) -> str:
    return hashlib.sha256(path.read_bytes()).hexdigest()


def main() -> None:
    manifest = json.loads((OUT / "manifest.json").read_text())
    assert manifest["format"] == 1
    for relative, expected in manifest["toolchain"].items():
        assert sha(ROOT / relative) == expected, relative
    for relative, expected in manifest["files"].items():
        path = OUT / relative
        assert path.is_file(), relative
        assert sha(path) == expected, relative
    for example in manifest["examples"]:
        source = ROOT / example["rootSourcePath"]
        projection = OUT / example["artifactRoot"] / example["projection"]
        assert source.is_file() and projection.is_file()
        assert sha(source) == example["sourceHash"] == sha(projection)
        root = OUT / example["artifactRoot"]
        for projection_name, mapping in example["projectionFiles"].items():
            projected = root / projection_name
            assert projected.is_file(), projection_name
            if mapping["artifact"].startswith("source:"):
                original = ROOT / mapping["artifact"][len("source:"):]
            else:
                original = root / mapping["artifact"]
            assert projected.read_bytes() == original.read_bytes(), projection_name
            assert sha(projected) == mapping["sha256"], projection_name
        app = json.loads((root / "project/app.json").read_text())
        assert app["exampleFiles"][0] == "src/App.gsx"
        assert all((root / "project" / relative).is_file() for relative in app["exampleFiles"])
    execution = OUT / "sync/execution.html"
    html = execution.read_text()
    assert "<span data-gs-text=\"1\">3</span>" in html
    assert "<span data-gs-text=\"2\">6</span>" in html
    excerpts = json.loads((OUT / "async-static/async-excerpts.json").read_text())
    generated_tasks = OUT / "async-static" / excerpts["generatedPath"]
    assert excerpts["lines"] and excerpts["generatedHash"] == sha(generated_tasks)
    trace = (OUT / "async-static/dispatch-trace.txt").read_text()
    assert trace.count("start owner=") == 8
    lines = trace.splitlines()
    assert all(line.startswith("start owner=") for line in lines[:8])
    assert all(line.startswith("complete owner=") for line in lines[8:16])
    assert len(lines) == 18
    assert trace.count("complete owner=") == 8
    assert trace.count("accepted=true") == 8
    assert "before-render status=2 has_view=true valid=true values=14,54,94,134" in trace
    assert trace.rstrip().endswith("render model::html")
    print("compilation examples: pass (source fidelity, generated hashes, native execution evidence)")


if __name__ == "__main__":
    main()

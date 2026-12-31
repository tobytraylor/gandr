#!/usr/bin/env python3
"""Refresh the Learn source association registry from canonical build evidence.

The registry is metadata-only: DocsSidebar owns lesson order,
website/examples/catalog.goose owns catalog identity, and gsdoc's verified
documentation plan owns inline snippet bodies and build results. This command
refreshes hashes and verified inline context without copying or generating
projects.
"""
from __future__ import annotations

import argparse
import hashlib
import json
import subprocess
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
REGISTRY = ROOT / "website/learn/examples.json"
DOC_REPORT = ROOT / "build/documentation-examples.json"
AUDIT = ROOT / "build/dec25-release/learn-alignment/source-audit.json"


def digest(path: str) -> str | None:
    p = ROOT / path
    return hashlib.sha256(p.read_bytes()).hexdigest() if p.is_file() else None


def sidebar_routes(output: Path | None = None) -> list[str]:
    if output is None:
        output = ROOT / "build/learn-curriculum/learn-curriculum.json"
        output.parent.mkdir(parents=True, exist_ok=True)
        subprocess.run([str(ROOT / "scripts/gslearn"), str(ROOT / "website/components.gsx"), str(output)],
                       cwd=ROOT, check=True, stdout=subprocess.DEVNULL)
    nav = json.loads(output.read_text())
    return [lesson["url"] for section in nav["sections"] for group in section["groups"]
            for lesson in group["lessons"]]


def refresh_hashes(registry: dict) -> list[dict[str, str]]:
    missing = []
    for example_id, example in registry["examples"].items():
        for group in ("sourceFiles", "projectFiles"):
            for item in example.get(group, []):
                item["sha256"] = digest(item["path"])
                if not item["sha256"]:
                    missing.append({"example": example_id, "path": item["path"]})
    return missing


def refresh_inline(registry: dict) -> None:
    report = json.loads(DOC_REPORT.read_text())
    plan = json.loads(Path(report["plan"]).read_text())
    observations = {case["id"]: case for case in report.get("cases", [])}
    for case in plan.get("cases", []):
        item = registry["examples"].get("doc-inline:" + case["id"])
        if not item:
            continue
        observed = observations.get(case["id"], {})
        item["root"] = case.get("root", "")
        item["profile"] = case.get("mode", "")
        item["sourceContext"] = {
            "line": case.get("line"),
            "body": case.get("body", ""),
            "prefix": case.get("prefix", ""),
            "suffix": case.get("suffix", ""),
            "include": bool(case.get("include", False)),
        }
        item["verification"] = {
            "mode": case.get("mode", ""),
            "status": observed.get("status", ""),
            "preview": bool(case.get("preview")),
            "sourceSha256": observed.get("sourceSha256", case.get("sourceSha256", "")),
            "inputSha256": observed.get("inputSha256", case.get("inputSha256", "")),
            "nativeSha256": observed.get("nativeSha256", ""),
            "wasmSha256": observed.get("wasmSha256", ""),
        }
        item["siteExecution"] = (
            "documentation-preview" if case.get("preview")
            else "documentation-compile" if case.get("mode") == "compile"
            else "documentation-run"
        )
        item["contract"] = {
            "kind": "docs-inline",
            "root": item["root"],
            "profile": item["profile"],
            "sourceFiles": item.get("sourceFiles", []),
            "sourceContext": item["sourceContext"],
            "verification": item["verification"],
        }


def audit(registry: dict, missing: list[dict[str, str]]) -> dict:
    unresolved = [
        {"lesson": route, "items": lesson["unresolved"]}
        for route, lesson in registry["lessons"].items()
        if lesson.get("unresolved")
    ]
    lesson_classes: dict[str, int] = {}
    execution: dict[str, int] = {}
    for lesson in registry["lessons"].values():
        key = lesson["classification"]
        lesson_classes[key] = lesson_classes.get(key, 0) + 1
    for example in registry["examples"].values():
        key = example.get("execution", "unknown")
        execution[key] = execution.get(key, 0) + 1
    return {
        "format": 1,
        "inventory": str(REGISTRY.relative_to(ROOT)),
        "authority": registry["authority"],
        "counts": {
            "navLessons": len(registry["lessons"]),
            "canonicalExamples": len(registry["examples"]),
            "lessonClassifications": lesson_classes,
            "exampleExecutions": execution,
            "lessonsWithUnresolved": len(unresolved),
            "missingCanonicalFiles": len(missing),
        },
        "unresolvedLessons": unresolved,
        "missingCanonicalFiles": missing,
        "verification": {
            "docsPlan": str(DOC_REPORT.relative_to(ROOT)),
            "sourceHashes": "sha256 refreshed for every mapped source/project file",
        },
        "limits": [
            "DocsSidebar owns curriculum order; this audit does not duplicate order.",
            "Catalog and documentation-plan metadata are evidence, not new qualification.",
            "No projects are generated or source files moved.",
        ],
        "status": "inventory-complete-with-explicit-unresolved-contexts",
    }


def main() -> int:
    parser = argparse.ArgumentParser()
    parser.add_argument("--check", action="store_true")
    parser.add_argument("--nav", type=Path, help="reuse the curriculum just extracted by the caller")
    args = parser.parse_args()
    registry = json.loads(REGISTRY.read_text())
    routes = sidebar_routes(args.nav)
    listed = list(registry["lessons"])
    if set(routes) != set(listed):
        raise SystemExit("Learn lesson registry differs from DocsSidebar; regenerate associations before publishing")
    refresh_inline(registry)
    missing = refresh_hashes(registry)
    result = json.dumps(registry, ensure_ascii=False, indent=2, sort_keys=True) + "\n"
    report = json.dumps(audit(registry, missing), ensure_ascii=False, indent=2) + "\n"
    if args.check:
        if result != REGISTRY.read_text() or report != (AUDIT.read_text() if AUDIT.exists() else ""):
            raise SystemExit("Learn source inventory is stale; run without --check")
    else:
        if result != REGISTRY.read_text():
            REGISTRY.write_text(result)
        AUDIT.parent.mkdir(parents=True, exist_ok=True)
        if not AUDIT.is_file() or report != AUDIT.read_text():
            AUDIT.write_text(report)
    print(f"learn inventory: {len(routes)} lessons, {len(registry['examples'])} examples")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())

"""Generator-only route planner capacity and rollback proof.

This deliberately stops at the route-discovery/plan mode of ``gsroutes``.  It does not compile
pages, emit Wasm, start a listener, or build the website shell.
"""

from __future__ import annotations

import hashlib
import json
import os
from pathlib import Path
import subprocess
import tempfile


ROOT = Path(__file__).resolve().parents[1]
TOOL = ROOT / "scripts" / "gsroutes"
OUT = Path(os.environ.get("GANDR_ROUTE_CAPACITY_OUT", ROOT / "build" / "route-capacity"))
LIMIT = 1024


def tree_snapshot(path: Path) -> dict[str, str]:
    result = {}
    if not path.exists():
        return result
    for item in sorted(path.rglob("*")):
        if item.is_file():
            result[str(item.relative_to(path))] = hashlib.sha256(item.read_bytes()).hexdigest()
    return result


def make_routes(root: Path, count: int) -> Path:
    routes = root / f"routes-{count}"
    routes.mkdir(parents=True, exist_ok=True)
    (routes / "index.gsx").write_text(
        "fn Page() { return (<main><p>route-0000</p></main>); }\n",
        encoding="utf-8",
    )
    for index in range(1, count):
        (routes / f"page-{index:04d}.gsx").write_text(
            f"fn Page() {{ return (<main><p>route-{index:04d}</p></main>); }}\n",
            encoding="utf-8",
        )
    return routes


def run_planner(routes: Path, output: Path, public: Path) -> subprocess.CompletedProcess[str]:
    return subprocess.run(
        [str(TOOL), str(routes), str(output), str(public)],
        cwd=ROOT,
        text=True,
        capture_output=True,
        check=False,
    )


def load_plan(output: Path, expected: int) -> dict:
    plan_path = output / "plan.json"
    assert plan_path.is_file(), f"missing planner output: {plan_path}"
    plan = json.loads(plan_path.read_text(encoding="utf-8"))
    routes = plan.get("routes")
    assert isinstance(routes, list) and len(routes) == expected, (expected, plan)
    paths = [entry.get("path") for entry in routes]
    modules = [entry.get("module") for entry in routes]
    assert paths == sorted(paths), "route paths are not sorted"
    assert len(paths) == len(set(paths)) == expected, "route paths are not unique"
    assert len(modules) == len(set(modules)) == expected, "route modules are not unique"
    return plan


def main() -> None:
    OUT.mkdir(parents=True, exist_ok=True)
    checks = []

    with tempfile.TemporaryDirectory(prefix="fixture-", dir=OUT) as temp_name:
        fixture = Path(temp_name)
        public = fixture / "public"
        public.mkdir()
        for count in (512, 513, 1024):
            output = fixture / f"output-{count}"
            result = run_planner(make_routes(fixture, count), output, public)
            assert result.returncode == 0, result.stdout + result.stderr
            load_plan(output, count)
            checks.append({"count": count, "status": "accepted", "routes": count})

        output = fixture / "output-1024"
        before = tree_snapshot(output)
        too_many = run_planner(make_routes(fixture, 1025), output, public)
        expected_error = "route count exceeds first-slice limit 1024"
        assert too_many.returncode != 0, too_many.stdout + too_many.stderr
        assert expected_error in too_many.stderr, too_many.stderr
        after = tree_snapshot(output)
        assert before == after, "1025-route rejection changed prior planner output"
        checks.append({
            "count": 1025,
            "status": "rejected",
            "diagnostic": expected_error,
            "priorOutputPreserved": True,
        })

        report = {
            "status": "passed",
            "tool": str(TOOL),
            "mode": "discovery-plan-only",
            "limit": LIMIT,
            "checks": checks,
            "compiledPages": False,
            "listenerStarted": False,
            "wasmEmitted": False,
        }

    report_path = OUT / "qualification.json"
    report_path.write_text(json.dumps(report, indent=2) + "\n", encoding="utf-8")
    print(f"PASS route planner capacity: {len(checks)} checks; report={report_path}")


if __name__ == "__main__":
    main()

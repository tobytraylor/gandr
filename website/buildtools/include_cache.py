#!/usr/bin/env python3
"""Content-verified per-route cache for the Goose example include planner.

The planner remains the authority for AST discovery.  This wrapper only splits
the already validated request into route-sized jobs and combines their JSON
results.  A route is reused only when its request inputs, selected generated
modules, catalog index, and shared inputs still have the recorded bytes.
"""
from __future__ import annotations

import argparse
import hashlib
import json
from pathlib import Path
import subprocess
import tempfile
from fingerprints import FileDigests


fingerprints = FileDigests()

def digest(path: Path, *, fresh=False) -> str:
    return fingerprints.digest(path, fresh=fresh)


def read(path: Path):
    return json.loads(path.read_text())


def safe_path(root: Path, value: str) -> Path:
    path = Path(value)
    if not path.is_absolute():
        path = root / path
    path = path.resolve()
    if not path.is_file() or not path.is_relative_to(root.resolve()):
        raise ValueError(f"include cache input is not an authored file: {value}")
    return path


def catalog_state(root: Path, catalog: Path) -> tuple[dict[str, str], str]:
    value = read(catalog)
    if value.get("version") != 1 or not isinstance(value.get("modules"), list):
        raise ValueError("unsupported example module catalog")
    modules: dict[str, str] = {}
    aggregate_bytes = bytearray()
    for item in value["modules"]:
        path, sha = item.get("file"), item.get("sha256")
        if not isinstance(path, str) or not isinstance(sha, str) or len(sha) != 64:
            raise ValueError("invalid example module catalog entry")
        source = safe_path(root, path)
        if digest(source) != sha:
            raise ValueError(f"example module catalog is stale: {path}")
        if path in modules:
            raise ValueError(f"duplicate example module catalog entry: {path}")
        modules[path] = sha
        aggregate_bytes.extend(source.read_bytes())
    aggregate = value.get("aggregateSha256")
    if not isinstance(aggregate, str) or len(aggregate) != 64:
        raise ValueError("invalid example aggregate identity")
    aggregate_path = value.get("aggregate")
    if not isinstance(aggregate_path, str):
        raise ValueError("invalid example aggregate path")
    aggregate_file = safe_path(root, aggregate_path)
    if digest(aggregate_file) != aggregate:
        raise ValueError("example aggregate provenance mismatch")
    if hashlib.sha256(aggregate_bytes).hexdigest() != aggregate:
        raise ValueError("example module catalog does not reconstruct aggregate")
    return modules, digest(catalog)


def route_input_hashes(root: Path, route: dict, selected: list[str], shared: list[str],
                       modules: dict[str, str], catalog_hash: str) -> dict[str, str]:
    values = {"@catalog": catalog_hash}
    for value in [route["file"], *route.get("layouts", []), *route.get("includes", []), *shared]:
        path = safe_path(root, value)
        values[value] = digest(path)
    for value in selected:
        if value in modules:
            values[value] = modules[value]
    return values


def planner_run(planner: Path, catalog: Path, request: dict, root: Path) -> dict:
    with tempfile.TemporaryDirectory(prefix="gandr-include-route-") as directory:
        request_path, output_path = Path(directory) / "request.json", Path(directory) / "output.json"
        request_path.write_text(json.dumps(request, sort_keys=True) + "\n")
        subprocess.run([str(planner), str(catalog), str(request_path), str(output_path)], cwd=root, check=True)
        result = read(output_path)
    # The planner records every file it reads, including this ephemeral
    # one-route request. It is not authored provenance and disappears with the
    # temporary directory; the stable outer request is checked by the cache.
    result["inputs"] = [item for item in result.get("inputs", [])
                        if item.get("file") != str(request_path)]
    if result.get("version") != 1 or len(result.get("routes", [])) != len(request["routes"]):
        raise ValueError("include planner returned an invalid route result")
    return result


def matches(root: Path, inputs: dict, *, fresh=False) -> bool:
    if not isinstance(inputs, dict):
        return False
    try:
        expected = []
        for name, value in inputs.items():
            if not isinstance(name, str) or not isinstance(value, str):
                return False
            if not name.startswith("@"):
                expected.append((safe_path(root, name), value))
        fingerprints.verify(expected, fresh=fresh)
        return True
    except (OSError, ValueError):
        return False


def entry_hash(value: dict) -> str:
    payload = {key: value.get(key) for key in ("request", "includes", "inputs")}
    return hashlib.sha256(json.dumps(payload, sort_keys=True).encode()).hexdigest()


def main() -> None:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--root", type=Path, required=True)
    parser.add_argument("--planner", type=Path, required=True)
    parser.add_argument("--catalog", type=Path, required=True)
    parser.add_argument("--request", type=Path, required=True)
    parser.add_argument("--output", type=Path, required=True)
    parser.add_argument("--cache", type=Path, required=True)
    args = parser.parse_args()
    root = args.root.resolve()
    catalog = args.catalog.resolve()
    request_hash = digest(args.request)
    request = read(args.request)
    shared = request.get("shared")
    routes = request.get("routes")
    if not isinstance(shared, list) or not isinstance(routes, list):
        raise ValueError("include request needs shared and routes arrays")
    modules, catalog_hash = catalog_state(root, catalog)
    previous = read(args.cache) if args.cache.is_file() else {"version": 1, "routes": {}, "inputs": {}}
    if (previous.get("version") != 1 or not isinstance(previous.get("routes"), dict)
            or not isinstance(previous.get("inputs", {}), dict)):
        previous = {"version": 1, "routes": {}, "inputs": {}}
    planner_hash = digest(args.planner.resolve())
    context_sources = [Path(__file__).resolve(), Path(__file__).with_name('fingerprints.py').resolve()]
    def context_identity(*, fresh=False):
        values = [str(p) + ':' + digest(p, fresh=fresh) for p in context_sources]
        return hashlib.sha256('\n'.join(values).encode()).hexdigest()
    context_hash = context_identity()
    global_inputs = dict(previous.get("inputs", {}))
    cache_context_matches = (previous.get("catalog") == catalog_hash
                             and previous.get("planner") == planner_hash
                             and previous.get("context") == context_hash)
    global_valid = matches(root, global_inputs)
    if not global_valid or not cache_context_matches:
        global_inputs = {}
    global_changed = not global_valid or not cache_context_matches
    current: dict[str, dict] = {}
    misses: list[dict] = []
    reusable: dict[str, dict] = {}
    for route in routes:
        path = route.get("path")
        if not isinstance(path, str) or not isinstance(route.get("file"), str):
            raise ValueError("invalid include route")
        old = previous["routes"].get(path)
        selected = old.get("includes", []) if isinstance(old, dict) else []
        inputs = route_input_hashes(root, route, selected, shared, modules, catalog_hash)
        old_inputs = old.get("inputs", {}) if isinstance(old, dict) else {}
        old_valid = (matches(root, old_inputs) and isinstance(old, dict)
                     and old.get("sha256") == entry_hash(old))
        if (not global_changed and isinstance(old, dict) and old.get("request") == route
                and old_valid
                and all(inputs.get(name) == sha for name, sha in old_inputs.items() if name in inputs)
                and isinstance(old.get("includes"), list)):
            reusable[path] = old
        else:
            misses.append(route)
    planned_by_path: dict[str, tuple[dict, dict]] = {}
    built = reused = 0
    if misses:
        planned = planner_run(args.planner.resolve(), catalog, {"shared": shared, "routes": misses}, root)
        # Route source files and explicitly selected shared/layout files are
        # owned by their route cache entries.  The planner's remaining reads
        # (catalog/module closure, imported helpers, and planner-wide state)
        # are shared provenance.  Keeping route files out of this set is what
        # lets a prose edit rebuild one route without invalidating every hit;
        # conservative shared invalidation still protects transitive imports.
        route_owned = set(shared)
        for route in misses:
            route_owned.add(route["file"])
            route_owned.update(route.get("layouts", []))
            route_owned.update(route.get("includes", []))
        route_owned = {safe_path(root, value) for value in route_owned}
        # Validate batch provenance once, rather than once per missed route.
        for item in planned.get("inputs", []):
            name, expected = item.get("file"), item.get("sha256")
            if not isinstance(name, str) or not isinstance(expected, str) or len(expected) != 64:
                raise ValueError("invalid planner input provenance")
            source = safe_path(root, name)
            if digest(source) != expected:
                raise ValueError(f"planner input changed during planning: {name}")
            if source not in route_owned:
                global_inputs[name] = expected
        for route, result in zip(misses, planned["routes"]):
            if result.get("path") != route["path"]:
                raise ValueError("include planner changed route order")
            inputs = route_input_hashes(root, route, result.get("includes", []), shared, modules, catalog_hash)
            planned_by_path[route["path"]] = (result, inputs)
    for route in routes:
        path = route["path"]
        if path in reusable:
            old = reusable[path]
            current[path] = old
            reused += 1
        else:
            result, inputs = planned_by_path[path]
            current[path] = {"request": route, "includes": result.get("includes", []), "inputs": inputs}
            current[path]["sha256"] = entry_hash(current[path])
            built += 1
    output_routes = [{"path": route["path"], "includes": current[route["path"]]["includes"]} for route in routes]
    all_inputs: dict[str, str] = dict(global_inputs)
    for value in current.values():
        all_inputs.update((name, sha) for name, sha in value["inputs"].items() if not name.startswith("@"))
    output = {"version": 1, "routes": output_routes,
              "inputs": [{"file": name, "sha256": sha} for name, sha in sorted(all_inputs.items())]}
    all_inputs[str(args.request.resolve())] = request_hash
    all_inputs[str(catalog)] = catalog_hash
    if (not matches(root, all_inputs, fresh=True) or digest(args.planner.resolve(), fresh=True) != planner_hash
            or context_identity(fresh=True) != context_hash):
        raise ValueError("include planner inputs changed before publication")
    output["inputs"] = [{"file": name, "sha256": sha} for name, sha in sorted(all_inputs.items())]
    args.output.parent.mkdir(parents=True, exist_ok=True)
    temp_output = args.output.with_name(args.output.name + ".tmp")
    temp_output.write_text(json.dumps(output, sort_keys=True) + "\n")
    temp_output.replace(args.output)
    args.cache.parent.mkdir(parents=True, exist_ok=True)
    temporary = args.cache.with_name(args.cache.name + ".tmp")
    temporary.write_text(json.dumps({"version": 1, "catalog": catalog_hash, "planner": planner_hash,
                                     "context": context_hash,
                                     "inputs": global_inputs,
                                     "routes": current}, sort_keys=True) + "\n")
    temporary.replace(args.cache)
    print(json.dumps({"built": built, "reused": reused, "routes": len(routes)}))


if __name__ == "__main__":
    main()

"""Small doit declaration for the bootstrap ``gsexamples`` action."""
from __future__ import annotations

import json
from pathlib import Path
from typing import Any

_UNREAD = object()


def _path(root: Path, value: Any) -> Path | None:
    if not isinstance(value, (str, Path)) or not value:
        return None
    path = Path(value)
    resolved = path.resolve() if path.is_absolute() else (root / path).resolve()
    return resolved if resolved.is_relative_to(root) else None


def _json(path: Path) -> Any:
    try:
        return json.loads(path.read_text())
    except (OSError, UnicodeDecodeError, json.JSONDecodeError, TypeError):
        return None


def _add(root: Path, deps: set[Path], value: Any) -> bool:
    path = _path(root, value)
    if path is None or not path.is_file():
        return False
    deps.add(path)
    return True


def example_targets(root: Path, *, declarations=_UNREAD) -> set[Path]:
    outputs = root / 'build/site-examples'
    targets = {outputs / name for name in ('examples.gsx', 'manifest.json', 'modules.json',
                                         'source-map/example_sources.goose',
                                         'source-map/sources.json', 'source-map/revision.txt')}
    modules = _json(outputs / 'modules.json')
    if isinstance(modules, dict) and isinstance(modules.get('modules'), list):
        for row in modules['modules']:
            if not isinstance(row, dict) or not isinstance(row.get('file'), str):
                continue
            relative = Path(row['file'])
            if not relative.is_absolute() and '..' not in relative.parts and relative.is_relative_to('build/site-examples/modules'):
                targets.add(root / relative)
    if declarations is _UNREAD:
        declarations=declared_nodes(root)
    if declarations:
        targets.add(outputs/'tasks.json')
        for node in declarations.values():targets.update(node['targets'])
    payloads=outputs/'source-map/payloads'
    if payloads.is_dir():
        targets.update(payloads.glob('*.json'))
    return targets


def declared_nodes(root: Path):
    value = _json(root/'build/site-examples/tasks.json')
    if not isinstance(value,dict) or value.get('version')!=1 or value.get('bootstrap') is not True:
        return None
    result={};paths={}
    def resolve(value):
        if not isinstance(value,str):
            return None
        if value not in paths:
            paths[value]=_path(root,value)
        return paths[value]
    for row in value.get('nodes',[]):
        if not isinstance(row,dict) or not isinstance(row.get('name'),str) or row['name'] in result:
            raise ValueError('Invalid example task declaration')
        if not isinstance(row.get('inputs'),list) or not isinstance(row.get('targets'),list):
            raise ValueError('Invalid example task file lists')
        inputs={resolve(p) for p in row['inputs']};targets={resolve(p) for p in row['targets']}
        if None in inputs or None in targets or any(not p.is_relative_to(root/'build/site-examples') for p in targets):
            raise ValueError('Unsafe example task declaration')
        result[row['name']]={'inputs':inputs,'targets':targets}
    return result if 'navigation' in result and 'assembly' in result else None


def _doc_inputs(root: Path, deps: set[Path]) -> bool:
    registry_path = root / "docs/examples.json"
    receipt_path = root / "build/doc-examples/snippets.json"
    registry, receipt = _json(registry_path), _json(receipt_path)
    if not isinstance(registry, dict) or not isinstance(receipt, dict):
        return False
    deps.update((registry_path, receipt_path))
    display = root / "build/doc-examples/snippets.gsx"
    if not display.is_file():
        return False
    deps.add(display)
    report_path, plan_path = _path(root, receipt.get("report")), _path(root, receipt.get("plan"))
    report, plan = (_json(report_path) if report_path else None), (_json(plan_path) if plan_path else None)
    if not isinstance(report, dict) or not isinstance(plan, dict):
        return False
    if not report_path.is_file() or not plan_path.is_file():
        return False
    deps.update((report_path, plan_path))
    if not isinstance(report.get("cases"), list) or not isinstance(plan.get("cases"), list):
        return False
    reports = {x["id"]: x for x in report["cases"] if isinstance(x, dict) and isinstance(x.get("id"), str)}
    plans = {x["id"]: x for x in plan["cases"] if isinstance(x, dict) and isinstance(x.get("id"), str)}
    snippets = registry.get("snippets")
    if not isinstance(snippets, list):
        return False
    valid = True
    for item in snippets:
        if not isinstance(item, dict):
            return False
        if "stdout" not in item:
            continue
        valid = _add(root, deps, item.get("file")) and valid
        case, planned = reports.get(item.get("id")), plans.get(item.get("id"))
        if not isinstance(case, dict) or not isinstance(planned, dict) or case.get("status") != "passed":
            valid = False
            continue
        directory = _path(root, planned.get("directory"))
        if directory is None or not directory.is_dir():
            valid = False
            continue
        if not _add(root, deps, directory / "native"):
            valid = False
        if case.get("wasmSha256") and not _add(root, deps, directory / "client.wasm"):
            valid = False
    return valid


def example_files(root: str | Path, *, declarations=_UNREAD, targets=None,
                  bootstrap=None) -> tuple[set[Path], set[Path], bool]:
    """Return exact bootstrap dependencies, generated targets, and validity."""
    root = Path(root).resolve()
    deps: set[Path] = set()
    outputs = root / "build/site-examples"
    manifest_path, modules_path = outputs / "manifest.json", outputs / "modules.json"
    if declarations is _UNREAD:
        declarations=declared_nodes(root)
    targets = example_targets(root,declarations=declarations) if targets is None else set(targets)
    valid = True
    # The native bootstrap already inventories imported packages/toolchains.
    # Reuse its declarations instead of a second directory list in Python.
    from .generation_tasks import _bootstrap_files
    if bootstrap is None:
        files, _, boot_valid, _ = _bootstrap_files(root,'gsexamples')
    else:
        files, boot_valid = bootstrap
    deps.update(files);valid=boot_valid and valid
    if declarations:
        for node in declarations.values():deps.update(node['inputs'])
        return deps,targets,valid and all(path.is_file() for path in deps)
    manifest, modules = _json(manifest_path), _json(modules_path)
    if not isinstance(manifest, dict) or not isinstance(modules, dict):
        return deps, targets, False
    entries, module_rows = manifest.get("examples"), modules.get("modules")
    if manifest.get("version") != 1 or not isinstance(entries, list) or modules.get("version") != 1 or not isinstance(module_rows, list):
        valid = False
    for row in module_rows if isinstance(module_rows, list) else []:
        if not isinstance(row, dict) or not isinstance(row.get("file"), str):
            valid = False
            continue
        module = _path(root, row["file"])
        if module is None:
            valid = False
        else:
            targets.add(module)
    aggregate = _path(root, modules.get("aggregate"))
    if aggregate is not None:
        targets.add(aggregate)
    else:
        valid = False
    for entry in entries if isinstance(entries, list) else []:
        if not isinstance(entry, dict) or not isinstance(entry.get("source"), str) or not isinstance(entry.get("path"), str):
            valid = False
            continue
        valid = _add(root, deps, entry["source"]) and valid
        project = entry.get("project")
        if project:
            project_path = _path(root, project)
            if project_path is None or not project_path.is_dir():
                valid = False
            elif (project_path / "app.json").is_file():
                deps.add(project_path / "app.json")
        files = entry.get("projectFiles", [])
        if not isinstance(files, list):
            valid, files = False, []
        for item in files:
            if not isinstance(item, dict) or not isinstance(item.get("path"), str) or not project:
                valid = False
                continue
            valid = _add(root, deps, str(project).rstrip("/") + "/" + item["path"]) and valid
        if not entry.get("chapter"):
            section = entry.get("section")
            slug = entry.get("path", "").rstrip("/").rsplit("/", 1)[-1]
            folder = "learn/examples" if section == "examples" else "samples" if section == "samples" else None
            if folder is None:
                valid = False
            else:
                wrapper = root / "website/routes" / folder / (slug or "index")
                wrapper = wrapper.with_suffix(".gsx")
                valid = _add(root, deps, wrapper.relative_to(root).as_posix()) and valid
    valid = _doc_inputs(root, deps) and valid
    return deps, targets, valid

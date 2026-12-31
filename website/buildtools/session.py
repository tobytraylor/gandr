"""Bounded coordination for repeated website prerequisite commands.

A per-invocation registry avoids duplicate work; the existing stage cache carries
verified prerequisites across invocations. Both require source/tool identities,
exact commands and checked public/private output bytes.
"""
from __future__ import annotations

import ast
import hashlib
import re
import json
import os
from pathlib import Path
import shutil
import subprocess
import sys
import time
from typing import Iterable

sys.path.insert(0, str(Path(__file__).resolve().parents[2] / "scripts"))
from gandr_build_cache import run_cached_stage
try:
    from .fingerprints import FileDigests
except ImportError:
    from fingerprints import FileDigests


# One audited declaration per shared prerequisite; both callers use its key.
SHARED_STAGES = {
 'async-diagnostics': ('tests/async_diagnostic_locations.py', ('build/async-diagnostic-locations',)),
 'async-submit': ('scripts/build-async-submit.py', ('build/async-submit', 'build/public/async-submit.wasm', 'build/public/async-submit.html')),
 'async-keyboard': ('scripts/build-async-keyboard.py', ('build/async-keyboard', 'build/public/async-keyboard.wasm', 'build/public/async-keyboard.html')),
 'async-helpers': ('scripts/build-async-helpers.py', ('build/async-helpers', 'build/public/async-helpers.wasm', 'build/public/async-helpers.html')),
 'async-focus': ('scripts/build-async-focus.py', ('build/async-focus', 'build/public/async-focus.wasm', 'build/public/async-focus.html')), 'async-constants': ('scripts/build-async-constants.py', ('build/async-constants', 'build/public/async-constants.wasm', 'build/public/async-constants.html')), 'async-choice': ('scripts/build-async-choice.py',
                  ('build/async_choice', 'build/public/async-choice.wasm')),
 'streaming-http': ('scripts/build-streaming-http.py', ('build/stream_output',)),
 'stream-loading-http': ('scripts/build-stream-loading-http.py', ('build/async-core-batch/loading',)),
 'async-string-args': ('scripts/build-async-string-args.py',
                       ('build/async-string-args', 'build/public/async-string-args.wasm')),
 'nested-children': ('scripts/build-nested-children.py',
                     ('build/async-core-batch/children', 'build/public/nested-children.wasm')),
 'nested-draft': ('scripts/build-nested-draft.py',
                  ('build/nested-draft', 'build/public/nested-draft.wasm')),
 'nested-record-effect': ('scripts/build-nested-record-effect.py',
                          ('build/nested-record-effect', 'build/public/nested-record-effect.wasm')),
 'nested-record-callback': ('scripts/build-nested-record-callback.py',
                            ('build/nested-record-callback',
                             'build/public/nested-record-callback.wasm')),
 'imported-record-text': ('scripts/build-imported-record-text.py',
                          ('build/imported-record-text', 'build/public/imported-record-text.wasm')),
 'auth': ('scripts/build-auth.py', ('build/auth-app', 'build/public/auth-app.wasm')),
 'auth-reads': ('examples/auth_reads/build.py', ('build/auth-reads', 'build/public/auth-reads.wasm')),
 'database-reads': ('examples/database_reads/build.py',
                    ('build/database_reads', 'build/public/database-reads.wasm', 'build/packages/db')),
 'branch-dependencies': ('examples/branch_dependencies/build.py',
                         ('build/branch-dependencies', 'build/public/branch-dependencies.wasm')),
 'ui-extension': ('extensions/ui/build.py',
                  ('build/packages/ui',
                   'build/public/ui-primitives.wasm',
                   'build/public/ui-primitives.css'))}

# Stage-specific example roots; shared tooling is deliberately conservative.
# Unlike the former repository-wide fingerprint, edits to a lesson, page, or
# unrelated example do not invalidate these proofs. Directory inventories catch
# added/deleted imports as well as edits to existing files. Website catalogs,
# hosts and publication helpers follow each recipe; they are not universal
# compiler inputs.
COMMON_INPUTS = ("packages", "bindings", "third_party", "config",
                 "scripts/compiler_bootstrap.py", "scripts/gsxc", "scripts/goose",
                 "docs/contributing/api-links.md", "package.json", "package-lock.json")
STAGE_INPUTS = {
    "async-diagnostics": ("examples/tooling/async-diagnostics", "examples/async_constants"),
    "async-submit": ("examples/async_submit", "examples/async_constants"),
    "async-keyboard": ("examples/async_keyboard", "examples/async_constants"),
    "async-helpers": ("examples/async_helpers", "examples/async_constants"),
    "async-focus": ("examples/async_focus", "examples/async_constants"),
    "async-constants": ("examples/async_constants",),
    "async-choice": ("examples/async_choice",),
    "streaming-http": ("examples/streaming", "examples/async"),
    "stream-loading-http": ("examples/streaming", "examples/async"),
    "async-string-args": ("examples/async_string_args",),
    "nested-children": ("examples/async",),
    "nested-draft": ("examples/records", "examples/text"),
    "nested-record-effect": ("examples/reactivity/NestedRecordEffect.gsx", "examples/text"),
    "nested-record-callback": ("examples/components/NestedRecordCallback.gsx", "examples/text"),
    "imported-record-text": ("examples/modules/record-text", "examples/text"),
    "auth": ("examples/auth_app", "extensions/auth", "website/host"),
    "auth-reads": ("examples/auth_reads", "extensions/auth"),
    "database-reads": ("examples/database_reads", "extensions/db"),
    "branch-dependencies": ("examples/branch_dependencies",),
    "ui-extension": ("extensions/ui", "docs/extensions/ui"),
    "async-dependencies-proof": ("examples/async_dependencies", "examples/async"),
    "modules-proof": ("examples/modules",),
    "server-record-parameters-proof": ("examples/server_functions",),
    "independent-branches-proof": ("examples/branch_dependencies",),
    "i18n-proof": ("examples/i18n_gsx", "extensions/i18n"),
    "checkbox-proof": ("examples/async_checkbox", "examples/async_constants"),
    "callback-reset-proof": ("examples/callbacks",),
    "nested-records-proof": ("examples/records",),
    "keyed-checkbox-proof": ("examples/reactivity/examples/KeyedCheckbox.gsx",),
    "indexed-draft-proof": ("examples/stores",),
    "record-callback-proof": ("examples/components/RecordCallback.gsx",),
    "enum-callback-proof": ("examples/components/EnumCallback.gsx", "extensions/i18n", "build/packages/i18n"),
    "record-effect-proof": ("examples/reactivity/RecordEffect.gsx",),
    "imported-record-proof": ("examples/modules/record-result",),
    "record-arguments-proof": ("examples/modules/record-args",),
}
PROOF_STAGES = {
    "async-dependencies-proof": ("tests/async_dependencies.py", ("build/async-dependencies",)),
    "modules-proof": ("tests/gsx_modules.py", ()), # Temporary artifacts; retain the successful log.
    "server-record-parameters-proof": ("tests/server_record_parameters.py", ("build/server-record-parameters",)),
    "independent-branches-proof": ("tests/independent_branches.py", ("build/independent-branches", "build/public/independent-branches.wasm")),
    "i18n-proof": ("scripts/build-i18n-gsx.py", ("build/i18n-gsx", "build/packages/i18n")),
    "checkbox-proof": ("tests/async_checkbox.py", ("build/async_checkbox", "build/public/async-checkbox.wasm")),
    "callback-reset-proof": ("scripts/build-callback-reset.py", ("build/callback-reset",)),
    "nested-records-proof": ("scripts/build-nested-records.py", ("build/nested-records",)),
    "keyed-checkbox-proof": ("tests/keyed_checkbox.py", ("build/keyed_checkbox",)),
    "indexed-draft-proof": ("scripts/build-indexed-draft.py", ("build/indexed-draft",)),
    "record-callback-proof": ("scripts/build-record-callback.py", ("build/record-callback",)),
    "enum-callback-proof": ("scripts/build-enum-callback.py", ("build/enum-callback",)),
    "record-effect-proof": ("scripts/build-record-effect.py", ("build/record-effect",)),
    "imported-record-proof": ("scripts/build-imported-record.py", ("build/imported-record", "build/imported-record-calls")),
    "record-arguments-proof": ("scripts/build-record-arguments.py", ("build/record-arguments", "build/record-arguments-calls")),
}

# script, generated output trees/files, application source roots, command options.
# Website-only mode omits test fixtures; direct builder/test invocations keep them.
PRODUCER_STAGES = {
    "solid-demos": ("scripts/build-solid.py", ("build/solid_app", "build/solid_examples", "build/keyed_users", *["build/public/solid"+suffix+".wasm" for suffix in ("", "-shipping", "-cart", "-props", "-stores", "-callbacks", "-flush", "-checkbox", "-bool-callbacks", "-keyed")]), ("examples/reactivity",), ()),
    "streams-demo": ("scripts/build-streams.py", ("build/public/streams.wasm",), ("packages/runtime/streams",), ()),
    "tasks-demo": ("scripts/build-tasks.py", ("build/public/tasks.wasm",), ("packages/runtime/tasks",), ()),
    "compiled-async-demo": ("scripts/build-async.py", ("build/compiled_async", "build/public/compiled-async.wasm"), ("examples/async",), ()),
    "async-signals-demo": ("scripts/build-async-signals.py", ("build/async_signals", "build/public/async-signals.wasm"), ("examples/async",), ()),
    "static-async-demo": ("scripts/build-static-async.py", ("build/static_async_components", "build/public/static-components.wasm"), ("examples/async",), ()),
    "independent-children-demo": ("scripts/build-independent-children.py", ("build/independent_children", "build/public/independent-children.wasm"), ("examples/async",), ()),
    "conditional-children-demo": ("scripts/build-conditional-children.py", ("build/conditional_children", "build/public/conditional-children.wasm"), ("examples/async",), ()),
    "loading-demo": ("scripts/build-loading.py", ("build/loading", "build/nested_loading", "build/public/loading-boundaries.wasm", "build/public/nested-loading.wasm"), ("examples/async",), ()),
    "reveal-demo": ("scripts/build-reveal.py", ("build/reveal", "build/public/reveal-boundaries.wasm"), ("examples/async",), ()),
    "nested-reveal-demo": ("scripts/build-nested-reveal.py", ("build/nested-reveal", "build/public/nested-reveal.wasm"), ("examples/async",), ()),
    "dashboard-demo": ("examples/apps/dashboard/build.py", ("build/apps/dashboard", "build/public/apps/dashboard/app.wasm"), ("examples/apps/dashboard", "examples/async", "scripts/build-server-boundaries.py", "website/public/logo.png"), ()),
    "errored-demo": ("scripts/build-errored.py", ("build/errored", "build/public/errored-boundaries.wasm"), ("examples/async", "tests/fixtures/errored"), ()),
    "nested-errors-demo": ("scripts/build-nested-errors.py", ("build/nested-errors", "build/public/nested-errored.wasm"), ("examples/async",), ()),
    "refresh-demo": ("scripts/build-refresh-async.py", ("build/refresh_async", "build/public/refresh-async.wasm"), ("examples/async",), ()),
    "server-functions-demo": ("scripts/build-server-functions.py", ("build/server_functions", "build/public/server-functions.wasm"), ("examples/server_functions",), ()),
    "record-functions-demo": ("scripts/build-record-functions.py", ("build/async_records", "build/public/async-records.wasm"), ("examples/async_records",), ()),
    "regions-demo": ("scripts/build-regions.py", ("build/public/regions.wasm",), ("packages/runtime/output",), ()),
    "todo-demo": ("examples/apps/todo/build.py", ("build/todo-generated", "build/apps/todo"), ("examples/apps/todo", "website/public/logo.png"), ()),
    "forms-demo": ("scripts/build-forms.py", ("build/forms", "build/public/forms.wasm"), ("examples/forms", "examples/text"), ()),
    "focus-demo": ("scripts/build-focus.py", ("build/focus-events", "build/public/focus-events.wasm"), ("examples/forms", "examples/text"), ()),
    "actions-demo": ("scripts/build-actions.py", ("build/actions", "build/public/server-actions.wasm"), ("examples/actions",), ()),
    "core-demos": ("scripts/build-core-examples.py", ("build/core-examples", *["build/public/"+slug+".wasm" for slug in ("effect-cleanup", "conditional-memo", "string-store", "fragments", "children-slots", "conditional-classes", "string-effects", "custom-attributes", "hidden-panel", "string-callbacks", "named-users", "textarea", "keyboard")], "build/public/conditional-classes.css"), ("examples/reactivity", "examples/components", "examples/text"), ()),
}
for _profile in ("children", "loading-error", "reveal-error"):
    _slug = {"children":"boundary-children", "loading-error":"loading-errored", "reveal-error":"reveal-errored"}[_profile]
    PRODUCER_STAGES["boundary-"+_profile] = ("scripts/build-boundaries.py", ("build/"+_slug, "build/public/"+_slug+".wasm"), ("examples/async",), ("--profile", _profile))
for _profile in ("loading", "errored", "reveal"):
    _slug = "server-"+_profile
    PRODUCER_STAGES[_slug+"-demo"] = ("scripts/build-server-boundaries.py", ("build/"+_slug, "build/public/"+_slug+".wasm"), ("examples/server_boundaries", "examples/async", "examples/apps/dashboard/capabilities.goose"), ("--profile", _profile))
for _profile in ("owned-text", "text-inputs"):
    PRODUCER_STAGES[_profile+"-demo"] = ("scripts/build-text.py", ("build/"+_profile, "build/public/"+_profile+".wasm"), ("examples/text",), ("--profile", _profile))

# Builders that publish verification metadata also depend on that profile's
# actual test/host inputs. Ask the existing Goose plan rather than all tests.
PLAN_PROFILES = {
    "solid-demos": ("shipping", "cart", "props", "bool-callbacks"),
    "actions-demo": ("server-actions",), "forms-demo": ("forms",),
    "focus-demo": ("focus-events",), "refresh-demo": ("async-refresh",),
    "nested-errors-demo": ("nested-errored",), "dashboard-demo": ("dashboard",),
    "owned-text-demo": ("owned-text",), "text-inputs-demo": ("text-inputs",),
    "boundary-children": ("boundary-children",),
    "boundary-loading-error": ("loading-errored",),
    "boundary-reveal-error": ("reveal-errored",),
    "server-loading-demo": ("server-loading",),
    "server-errored-demo": ("server-errored",),
    "server-reveal-demo": ("server-reveal",),
    "core-demos": ("effect-cleanup", "conditional-memo", "string-store", "fragments",
                   "children-slots", "conditional-classes", "string-effects", "custom-attributes",
                   "hidden-panel", "string-callbacks", "named-users", "textarea", "keyboard"),
    "auth": ("auth-application",), "auth-reads": ("auth-reads",),
    "database-reads": ("database-reads",), "branch-dependencies": ("branch-dependencies",),
}

def profile_inputs(root: Path, key: str) -> tuple[str, ...]:
    found = set()
    profiles = PLAN_PROFILES.get(key, ())
    if not profiles:return ()
    result = subprocess.run([str(root/"scripts/gsexamples"), "--verification-plan", *profiles],
                            cwd=root, check=True, capture_output=True, text=True)
    plans = [json.loads(line) for line in result.stdout.splitlines()]
    if len(plans)!=len(profiles):raise ValueError("website producer input plan count changed")
    for profile, plan in zip(profiles, plans):
        if plan.get("id") != profile or plan.get("coverage") != "declared-source-inputs":
            raise ValueError("unexpected website producer input plan: " + profile)
        for row in plan["sourceInputs"]:
            path = Path(row["path"])
            if path.is_absolute() or ".." in path.parts:
                raise ValueError("website producer plan input escapes source root")
            found.add(path.as_posix())
    return tuple(sorted(found))

# Additional dependencies for recipes whose fixture paths are constructed at run
# time. Literal subprocess/file inputs and local imports are followed below.
RECIPE_INPUTS = {
    "nested-children": ("tests/fixtures/conditional_children",),
    "async-dependencies-proof": ("tests/fixtures/async-dependencies", "tests/async_dependencies.mjs"),
    "modules-proof": ("tests/fixtures/modules",),
    "server-record-parameters-proof": ("tests/fixtures/server_record_parameters.goose.in", "tests/server_record_parameters.mjs"),
    "independent-branches-proof": ("tests/independent_branches.mjs",),
    "checkbox-proof": ("scripts/build-async-checkbox.py", "tests/async_checkbox.mjs"),
    "keyed-checkbox-proof": ("scripts/build-keyed-checkbox.py", "tests/keyed_checkbox.mjs"),
    "i18n-proof": ("extensions/i18n/build.py",),
}

def recipe_inputs(root: Path, script: str) -> tuple[str, ...]:
    """Follow local orchestration imports and literal script/fixture inputs.

    Application imports remain covered by the declared source roots above. This
    small recipe closure replaces the former all-tests/all-scripts dependency.
    Missing literal paths stay in the declaration so additions invalidate it.
    """
    pending = [script]
    found = set()
    while pending:
        name = pending.pop()
        if name in found:
            continue
        found.add(name)
        path = root / name
        if not path.is_file():
            continue
        if path.suffix not in (".py", ".mjs", ".js", ".sh", ""):
            continue
        text = path.read_text()
        references = []
        if text.startswith(("#!/usr/bin/env bash", "#!/bin/bash")):
            # Bootstrap launchers declare their tools/inputs in the script.
            # Follow literal repository paths without running or interpreting
            # shell code; framework/package directories are covered by callers.
            references.extend(re.findall(
                r'\$(?:project_dir|\{project_dir\})/((?:scripts|tools|website)/[A-Za-z0-9_./-]+)', text))
        if path.suffix == ".py":
            tree = ast.parse(text, filename=name)
            for node in ast.walk(tree):
                if isinstance(node, ast.Constant) and isinstance(node.value, str):
                    value = node.value
                    if (value.startswith(("scripts/", "tools/", "tests/", "website/", "extensions/"))
                            and not value.endswith("/") and not any(c.isspace() for c in value)
                            and not any(c in value for c in "*{}")):
                        references.append(value)
                    elif "/" not in value and Path(value).suffix in (".py", ".mjs", ".js", ".goose", ".in", ".build"):
                        for base in (path.parent, root/"scripts", root/"tests"):
                            candidate = base / value
                            if candidate.is_file():
                                references.append(candidate.relative_to(root).as_posix())
                if isinstance(node, (ast.Import, ast.ImportFrom)):
                    modules = [a.name for a in node.names] if isinstance(node, ast.Import) else [node.module or ""]
                    for module in modules:
                        if not module:
                            continue
                        for base in (path.parent, root/"scripts", root/"tests", root/"website/buildtools"):
                            candidate = base / (module.replace(".", "/") + ".py")
                            if candidate.is_file() and candidate.is_relative_to(root):
                                references.append(candidate.relative_to(root).as_posix())
        else:
            for value in re.findall(r"(?:from\s*|import\s*)['\"]([^'\"]+)['\"]", text):
                if value.startswith("."):
                    candidate = (path.parent/value).resolve()
                    if candidate.is_relative_to(root):
                        references.append(candidate.relative_to(root).as_posix())
        pending.extend(references)
    return tuple(sorted(found))

EXCLUDED = {".git", ".tools", ".goose-home", "node_modules", "results", "build", "__pycache__",
            ".agents", ".codex", ".aws", ".env", ".env.local", ".pixi", ".venv", ".pytest_cache"}
# These articles are rendered after example generation and can be synchronized
# by gsdoc. They are not inputs to these shared example prerequisites. Extension
# guides remain included (the UI build explicitly verifies its guide).
RENDERED_DOCS = {"design", "learn", "reference", "contributing"}
ENVIRONMENT_KEYS = (
    "CC", "CFLAGS", "CXX", "CXXFLAGS", "GANDR_SOURCE_ROOT", "GANDR_REPO_ROOT",
    "GANDR_TEST_RESULTS_DIR", "GOOSE_HOME", "GOOSE_STDLIB", "LDFLAGS", "PATH",
    "PYTHONPATH", "PYTHONHASHSEED", "NODE_OPTIONS",
    "CPATH", "C_INCLUDE_PATH", "CPLUS_INCLUDE_PATH", "LIBRARY_PATH",
    "PKG_CONFIG_PATH", "PKG_CONFIG_LIBDIR", "SQLITE_PREFIX", "CONDA_PREFIX", "GOOSE_CC",
    "LD_LIBRARY_PATH", "GANDR_GSXC", "GANDR_GOOSE", "GANDR_WASM",
    "GANDR_COMPILER_MODE", "GANDR_DOC_TOOL", "GANDR_WEBSITE_ARTIFACTS_ONLY",
)


def _digest_file(path: Path) -> str:
    h = hashlib.sha256()
    with path.open("rb") as stream:
        for block in iter(lambda: stream.read(1024 * 1024), b""):
            h.update(block)
    return h.hexdigest()


def _digest_path(path: Path, digest_file=_digest_file) -> str:
    if not path.exists() or path.is_symlink():
        return "missing:" + str(path)
    if path.is_file():
        return "file:" + digest_file(path)
    h = hashlib.sha256()
    for child in sorted(path.rglob("*")):
        if child.is_file() and not child.is_symlink():
            h.update(str(child.relative_to(path)).encode())
            h.update(digest_file(child).encode())
    return "directory:" + h.hexdigest()


def _source_files(root: Path, prefixes: Iterable[str] | None = None) -> list[Path]:
    result = []
    if prefixes is not None:
        result = set()
        for prefix in prefixes:
            path = root / prefix
            if path.is_file() and not path.is_symlink():
                result.add(path)
            elif path.is_dir() and not path.is_symlink():
                for base, dirs, names in os.walk(path):
                    dirs[:] = sorted(n for n in dirs if n not in EXCLUDED)
                    result.update(Path(base) / n for n in names if n not in EXCLUDED
                                  and (Path(base) / n).is_file() and not (Path(base) / n).is_symlink())
        return sorted(result)
    for base, dirs, names in os.walk(root):
        folder = Path(base)
        dirs[:] = sorted(name for name in dirs if name not in EXCLUDED
                         and not (folder == root / "docs" and name in RENDERED_DOCS))
        for name in sorted(names):
            if name in EXCLUDED:
                continue
            path = folder / name
            if path.is_file() and not path.is_symlink():
                result.append(path)
    # This contributor document is also the API-lint configuration, not merely
    # rendered prose; website verification plans explicitly depend on it.
    registry = root / "docs/contributing/api-links.md"
    if registry.is_file() and not registry.is_symlink():
        result.append(registry)
    return sorted(result)


def _source_digest(root: Path, prefixes: Iterable[str] | None = None, *, digest_file=_digest_file) -> str:
    h = hashlib.sha256()
    if prefixes is not None:
        for prefix in sorted(prefixes):
            path = root / prefix
            h.update((prefix + (":present" if path.exists() else ":missing")).encode())
    for path in _source_files(root, prefixes):
        h.update(str(path.relative_to(root)).encode())
        h.update(digest_file(path).encode())
        h.update(str(path.stat().st_mode & 0o111).encode())
    return h.hexdigest()


def _outputs(root: Path, prefixes: Iterable[str], *, required: bool = False) -> dict[str, str]:
    found: dict[str, str] = {}
    for prefix in prefixes:
        path = root / prefix
        if path.is_symlink():
            raise ValueError("coordinated output must not be a symlink: " + prefix)
        if required and not path.exists():
            raise RuntimeError("coordinated command omitted required output: " + prefix)
        if path.is_file():
            found[str(path.relative_to(root))] = _digest_file(path) + ":" + str(path.stat().st_mode & 0o111)
        elif path.is_dir():
            for child in sorted(path.rglob("*")):
                if child.is_file() and not child.is_symlink():
                    found[str(child.relative_to(root))] = _digest_file(child) + ":" + str(child.stat().st_mode & 0o111)
    return found


def _environment_digest(environment: dict[str, str] | None = None) -> str:
    """Fingerprint only non-secret toolchain controls, never the full environment."""
    values = os.environ if environment is None else environment
    payload = "\0".join(f"{key}={values.get(key, '')}" for key in ENVIRONMENT_KEYS)
    return hashlib.sha256(payload.encode()).hexdigest()


def _toolchain_paths(root: Path, environment: dict[str, str] | None = None, *, orchestration=True) -> list[Path]:
    values = os.environ if environment is None else environment
    search_path = os.pathsep.join(os.get_exec_path(values))
    paths = [
        Path(sys.executable), root / "scripts/gsxc", root / "scripts/goose", root / "build/gsxc",
        root / ".tools/goose-v2026.6-linux-x64/goose",
        root / ".tools/goose-v2026.6-linux-x64/stdlib",
        root / ".tools/goose-to-wasm-v2026.6-10-linux-x64/bin/goosew",
        root / ".tools/goose-to-wasm-v2026.6-10-linux-x64/stdlib-web",
        root / ".tools/goose-to-wasm-v2026.6-10-linux-x64/host/web",
    ]
    if orchestration:
        paths += [Path(__file__).resolve(), Path(run_cached_stage.__code__.co_filename).resolve()]
    for key in ("GANDR_GSXC", "GANDR_GOOSE", "GANDR_WASM", "GANDR_DOC_TOOL", "GOOSE_STDLIB"):
        if values.get(key):
            paths.append(Path(values[key]))
    node = shutil.which("node", path=search_path)
    if node:
        paths.append(Path(node))
    configured_cc = values.get("GOOSE_CC") or values.get("CC")
    if not configured_cc:
        configured_cc = next((p for name in ("cc", "gcc", "clang")
                              if (p := shutil.which(name, path=search_path))), None)
    if configured_cc:
        paths.append(Path(shutil.which(configured_cc, path=search_path) or configured_cc))
    return sorted({p.resolve() for p in paths})


def _toolchain_digest(root: Path, environment: dict[str, str] | None = None, *, digest_file=_digest_file) -> str:
    h = hashlib.sha256()
    for path in _toolchain_paths(root, environment):
        h.update(str(path).encode())
        h.update(_digest_path(path, digest_file).encode())
    return h.hexdigest()


def _external_inputs(root: Path, key: str) -> list[Path] | None:
    if key not in ("database-reads", "documentation-proof"):
        return []
    metadata = root / "build/packages/db/dependencies.json"
    try:
        values = json.loads(metadata.read_text())["externalInputs"]
        if not isinstance(values, dict) or not values:
            return None
        paths = [Path(p).resolve() for p in values]
        # The linker uses stable .so aliases. Track their resolved targets too,
        # so replacing a symlink cannot keep an old, still-present library valid.
        for library in list(paths):
            if library.name.startswith("libsqlite3.so"):
                for name in ("libsqlite3.so", "libsqlite3.so.0"):
                    alias = library.parent / name
                    if alias.is_file():
                        paths.append(alias.resolve())
        paths = list(set(paths))
        if any(not p.is_file() for p in paths):
            return None
        return sorted(paths)
    except (OSError, ValueError, KeyError, TypeError):
        # First discovery has not happened yet: run normally; never authorize
        # a persistent hit without declared SQLite header/library inputs.
        return None


class BuildSession:
    def __init__(self, root: Path, *, force: bool = False):
        self.root = root.resolve()
        self.force = force
        self.last_result = None
        # Keep freshly closed fingerprints for the next stage in this process.
        # Every stage still closes with fresh reads; nothing is trusted across
        # invocations from stat metadata alone.
        self._digests = FileDigests()
        raw = os.environ.get("GANDR_WEBSITE_BUILD_SESSION")
        self.path = Path(raw).resolve() if raw else None
        self.data: dict[str, dict] = {}
        if self.path and self.path.is_file():
            try:
                value = json.loads(self.path.read_text())
                self.data = value.get("commands", {})
            except (OSError, ValueError, TypeError):
                self.data = {}

    def shared(self, key: str) -> bool:
        script, outputs = SHARED_STAGES[key]
        directories = [p for p in outputs if not p.startswith("build/public/")]
        return self.run(key, [sys.executable, str(self.root / script)], outputs,
                        cwd=self.root, persistent=True, output_dirs=directories,
                        source_prefixes=(*COMMON_INPUTS, *STAGE_INPUTS[key], *RECIPE_INPUTS.get(key, ()),
                                         *recipe_inputs(self.root, script), *profile_inputs(self.root, key)))

    def proof(self, key: str) -> bool:
        script, outputs = PROOF_STAGES[key]
        log = self.root / "build/website-verification" / (key + ".log")
        directories = [p for p in outputs if not p.startswith("build/public/")]
        return self.run(key, [sys.executable, str(self.root / script)],
                        (*outputs, str(log.relative_to(self.root))), cwd=self.root,
                        persistent=True, output_dirs=directories, log_path=log,
                        source_prefixes=(*COMMON_INPUTS, *STAGE_INPUTS[key], *RECIPE_INPUTS.get(key, ()),
                                         *recipe_inputs(self.root, script), *profile_inputs(self.root, key)))

    def producer(self, key: str) -> bool:
        script, outputs, inputs, options = PRODUCER_STAGES[key]
        directories = [p for p in outputs if not p.startswith("build/public/")]
        # Set only on producer subprocesses: proof/test stages retain fixtures.
        environment = {**os.environ, "GANDR_WEBSITE_ARTIFACTS_ONLY": "1"}
        return self.run(key, [sys.executable, str(self.root/script), *options], outputs,
                        cwd=self.root, env=environment, persistent=True, output_dirs=directories,
                        source_prefixes=(*COMMON_INPUTS, *inputs, *recipe_inputs(self.root, script), *profile_inputs(self.root, key)))

    @property
    def enabled(self) -> bool:
        return self.path is not None

    def _write(self) -> None:
        if not self.path:
            return
        self.path.parent.mkdir(parents=True, exist_ok=True)
        temporary = self.path.with_name("." + self.path.name + ".tmp")
        temporary.write_text(json.dumps({"version": 2, "commands": self.data}, sort_keys=True, indent=2) + "\n")
        os.replace(temporary, self.path)

    def run(self, key: str, command: list[str], output_prefixes: Iterable[str], *, cwd: Path | None = None,
            env: dict[str, str] | None = None, stdout=None, persistent: bool = False, output_dirs: Iterable[str] = (),
            source_prefixes: Iterable[str] | None = None, log_path: Path | None = None) -> bool:
        """Reuse a verified result; only shared website stages persist by default."""
        started = time.perf_counter()
        if not self.path and not persistent:
            subprocess.run(command, cwd=cwd or self.root, env=env, stdout=stdout, check=True)
            return False
        source_prefixes = tuple(source_prefixes) if source_prefixes is not None else None
        digests = self._digests
        current_source = _source_digest(self.root, source_prefixes, digest_file=digests.digest)
        canonical = [os.fspath(item) for item in command]
        prefixes = tuple(output_prefixes)
        directories = tuple(output_dirs)
        environment_digest = _environment_digest(env)
        run_toolchain = _toolchain_digest(self.root, env, digest_file=digests.digest)
        cwd_identity = str((cwd or self.root).resolve())
        before_source = current_source

        def verify_inputs(*, fresh=False):
            def digest(path):
                return digests.digest(path, fresh=fresh)
            if (_source_digest(self.root, source_prefixes, digest_file=digest) != before_source
                    or _toolchain_digest(self.root, env, digest_file=digest) != run_toolchain):
                self.data = {}
                raise RuntimeError("coordinated command changed source or toolchain inputs: " + key)

        expected = self.data.get(key)
        current_outputs = _outputs(self.root, prefixes) if expected else None
        if (expected and expected.get("source") == before_source
                and expected.get("command") == canonical
                and expected.get("environment") == environment_digest
                and expected.get("cwd") == cwd_identity
                and expected.get("toolchain") == run_toolchain
                and expected.get("outputDirectories", []) == list(directories)
                and expected.get("outputs") == current_outputs):
            verify_inputs(fresh=True)
            self.data[key]["elapsedSeconds"] = time.perf_counter() - started
            self.data[key]["reused"] = True
            self._write()
            print("Reused website prerequisite:", key)
            return True

        def execute():
            if log_path is None:
                subprocess.run(command, cwd=cwd or self.root, env=env, stdout=stdout, check=True)
            else:
                log_path.parent.mkdir(parents=True, exist_ok=True)
                with log_path.open("wb") as stream:
                    try:
                        subprocess.run(command, cwd=cwd or self.root, env=env, stdout=stream,
                                       stderr=subprocess.STDOUT, check=True)
                    except subprocess.CalledProcessError:
                        print("Website prerequisite failed; log:", log_path, file=sys.stderr)
                        raise
            verify_inputs()
            if not _outputs(self.root, prefixes, required=True):
                raise RuntimeError("coordinated command produced no verified outputs: " + key)

        external = _external_inputs(self.root, key)
        reused = False
        if persistent and external is not None:
            # Use the project's existing cache implementation. Its input files
            # give detailed invalidation; the source digest also catches added
            # or removed authored files during the fixed input-list window.
            import fcntl
            cache = self.root / "build/cache/website-prerequisites"
            cache.mkdir(parents=True, exist_ok=True)
            with (cache / (key + ".lock")).open("a+") as lock:
                fcntl.flock(lock, fcntl.LOCK_EX)
                verify_inputs()
                inputs = [*_source_files(self.root, source_prefixes), *[p for p in _toolchain_paths(self.root, env) if p.exists()], *external]
                result = run_cached_stage(
                    key, inputs=inputs, outputs=[self.root / p for p in prefixes if p not in directories],
                    output_dirs=[self.root / p for p in directories],
                    context={"profile":"website-prerequisites-v1", "source":before_source,
                             "command":canonical, "cwd":cwd_identity,
                             "environment":environment_digest, "toolchain":run_toolchain,
                             "outputRoots":prefixes},
                    run=execute, root=self.root, cache_dir=cache, force=self.force,
                    input_digest=digests.digest)
                verify_inputs(fresh=True)
                reused = result.status == "reused"
                self.last_result = result.report()
                print(("Reused" if reused else "Built") + " persistent website prerequisite:", key, "("+result.reason+")")
        else:
            execute()
            verify_inputs(fresh=True)
        record = {"elapsedSeconds": time.perf_counter() - started, "reused": reused,
                  "source": before_source, "command": canonical, "environment": environment_digest,
                  "cwd": cwd_identity, "toolchain": run_toolchain,
                  "outputDirectories": list(directories), "outputs": _outputs(self.root, prefixes, required=True)}
        self.data[key] = record
        self._write()
        return reused

"""Bounded coordination for repeated website prerequisite commands.

A per-invocation registry avoids duplicate work; the existing stage cache carries
verified prerequisites across invocations. Both require source/tool identities,
exact commands and checked public/private output bytes.
"""
from __future__ import annotations

import hashlib
import json
import os
from pathlib import Path
import shutil
import subprocess
import sys
from typing import Iterable

sys.path.insert(0, str(Path(__file__).resolve().parents[2] / "scripts"))
from gandr_build_cache import run_cached_stage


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
)


def _digest_file(path: Path) -> str:
    h = hashlib.sha256()
    with path.open("rb") as stream:
        for block in iter(lambda: stream.read(1024 * 1024), b""):
            h.update(block)
    return h.hexdigest()


def _digest_path(path: Path) -> str:
    if not path.exists() or path.is_symlink():
        return "missing:" + str(path)
    if path.is_file():
        return "file:" + _digest_file(path)
    h = hashlib.sha256()
    for child in sorted(path.rglob("*")):
        if child.is_file() and not child.is_symlink():
            h.update(str(child.relative_to(path)).encode())
            h.update(_digest_file(child).encode())
    return "directory:" + h.hexdigest()


def _source_files(root: Path) -> list[Path]:
    result = []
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


def _source_digest(root: Path) -> str:
    h = hashlib.sha256()
    for path in _source_files(root):
        h.update(str(path.relative_to(root)).encode())
        h.update(_digest_file(path).encode())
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
            found[str(path.relative_to(root))] = _digest_file(path)
        elif path.is_dir():
            for child in sorted(path.rglob("*")):
                if child.is_file() and not child.is_symlink():
                    found[str(child.relative_to(root))] = _digest_file(child)
    return found


def _environment_digest(environment: dict[str, str] | None = None) -> str:
    """Fingerprint only non-secret toolchain controls, never the full environment."""
    values = os.environ if environment is None else environment
    payload = "\0".join(f"{key}={values.get(key, '')}" for key in ENVIRONMENT_KEYS)
    return hashlib.sha256(payload.encode()).hexdigest()


def _toolchain_paths(root: Path, environment: dict[str, str] | None = None) -> list[Path]:
    values = os.environ if environment is None else environment
    search_path = os.pathsep.join(os.get_exec_path(values))
    paths = [
        Path(__file__).resolve(), Path(run_cached_stage.__code__.co_filename).resolve(),
        Path(sys.executable), root / "scripts/gsxc", root / "scripts/goose", root / "build/gsxc",
        root / ".tools/goose-v2026.6-linux-x64/goose",
        root / ".tools/goose-v2026.6-linux-x64/stdlib",
        root / ".tools/goose-to-wasm-v2026.6-10-linux-x64/bin/goosew",
        root / ".tools/goose-to-wasm-v2026.6-10-linux-x64/stdlib-web",
        root / ".tools/goose-to-wasm-v2026.6-10-linux-x64/host/web",
    ]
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


def _toolchain_digest(root: Path, environment: dict[str, str] | None = None) -> str:
    h = hashlib.sha256()
    for path in _toolchain_paths(root, environment):
        h.update(str(path).encode())
        h.update(_digest_path(path).encode())
    return h.hexdigest()


def _external_inputs(root: Path, key: str) -> list[Path] | None:
    if key != "database-reads":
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
        raw = os.environ.get("GANDR_WEBSITE_BUILD_SESSION")
        self.path = Path(raw).resolve() if raw else None
        self.source = _source_digest(self.root) if self.path else None
        self.data: dict[str, dict] = {}
        if self.path and self.path.is_file():
            try:
                value = json.loads(self.path.read_text())
                if value.get("source") == self.source:
                    self.data = value.get("commands", {})
            except (OSError, ValueError, TypeError):
                self.data = {}

    def shared(self, key: str) -> bool:
        script, outputs = SHARED_STAGES[key]
        directories = [p for p in outputs if not p.startswith("build/public/")]
        return self.run(key, [sys.executable, str(self.root / script)], outputs,
                        cwd=self.root, persistent=True, output_dirs=directories)

    @property
    def enabled(self) -> bool:
        return self.path is not None

    def _write(self) -> None:
        if not self.path:
            return
        self.path.parent.mkdir(parents=True, exist_ok=True)
        temporary = self.path.with_name("." + self.path.name + ".tmp")
        temporary.write_text(json.dumps({"version": 1, "source": self.source,
                                         "commands": self.data}, sort_keys=True, indent=2) + "\n")
        os.replace(temporary, self.path)

    def _refresh_source(self) -> None:
        """Invalidate this session if authored inputs changed mid-build."""
        if not self.path:
            return
        current = _source_digest(self.root)
        if current != self.source:
            self.source = current
            self.data = {}

    def run(self, key: str, command: list[str], output_prefixes: Iterable[str], *, cwd: Path | None = None,
            env: dict[str, str] | None = None, stdout=None, persistent: bool = False, output_dirs: Iterable[str] = ()) -> bool:
        """Reuse a verified result; only shared website stages persist by default."""
        if not self.path and not persistent:
            subprocess.run(command, cwd=cwd or self.root, env=env, stdout=stdout, check=True)
            return False
        current_source = _source_digest(self.root)
        if current_source != self.source:
            self.source = current_source
            self.data = {}
        canonical = [os.fspath(item) for item in command]
        prefixes = tuple(output_prefixes)
        directories = tuple(output_dirs)
        environment_digest = _environment_digest(env)
        run_toolchain = _toolchain_digest(self.root, env)
        cwd_identity = str((cwd or self.root).resolve())
        before_source = self.source

        def verify_inputs():
            if (_source_digest(self.root) != before_source
                    or _toolchain_digest(self.root, env) != run_toolchain):
                self.data = {}
                raise RuntimeError("coordinated command changed source or toolchain inputs: " + key)

        expected = self.data.get(key)
        current_outputs = _outputs(self.root, prefixes)
        if (expected and expected.get("command") == canonical
                and expected.get("environment") == environment_digest
                and expected.get("cwd") == cwd_identity
                and expected.get("toolchain") == run_toolchain
                and expected.get("outputDirectories", []) == list(directories)
                and expected.get("outputs") == current_outputs):
            verify_inputs()
            print("Reused website prerequisite:", key)
            return True

        def execute():
            subprocess.run(command, cwd=cwd or self.root, env=env, stdout=stdout, check=True)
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
                inputs = [*_source_files(self.root), *[p for p in _toolchain_paths(self.root, env) if p.exists()], *external]
                result = run_cached_stage(
                    key, inputs=inputs, outputs=[self.root / p for p in prefixes if p not in directories],
                    output_dirs=[self.root / p for p in directories],
                    context={"profile":"website-prerequisites-v1", "source":before_source,
                             "command":canonical, "cwd":cwd_identity,
                             "environment":environment_digest, "toolchain":run_toolchain,
                             "outputRoots":prefixes},
                    run=execute, root=self.root, cache_dir=cache, force=self.force)
                verify_inputs()
                reused = result.status == "reused"
                self.last_result = result.report()
                print(("Reused" if reused else "Built") + " persistent website prerequisite:", key, "("+result.reason+")")
        else:
            execute()
        record = {"command": canonical, "environment": environment_digest,
                  "cwd": cwd_identity, "toolchain": run_toolchain,
                  "outputDirectories": list(directories), "outputs": _outputs(self.root, prefixes, required=True)}
        self.data[key] = record
        self._write()
        return reused

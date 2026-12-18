#!/usr/bin/env python3
"""Focused B162 proof: Goose generation, SQLite execution, and type failures."""
from pathlib import Path
import glob, os, shutil, subprocess, tempfile

ROOT = Path(__file__).resolve().parents[2]
PACKAGE = ROOT / "extensions/db"
TOOL = ROOT / ".tools/goose-v2026.5-linux-x64/goose"

def sqlite_prefix():
    candidates = []
    for variable in ("SQLITE_PREFIX", "CONDA_PREFIX"):
        if os.environ.get(variable): candidates.append(Path(os.environ[variable]))
    candidates += [Path(p).parents[1] for p in glob.glob(str(ROOT / "build/pixi-cache/pkgs/libsqlite-*/include/sqlite3.h"))]
    candidates.append(Path("/usr"))
    for prefix in candidates:
        if (prefix / "include/sqlite3.h").is_file() and any((prefix / "lib" / name).exists() for name in ("libsqlite3.so", "libsqlite3.so.0")):
            return prefix
    raise SystemExit("B162 requires SQLite development headers/library; set SQLITE_PREFIX")

def goose(command, cwd, env):
    return subprocess.run([str(TOOL), *command], cwd=cwd, env=env, text=True, capture_output=True)

with tempfile.TemporaryDirectory(prefix="gandr-db-") as directory:
    directory = Path(directory); home = directory / "goose-home"; generated = directory / "package"
    generated.mkdir(); prefix = sqlite_prefix()
    env = os.environ.copy(); env.update({"GOOSE_HOME": str(home), "CPATH": str(prefix / "include"), "LIBRARY_PATH": str(prefix / "lib"), "LD_LIBRARY_PATH": str(prefix / "lib")})
    compiler = goose(["build", "--debug", "--standalone", "-o", str(directory / "generate"), str(PACKAGE / "generate.goose")], ROOT, env)
    if compiler.returncode != 0: raise SystemExit(compiler.stdout + compiler.stderr)
    generated_api = subprocess.run([str(directory / "generate"), str(PACKAGE / "schema.db"), str(generated / "db.goose"), str(generated / "schema.sql")], cwd=ROOT, env=env, text=True, capture_output=True)
    if generated_api.returncode != 0: raise SystemExit(generated_api.stdout + generated_api.stderr)
    for name in ("smoke.goose", "smoke.build", "sqlite_adapter.c", "invalid-column.goose", "invalid-value.goose", "invalid-projection.goose"):
        shutil.copy2(PACKAGE / name, generated / name)
    built = goose(["build", "--debug", "--standalone", "-o", str(directory / "smoke"), str(generated / "smoke.goose")], ROOT, env)
    if built.returncode != 0: raise SystemExit(built.stdout + built.stderr)
    executed = subprocess.run([str(directory / "smoke")], env=env, text=True, capture_output=True, check=True)
    assert executed.stdout.strip() == "typed sqlite proof passed", executed.stdout
    for source, marker in (("invalid-column.goose", "cannot pass db::NameColumn"), ("invalid-value.goose", "cannot pass bool"), ("invalid-projection.goose", "has no field active")):
        rejected = goose(["check", str(generated / source)], ROOT, env)
        assert rejected.returncode != 0, source
        assert marker in rejected.stdout + rejected.stderr, (source, rejected.stdout, rejected.stderr)
    variation = directory / "variation"
    variation.mkdir()
    generated_variation = subprocess.run([str(directory / "generate"), str(PACKAGE / "schema-variation.db"), str(variation / "db.goose"), str(variation / "schema.sql")], cwd=ROOT, env=env, text=True, capture_output=True)
    if generated_variation.returncode != 0: raise SystemExit(generated_variation.stdout + generated_variation.stderr)
    for name in ("variation-smoke.goose", "smoke.build", "sqlite_adapter.c"):
        shutil.copy2(PACKAGE / name, variation / ("smoke.goose" if name == "variation-smoke.goose" else name))
    variation_build = goose(["build", "--debug", "--standalone", "-o", str(directory / "variation-smoke"), str(variation / "smoke.goose")], ROOT, env)
    if variation_build.returncode != 0: raise SystemExit(variation_build.stdout + variation_build.stderr)
    variation_run = subprocess.run([str(directory / "variation-smoke")], env=env, text=True, capture_output=True, check=True)
    assert variation_run.stdout.strip() == "renamed schema proof passed", variation_run.stdout
    assert "CREATE TABLE members (member_id INTEGER PRIMARY KEY" in (variation / "schema.sql").read_text()
    unsupported = subprocess.run([str(directory / "generate"), str(PACKAGE / "schema-invalid.db"), str(directory / "invalid.goose"), str(directory / "invalid.sql")], cwd=ROOT, env=env, text=True, capture_output=True)
    assert unsupported.returncode != 0 and "unsupported column type" in unsupported.stderr, unsupported.stderr

print("B162 database proof passed: generated API, SQLite execution, and three typed compile rejections")

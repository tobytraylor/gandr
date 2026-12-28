#!/usr/bin/env python3
"""Focused B304 proof for generated typed UPDATE/DELETE operations."""
from pathlib import Path
import glob, os, shutil, subprocess, tempfile

ROOT = Path(__file__).resolve().parents[2]
TOOL = ROOT / ".tools/goose-v2026.6-linux-x64/goose"
OUT = ROOT / "build/six-worker/db/generated"

def sqlite_prefix():
    candidates = [Path(os.environ[name]) for name in ("SQLITE_PREFIX", "CONDA_PREFIX") if os.environ.get(name)]
    candidates += [Path(p).parents[1] for p in glob.glob(str(ROOT / "build/pixi-cache/pkgs/libsqlite-*/include/sqlite3.h"))]
    candidates.append(Path("/usr"))
    for prefix in candidates:
        if (prefix / "include/sqlite3.h").is_file() and any((prefix / "lib" / name).exists() for name in ("libsqlite3.so", "libsqlite3.so.0")):
            return prefix
    raise SystemExit("B304 requires SQLite development headers/library")

prefix = sqlite_prefix()
env = os.environ.copy()
env.update({"CPATH": str(prefix / "include"), "LIBRARY_PATH": str(prefix / "lib"), "LD_LIBRARY_PATH": str(prefix / "lib"), "GOOSE_HOME": tempfile.mkdtemp(prefix="gandr-db-mutations-")})
subprocess.run(["python3", str(ROOT / "extensions/db/build.py"), "--out", str(OUT), "--generate-only"], cwd=ROOT, env=env, check=True)
run = OUT.parent / "mutation"
run.mkdir(parents=True, exist_ok=True)
shutil.copy2(OUT / "db.goose", run / "db.goose")
subprocess.run([str(TOOL), "build", "--debug", "--standalone", "-o", str(run / "app"), str(ROOT / "tests/fixtures/database-mutations/Mutations.goose")], cwd=ROOT, env=env, check=True)
executed = subprocess.run([str(run / "app")], cwd=ROOT, env=env, text=True, capture_output=True, check=True)
assert executed.stdout.strip() == "typed sqlite mutation proof passed", executed.stdout
invalid = subprocess.run([str(TOOL), "check", str(ROOT / "tests/fixtures/database-mutations/InvalidMutation.goose")], cwd=ROOT, env=env, text=True, capture_output=True)
assert invalid.returncode != 0 and "cannot pass db::UsersRow as db::UsersUpdate" in invalid.stdout + invalid.stderr
print("B304 generated mutation proof passed: update/delete outcomes and typed rejection")

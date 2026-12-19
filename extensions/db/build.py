#!/usr/bin/env python3
"""Generate the B162 database package and build its focused proof."""
from pathlib import Path
import argparse, glob, hashlib, json, os, shutil, subprocess, tempfile

ROOT = Path(__file__).resolve().parents[2]
PACKAGE = ROOT / "extensions/db"
TOOL = ROOT / ".tools/goose-v2026.6-linux-x64/goose"

def sqlite_paths():
    values = [os.environ[name] for name in ("SQLITE_PREFIX", "CONDA_PREFIX") if os.environ.get(name)]
    values += [str(Path(p).parents[1]) for p in glob.glob(str(ROOT / "build/pixi-cache/pkgs/libsqlite-*/include/sqlite3.h"))]
    values.append("/usr")
    for value in values:
        prefix = Path(value)
        include = prefix / "include"
        if not (include / "sqlite3.h").is_file():
            continue
        # Distribution packages may use lib64 or the GNU multiarch directory.
        libraries = [prefix / "lib", prefix / "lib64", *sorted((prefix / "lib").glob("*-linux-gnu"))]
        for libdir in libraries:
            for name in ("libsqlite3.so", "libsqlite3.so.0"):
                if (libdir / name).is_file():
                    return include, libdir, libdir / name
    raise SystemExit("B162 requires SQLite development headers/library; set SQLITE_PREFIX")

parser = argparse.ArgumentParser()
parser.add_argument("--out", type=Path, default=ROOT / "build/packages/db")
parser.add_argument("--no-run", action="store_true")
parser.add_argument("--generate-only", action="store_true")
args = parser.parse_args()
args.out = args.out.resolve()
args.out.mkdir(parents=True, exist_ok=True)
include, libdir, library = sqlite_paths()
env = os.environ.copy(); env.update({"CPATH": str(include), "LIBRARY_PATH": str(libdir), "LD_LIBRARY_PATH": str(libdir)})

with tempfile.TemporaryDirectory(prefix="gandr-db-generator-") as tmp:
    tmp = Path(tmp); env["GOOSE_HOME"] = str(tmp / "goose-home")
    subprocess.run([str(TOOL), "build", "--debug", "--standalone", "-o", str(tmp / "generate"), str(PACKAGE / "generate.goose")], cwd=ROOT, env=env, check=True)
    subprocess.run([str(tmp / "generate"), str(PACKAGE / "schema.db"), str(args.out / "db.goose"), str(args.out / "schema.sql")], cwd=ROOT, env=env, check=True)
    for name in ("smoke.goose", "smoke.build", "sqlite_adapter.c"):
        shutil.copy2(PACKAGE / name, args.out / name)
    if not args.no_run and not args.generate_only:
        subprocess.run([str(TOOL), "build", "--debug", "--standalone", "-o", str(args.out / "smoke"), str(args.out / "smoke.goose")], cwd=ROOT, env=env, check=True)
        subprocess.run([str(args.out / "smoke")], cwd=ROOT, env=env, check=True)
paths=[p for p in PACKAGE.rglob('*') if p.is_file() and '__pycache__' not in p.parts]
digest=lambda path:hashlib.sha256(path.read_bytes()).hexdigest()
(args.out/'dependencies.json').write_text(json.dumps({
    'profile':'native-sqlite-development-v1',
    'environment':{key:env[key] for key in ['CPATH','LIBRARY_PATH','LD_LIBRARY_PATH']},
    'externalInputs':{str(p.resolve()):digest(p) for p in [include/'sqlite3.h',library]},
    'sourcesSha256':{str(p.relative_to(ROOT)):digest(p) for p in sorted(paths)},
    'outputsSha256':{str(p.relative_to(ROOT) if p.is_relative_to(ROOT) else p):digest(p) for p in [args.out/'db.goose',args.out/'schema.sql']},
},indent=2)+'\n')
print("B162 generated package:", args.out)

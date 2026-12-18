#!/usr/bin/env python3
"""Focused B025 proof: authored Goose async SQLite source and native worker delivery."""
from pathlib import Path
import glob, hashlib, json, os, subprocess
ROOT = Path(__file__).resolve().parents[2]
TOOL = ROOT / ".tools/goose-v2026.5-linux-x64/goose"
def prefix():
    candidates = [Path(os.environ[x]) for x in ("SQLITE_PREFIX", "CONDA_PREFIX") if os.environ.get(x)]
    candidates += [Path(p).parents[1] for p in glob.glob(str(ROOT / "build/pixi-cache/pkgs/libsqlite-*/include/sqlite3.h"))]
    candidates += [ROOT / "build/pixi-probe/.pixi/envs/default", Path("/usr")]
    for p in candidates:
        if (p / "include/sqlite3.h").is_file() and (p / "lib" / "libsqlite3.so").exists(): return p
    raise SystemExit("B025 needs SQLite development headers/library; set SQLITE_PREFIX")
p = prefix(); env = os.environ.copy(); env.update(CPATH=str(p / "include"), LIBRARY_PATH=str(p / "lib"), LD_LIBRARY_PATH=str(p / "lib"))
subprocess.run(["python3", str(ROOT / "extensions/db/build.py"), "--generate-only", "--out", str(ROOT / "build/packages/db")], cwd=ROOT, env=env, check=True)
out = ROOT / "build/packages/db/async-sqlite-proof"
subprocess.run([str(TOOL), "build", "--debug", "--standalone", "-o", str(out), str(ROOT / "extensions/db/async/AsyncSQLite.goose")], cwd=ROOT, env=env, check=True)
run = subprocess.run([str(out)], cwd=ROOT, env=env, text=True, capture_output=True, check=True)
assert run.stdout == (ROOT / "extensions/db/async/expected.txt").read_text(), run.stdout + run.stderr
conformance = ROOT / "build/packages/db/async-sqlite-conformance"
subprocess.run([str(TOOL), "build", "--debug", "--standalone", "-o", str(conformance), str(ROOT / "extensions/db/async/Conformance.goose")], cwd=ROOT, env=env, check=True)
checked = subprocess.run([str(conformance)], cwd=ROOT, env=env, text=True, capture_output=True, check=True)
assert checked.stdout.strip() == "bounded async sqlite proof passed", checked.stdout + checked.stderr
(ROOT / "build/packages/db/async-sqlite-proof.stdout").write_text(run.stdout)
(ROOT / "build/packages/db/async-sqlite-conformance.stdout").write_text(checked.stdout)
report = {
    "id": "B025",
    "status": "passed",
    "stdout": run.stdout.strip(),
    "checks": ["pending", "bounded_admission", "cancel_delivery", "off_owner_completion", "task_reuse", "close_reopen", "single_owner"],
    "native": True,
    "wasm": False,
    "dependency_prefix": str(p),
    "sourceSha256": hashlib.sha256((ROOT/"extensions/db/async/AsyncSQLite.goose").read_bytes()).hexdigest(),
    "conformanceSha256": hashlib.sha256((ROOT/"extensions/db/async/Conformance.goose").read_bytes()).hexdigest(),
}
(ROOT / "build/packages/db/async-sqlite-proof.json").write_text(json.dumps(report, indent=2) + "\n")
print("B025 async SQLite proof passed: authored source, bounded admission, cancellation, serialized worker, copied results")

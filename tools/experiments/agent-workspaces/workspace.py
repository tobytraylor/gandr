#!/usr/bin/env python3
"""Small, cooperative OverlayFS workspace coordinator.

This is deliberately a contributor tool, not a sandbox.  Every command gets a
short-lived user/mount namespace; the worker's upper directory is persistent,
while compiler output and caches are private and excluded from proposals.
"""
from __future__ import annotations

import argparse, contextlib, errno, fcntl, hashlib, json, os, shutil, subprocess, sys, tempfile, time
from pathlib import Path

EXCLUDED = {".git", ".goose-home", ".gandr-home", "build", "results", "__pycache__"}
SCRIPT = Path(__file__).resolve()

def die(message, code=2):
    raise SystemExit(f"workspace: {message}")

def root(p): return Path(p).expanduser().resolve()
def safe_rel(p):
    q = Path(p)
    if q.is_absolute() or ".." in q.parts or str(q) in ("", "."): die(f"unsafe path: {p}")
    return q

def sha_bytes(data): return hashlib.sha256(data).hexdigest()
def state_dir(args): return root(args.state)
def read_json(p, default=None):
    try: return json.loads(Path(p).read_text())
    except FileNotFoundError:
        if default is not None: return default
        die(f"missing {p}")

def write_json(p, value):
    p = Path(p); p.parent.mkdir(parents=True, exist_ok=True)
    tmp = p.with_name(p.name + ".tmp")
    tmp.write_text(json.dumps(value, indent=2, sort_keys=True) + "\n")
    os.replace(tmp, p)

def descriptor(path, rel):
    st = path.lstat()
    if path.is_symlink() or not path.is_file(): die(f"unsupported source entry: {rel}")
    data = path.read_bytes()
    return {"path": str(rel), "kind": "file", "sha256": sha_bytes(data), "mode": st.st_mode & 0o7777, "size": len(data)}

def snapshot(src):
    entries = {}
    src = root(src)
    for base, dirs, files in os.walk(src, followlinks=False):
        for name in dirs:
            if (Path(base) / name).is_symlink(): die(f"unsupported symlink directory: {Path(base) / name}")
        dirs[:] = [d for d in dirs if d not in EXCLUDED]
        relbase = Path(base).relative_to(src)
        for name in files:
            rel = relbase / name
            if any(part in EXCLUDED for part in rel.parts): continue
            entries[str(rel)] = descriptor(Path(base) / name, rel)
    return entries

def copy_tree(src, dst):
    dst.mkdir(parents=True, exist_ok=True)
    for base, dirs, files in os.walk(src, followlinks=False):
        for name in dirs:
            if (Path(base) / name).is_symlink(): die(f"unsupported symlink directory: {Path(base) / name}")
        dirs[:] = [d for d in dirs if d not in EXCLUDED]
        rel = Path(base).relative_to(src)
        out = dst / rel; out.mkdir(parents=True, exist_ok=True)
        for name in files:
            s = Path(base) / name
            if s.is_symlink() or not s.is_file(): die(f"unsupported source entry: {s}")
            d = out / name; shutil.copyfile(s, d); shutil.copystat(s, d, follow_symlinks=False)

def config(st): return read_json(st / "state.json")
def current_version(st): return config(st)["current"]
def version_dir(st, version): return st / "versions" / version
def version_snapshot(st, version): return read_json(st / "metadata" / (version + ".json"))["files"]

@contextlib.contextmanager
def worker_lock(w):
    lock = w / "locks" / "worker.lock"
    lock.parent.mkdir(parents=True, exist_ok=True)
    with lock.open("w") as f:
        fcntl.flock(f, fcntl.LOCK_EX)
        yield

def init(args):
    st = state_dir(args); src = root(args.source)
    if not src.is_dir(): die(f"source is not a directory: {src}")
    if st.exists() and any(st.iterdir()): die(f"state already exists: {st}")
    st.mkdir(parents=True, exist_ok=True); (st / "versions").mkdir(); (st / "metadata").mkdir(); (st / "workers").mkdir(); (st / "proposals").mkdir(); (st / "events").mkdir()
    files = snapshot(src); version = "v1-" + sha_bytes(json.dumps(files, sort_keys=True).encode())[:16]
    vd = version_dir(st, version); copy_tree(src, vd); write_json(st / "metadata" / (version + ".json"), {"version": version, "files": files})
    write_json(st / "state.json", {"format": 1, "source": str(src), "current": version, "versions": [version], "created": time.time()})
    event(st, "init", {"version": version, "files": len(files)})
    print(json.dumps({"state": str(st), "current": version, "files": len(files)}))

def event(st, kind, data):
    with (st / "events" / "events.jsonl").open("a") as f:
        f.write(json.dumps({"time": time.time(), "event": kind, **data}, sort_keys=True) + "\n")

def create(args):
    st = state_dir(args); cfg = config(st); wid = safe_rel(args.worker).as_posix()
    if "/" in wid: die("worker id cannot contain slash")
    base = args.base or cfg["current"]
    if base not in cfg["versions"]: die(f"unknown base version: {base}")
    w = st / "workers" / wid
    if w.exists(): die(f"worker exists: {wid}")
    for name in ("upper", "work", "view", "out", "cache", "tmp", "locks", "commands"):
        (w / name).mkdir(parents=True)
    write_json(w / "worker.json", {"worker": wid, "base": base, "created": time.time(), "status": "active"})
    event(st, "worker-create", {"worker": wid, "base": base})
    print(json.dumps({"worker": wid, "base": base, "path": str(w)}))

def mount(cmd, *args):
    r = subprocess.run([cmd, *map(str, args)], stdout=subprocess.PIPE, stderr=subprocess.PIPE)
    if r.returncode: die(f"{cmd} {' '.join(map(str,args))}: {r.stderr.decode(errors='replace').strip()}")

def run_isolated(st, w, command, readonly, export=None):
    payload = {"state": str(st), "worker": str(w), "command": command, "readonly": [str(x) for x in readonly]}
    if export: payload["export"] = str(export)
    env = os.environ.copy(); env["GANDR_WORKSPACE_INTERNAL"] = json.dumps(payload)
    return subprocess.run(["unshare", "--user", "--map-root-user", "--mount", "--fork", sys.executable, str(SCRIPT), "_run"], env=env).returncode

def internal_run():
    p = json.loads(os.environ["GANDR_WORKSPACE_INTERNAL"]); st = root(p["state"]); w = root(st / "workers" / p["worker"])
    meta = read_json(w / "worker.json"); lower = version_dir(st, meta["base"]); view, out = w / "view", w / "out"
    view.mkdir(exist_ok=True)
    mounted = []
    try:
        mount("mount", "--make-rprivate", "/")
        # Bind/remount lower read-only in this namespace, without changing its source mode bits.
        mount("mount", "--bind", lower, lower); mount("mount", "-o", "remount,bind,ro", lower); mounted.append(lower)
        opts = f"lowerdir={lower},upperdir={w/'upper'},workdir={w/'work'},userxattr"
        mount("mount", "-t", "overlay", "overlay", "-o", opts, view); mounted.append(view)
        (view / "build").mkdir(exist_ok=True)
        mount("mount", "--bind", out, view / "build"); mounted.append(view / "build")
        for i, sdk in enumerate(p["readonly"]):
            sdk = root(sdk)
            # Preserve the caller's absolute SDK path.  The bind/remount is
            # private to this namespace, so commands can use their normal
            # configured path while the worker cannot copy-up or modify it.
            mount("mount", "--bind", sdk, sdk); mount("mount", "-o", "remount,bind,ro", sdk); mounted.append(sdk)
        env = os.environ.copy(); private = w / "cache"; tmp = w / "tmp"
        env.update({"HOME": str(private), "GOOSE_HOME": str(private / "goose"), "XDG_CACHE_HOME": str(private / "xdg"), "TMPDIR": str(tmp)})
        for x in (Path(env["GOOSE_HOME"]), Path(env["XDG_CACHE_HOME"]), tmp): x.mkdir(parents=True, exist_ok=True)
        rc = subprocess.run(p["command"], cwd=view, env=env).returncode
        if p.get("export"):
            destination = root(p["export"])
            if destination.exists(): shutil.rmtree(destination)
            destination.mkdir(parents=True)
            for base, dirs, files in os.walk(view, followlinks=False):
                rel = Path(base).relative_to(view)
                dirs[:] = [d for d in dirs if d not in EXCLUDED]
                out = destination / rel; out.mkdir(parents=True, exist_ok=True)
                for name in files:
                    r = rel / name
                    if r.parts and r.parts[0] in EXCLUDED: continue
                    s = Path(base) / name
                    if s.is_symlink() or not s.is_file(): die(f"unsupported merged entry: {r}")
                    d = out / name; shutil.copyfile(s, d); shutil.copystat(s, d, follow_symlinks=False)
        return rc
    finally:
        for m in reversed(mounted):
            subprocess.run(["umount", "-l", str(m)], stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)

def worker(args):
    st = state_dir(args); w = st / "workers" / safe_rel(args.worker)
    meta = read_json(w / "worker.json"); cmd = list(args.command)
    if cmd and cmd[0] == "--": cmd = cmd[1:]
    if not cmd: die("exec needs a command after --")
    with worker_lock(w):
        rc = run_isolated(st, w, cmd, args.readonly)
        event(st, "exec", {"worker": meta["worker"], "returncode": rc, "command": cmd})
    raise SystemExit(rc)

def logical_tree(path):
    return snapshot(path)

def propose(args):
    st = state_dir(args); w = st / "workers" / safe_rel(args.worker); meta = read_json(w / "worker.json")
    with worker_lock(w):
        export = w / "commands" / ("proposal-tree-" + str(os.getpid()) + "-" + str(time.time_ns()))
        if run_isolated(st, w, ["true"], [], export): die("could not mount worker for proposal")
        base = version_snapshot(st, meta["base"]); current = logical_tree(export)
    # build is a bind-mounted output and is intentionally omitted from source deltas.
    current = {k:v for k,v in current.items() if not (k == "build" or k.startswith("build/"))}
    changes = []
    pd = st / "proposals"; pid = meta["worker"] + "-" + str(int(time.time() * 1000)); pdir = pd / pid; (pdir / "blobs").mkdir(parents=True)
    for name in sorted(set(base) | set(current)):
        before, after = base.get(name), current.get(name)
        if before == after: continue
        item = {"path": name, "before": before, "after": after}
        if after:
            src = export / name; data = src.read_bytes(); blob = sha_bytes(data); (pdir / "blobs" / blob).write_bytes(data)
            item["blob"] = blob
        changes.append(item)
    proposal = {"format": 1, "id": pid, "worker": meta["worker"], "base": meta["base"], "created": time.time(), "changes": changes}
    write_json(pdir / "proposal.json", proposal); event(st, "proposal", {"id": pid, "worker": meta["worker"], "changes": len(changes)})
    print(json.dumps(proposal, indent=2, sort_keys=True))

def integrate(args):
    st = state_dir(args); proposals = [read_json(st / "proposals" / safe_rel(x) / "proposal.json") for x in args.proposal]
    test_command = list(args.test_command)
    if test_command and test_command[0] == "--": test_command = test_command[1:]
    if not test_command: die("integrate needs a validation command after --")
    lock = st / "locks"; lock.mkdir(exist_ok=True)
    with (lock / "coordinator.lock").open("w") as lf:
        fcntl.flock(lf, fcntl.LOCK_EX)
        cfg = config(st)
        current = cfg["current"]; tree = version_dir(st, current); current_files = version_snapshot(st, current)
        merged = {k:dict(v) for k,v in current_files.items()}
        for p in proposals:
            for c in p["changes"]:
                if merged.get(c["path"]) != c["before"]: die(f"stale conflict at {c['path']}")
                if c["after"] is None: merged.pop(c["path"], None)
                else: merged[c["path"]] = c["after"]
        if merged == current_files:
            event(st, "integrate-noop", {"proposals": [p["id"] for p in proposals], "current": current})
            print(json.dumps({"integrated": [], "current": current, "noop": True}))
            return
        candidate = st / "versions" / ("candidate-" + sha_bytes(json.dumps(merged, sort_keys=True).encode())[:16]);
        if candidate == tree: die("candidate version aliases current version")
        if candidate.exists(): shutil.rmtree(candidate)
        copy_tree(tree, candidate)
        for p in proposals:
            for c in p["changes"]:
                dst = candidate / c["path"]
                if c["after"] is None:
                    if dst.exists(): dst.unlink()
                else:
                    dst.parent.mkdir(parents=True, exist_ok=True); blob = st / "proposals" / p["id"] / "blobs" / c["blob"]
                    if sha_bytes(blob.read_bytes()) != c["blob"]: die("proposal blob hash mismatch")
                    shutil.copyfile(blob, dst); os.chmod(dst, c["after"]["mode"])
        write_json(st / "metadata" / (candidate.name + ".json"), {"version": candidate.name, "files": merged})
        # Validate in a fresh worker pinned to candidate; it cannot mutate current.
        vid = "validation-" + str(os.getpid()); vw = st / "workers" / vid
        for n in ("upper","work","view","out","cache","tmp","locks","commands"): (vw/n).mkdir(parents=True, exist_ok=True)
        write_json(vw / "worker.json", {"worker": vid, "base": candidate.name, "status":"validation"})
        try:
            export = vw / "commands" / "validation-tree"
            rc = run_isolated(st, vw, test_command, args.readonly, export)
            after = logical_tree(export); after = {k:v for k,v in after.items() if not (k == "build" or k.startswith("build/"))}
            if rc or after != merged: die(f"validation failed (returncode={rc}, source_mutated={after != merged})")
            cfg["current"] = candidate.name; cfg["versions"].append(candidate.name); write_json(st / "state.json", cfg)
            event(st, "integrate", {"proposals": [p["id"] for p in proposals], "version": candidate.name})
            print(json.dumps({"integrated": [p["id"] for p in proposals], "current": candidate.name}))
        finally:
            shutil.rmtree(vw, ignore_errors=True)

def status(args):
    st = state_dir(args); cfg = config(st); workers=[]
    for p in sorted((st/"workers").glob("*/worker.json")):
        m=read_json(p); workers.append(m)
    print(json.dumps({"current":cfg["current"],"versions":cfg["versions"],"workers":workers},indent=2,sort_keys=True))

def main():
    if len(sys.argv)>1 and sys.argv[1] == "_run": raise SystemExit(internal_run())
    ap=argparse.ArgumentParser(); sp=ap.add_subparsers(dest="op",required=True)
    x=sp.add_parser("init"); x.add_argument("--source",required=True); x.add_argument("--state",required=True); x.set_defaults(fn=init)
    x=sp.add_parser("create"); x.add_argument("--state",required=True); x.add_argument("--worker",required=True); x.add_argument("--base"); x.set_defaults(fn=create)
    x=sp.add_parser("exec"); x.add_argument("--state",required=True); x.add_argument("--worker",required=True); x.add_argument("--readonly",action="append",default=[]); x.add_argument("command",nargs=argparse.REMAINDER); x.set_defaults(fn=worker)
    x=sp.add_parser("propose"); x.add_argument("--state",required=True); x.add_argument("--worker",required=True); x.set_defaults(fn=propose)
    x=sp.add_parser("integrate"); x.add_argument("--state",required=True); x.add_argument("--proposal",action="append",required=True); x.add_argument("--readonly",action="append",default=[]); x.add_argument("test_command",nargs=argparse.REMAINDER); x.set_defaults(fn=integrate)
    x=sp.add_parser("status"); x.add_argument("--state",required=True); x.set_defaults(fn=status)
    a=ap.parse_args(); a.fn(a)
if __name__ == "__main__": main()

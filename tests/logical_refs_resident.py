#!/usr/bin/env python3
"""Resident GSXC A/B/A proof for per-request logical-ref allocation."""
import hashlib, json, os, socket, struct, subprocess
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
OUT = ROOT / "build" / "logical-refs-resident"
OUT.mkdir(parents=True, exist_ok=True)
env = {**os.environ, "GANDR_PROJECT_ROOT": str(ROOT), "GANDR_REPO_ROOT": str(ROOT)}
subprocess.run([str(ROOT / "scripts" / "gsxc"), "--help"], cwd=ROOT, env=env, check=True, stdout=subprocess.DEVNULL)
bin_path = ROOT / "build" / "gsxc"

def write(name, text):
    path = OUT / name
    path.write_text(text)
    return path

def request(sock, source, output, namespace):
    args = [str(bin_path), str(source), "--root", "App", "--namespace", namespace, "--out", str(output)]
    raw = json.dumps(args).encode()
    sock.sendall(struct.pack("=I", len(raw)) + raw)
    size = struct.unpack("=I", sock.recv(4))[0]
    data = bytearray()
    while len(data) < size:
        data.extend(sock.recv(size - len(data)))
    result = json.loads(data)
    assert result.get("status") == 0, result
    return {p.name: hashlib.sha256(p.read_bytes()).hexdigest() for p in output.iterdir() if p.is_file()}

ref_source = write("refs.gsx", "fn App() { ref button: HTMLElement; return <button onClick={() => button.focus()} ref={button}>Focus</button>; }\n")
plain_source = write("plain.gsx", "fn App() { return <p>Plain</p>; }\n")
left, right = socket.socketpair()
process = subprocess.Popen([str(bin_path), "--serve-fd", str(right.fileno())], pass_fds=[right.fileno()], cwd=ROOT, env=env, stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
right.close()
try:
    first = request(left, ref_source, OUT / "first", "logical_ref_a")
    middle = request(left, plain_source, OUT / "middle", "logical_ref_b")
    last = request(left, ref_source, OUT / "last", "logical_ref_a")
finally:
    left.close()
    process.wait(timeout=5)
assert first == last, (first, last)
assert first != middle
assert '"browserRefs"' in (OUT / "first" / "manifest.json").read_text()
assert '"browserRefs"' not in (OUT / "middle" / "manifest.json").read_text()
print("resident logical-ref A/B/A allocation and output parity passed")

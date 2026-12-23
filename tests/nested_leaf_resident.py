#!/usr/bin/env python3
"""Real resident compiler A/B/A leaf-mask determinism and standalone parity."""
from pathlib import Path
import hashlib
import json
import os
import socket
import struct
import subprocess

ROOT = Path(__file__).resolve().parents[1]
OUT = ROOT / "build/nested-leaf-resident"
OUT.mkdir(parents=True, exist_ok=True)
ENV = os.environ | {"GANDR_PROJECT_ROOT": str(ROOT), "GANDR_REPO_ROOT": str(ROOT), "GANDR_TEST_RESULTS_DIR": "build"}
subprocess.run([str(ROOT / "scripts/gsxc"), "--help"], cwd=ROOT, env=ENV, check=True, stdout=subprocess.DEVNULL)
BIN = ROOT / "build/gsxc"
(OUT / "shared.gsx").write_text('fn Shared() { return <span>shared</span>; }\n')
(OUT / "a.gsx").write_bytes((ROOT / "examples/reactivity/NestedLeafTracking.gsx").read_bytes())
(OUT / "b.gsx").write_text('struct Other { count:i64 } fn App() { signal item=Other { count:1 }; return <button onClick={() => item=Other { count:2 }}>{item.count}</button>; }\n')

def hashes(directory):
    return {str(p.relative_to(directory)): hashlib.sha256(p.read_bytes()).hexdigest() for p in sorted(directory.rglob("*")) if p.is_file()}

def exact(channel, length):
    data = bytearray()
    while len(data) < length:
        chunk = channel.recv(length - len(data))
        assert chunk, "resident compiler closed its channel"
        data.extend(chunk)
    return data

client, child = socket.socketpair()
client.settimeout(30)
log = (OUT / "resident.log").open("wb")
process = subprocess.Popen([str(BIN), "--serve-fd", str(child.fileno())], pass_fds=[child.fileno()], cwd=ROOT, env=ENV, stdout=log, stderr=log)
child.close()
observations = []

def args(name):
    return [str(BIN), str(OUT / (name + ".gsx")), "--include", str(OUT / "shared.gsx"), "--root", "App", "--namespace", "leaf_resident", "--out", str(OUT / name)]

try:
    first = None
    for name, reused in [("a", False), ("b", True), ("a", True)]:
        raw = json.dumps(args(name)).encode()
        client.sendall(struct.pack("=I", len(raw)) + raw)
        reply = json.loads(exact(client, struct.unpack("=I", exact(client, 4))[0]))
        assert reply["status"] == 0 and reply["prefixReused"] is reused, reply
        observed = hashes(OUT / name)
        if name == "a":
            if first is None:
                first = observed
            else:
                assert observed == first, "A/B/A changed emitted leaf masks or artifacts"
        observations.append({"source": name, "prefixReused": reply["prefixReused"], "status": reply["status"]})
    subprocess.run(args("a"), cwd=ROOT, env=ENV, check=True, stdout=log, stderr=log)
    assert hashes(OUT / "a") == first, "resident and standalone leaf output differ"
finally:
    client.close()
    try:
        process.wait(timeout=5)
    except subprocess.TimeoutExpired:
        process.kill()
        process.wait()
        raise
    log.close()
assert process.returncode == 0
(OUT / "report.json").write_text(json.dumps({"passed": True, "requests": observations, "standaloneParity": True, "compilerSha256": hashlib.sha256(BIN.read_bytes()).hexdigest(), "listenersStarted": False}, indent=2) + "\n")
print("PASS resident A/B/A nested leaf masks and standalone artifact parity")

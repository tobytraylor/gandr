#!/usr/bin/env python3
"""B016 guard: enum-bearing public record signatures stay outside the RPC slice."""
from pathlib import Path
import json
import subprocess
import tempfile

ROOT = Path(__file__).resolve().parents[1]
SUPPORT = ROOT / "examples/server_functions/capabilities.goose"

def run_case(view, shared, server, out):
    return subprocess.run([
        str(ROOT / "scripts/gsxc"), str(view), "--async-view",
        "--functions", str(shared), "--server-functions", str(server),
        "--support", str(SUPPORT), "--diagnostics", "json",
        "--namespace", "server_enum_record_signature", "--out", str(out),
    ], cwd=ROOT, capture_output=True, text=True)

def files(out):
    return {p.name: p.read_bytes() for p in out.iterdir() if p.is_file()}

with tempfile.TemporaryDirectory(prefix="gandr-server-enum-record-signature-", dir=ROOT / "build") as raw:
    root = Path(raw); (root / "enum_modes").mkdir()
    (root / "enum_modes" / "enum_modes.goose").write_text(
        "namespace enum_modes;\nenum Mode { cold, warm }\n"
    )
    shared = root / "Functions.gsx"
    shared.write_text('''import enum_modes from "./enum_modes";
struct Profile { mode: enum_modes::Mode, label: string, count: i64 }
async fn load(mode: enum_modes::Mode) -> enum_modes::Mode { return mode; }
async fn loadCount(value:i64) -> i64 { return getCount(value); }
''')
    view = root / "Component.gsx"
    view.write_text('''fn App(){ signal value=loadCount(1); return <p>{value}</p>; }
''')
    server = root / "Server.gsx"
    server_prefix = '''import enum_modes from "./enum_modes";
server async fn getCount(value:i64) -> i64 { return value + 1; }
'''
    server.write_text(server_prefix + '''
server async fn getLocale(mode: enum_modes::Mode) -> enum_modes::Mode { return mode; }
''')
    out = root / "out"
    accepted = run_case(view, shared, server, out)
    assert accepted.returncode == 0, accepted.stdout + accepted.stderr
    manifest = json.loads((out / "server-functions.json").read_text())
    endpoint = next(item for item in manifest["functions"] if item["name"] == "getLocale")
    assert endpoint["arguments"] == ["enum_modes::Mode"]
    assert endpoint["result"] == "enum_modes::Mode"
    before = files(out)
    assert before, "valid enum scalar baseline produced no generated files"

    for name, signature, tail in (
        ("bad-argument", "server async fn bad(profile:Profile)->i64 { return profile.count; }", "flatten the enum field"),
        ("bad-result", "server async fn bad(value:i64)->Profile { return Profile{mode:enum_modes::Mode.cold,label:\"x\",count:value}; }", "flatten the enum field"),
    ):
        server.write_text(server_prefix + signature + "\n")
        rejected = run_case(view, shared, server, out)
        assert rejected.returncode != 0, (name, rejected.stdout, rejected.stderr)
        diagnostic = json.loads(rejected.stdout)
        assert diagnostic["code"] == "GANDR-M026", diagnostic
        assert "enum-bearing records" in diagnostic["message"], diagnostic
        assert tail in diagnostic.get("hint", "") or tail in diagnostic["message"], diagnostic
        assert diagnostic["location"]["file"] == str(server), diagnostic
        assert files(out) == before, name

    # A record containing an enum remains usable in server-private helper code
    # when the public endpoint itself keeps the admitted scalar enum boundary.
    server.write_text(server_prefix + '''
async fn privateRoundTrip(value:Profile)->Profile { return value; }
server async fn getLocale(mode: enum_modes::Mode) -> enum_modes::Mode { return mode; }
''')
    private = run_case(view, shared, server, out)
    assert private.returncode == 0, private.stdout + private.stderr
    assert files(out), "private helper acceptance emitted no output"

print("PASS public enum scalar and enum-record server signature guard")

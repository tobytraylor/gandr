#!/usr/bin/env python3
"""Located sync-helper rejection, repair, and unchanged last-valid output."""
from pathlib import Path
import json
import os
import subprocess

ROOT = Path(__file__).resolve().parents[1]
OUT = ROOT / "build/sync-record-helper-rejection"
OUT.mkdir(parents=True, exist_ok=True)
SUPPORT = ROOT / "examples/async_constants/capabilities.goose"
EXAMPLES = ROOT / "examples/tooling/sync-helper-diagnostics"
MESSAGE = "synchronous helpers do not support record literals"


def compile_source(entry, target, *flags):
    return subprocess.run(
        [str(ROOT / "scripts/gsxc"), str(entry), *flags,
         "--support", str(SUPPORT), "--support-namespace", "constant_model_support",
         "--namespace", "sync_helper_guard", "--out", str(target),
         "--diagnostics", "json"],
        cwd=ROOT, capture_output=True, text=True,
        env=os.environ | {"GANDR_TEST_RESULTS_DIR": "build"},
    )


def snapshot(target):
    return {p.name: p.read_bytes() for p in target.iterdir() if p.is_file()}


def reject(entry, target, needle, *flags):
    result = compile_source(entry, target, *flags)
    assert result.returncode == 1, (result.stdout, result.stderr)
    error = json.loads(result.stdout)
    assert MESSAGE in error["message"], error
    source = entry.read_text()
    prefix = source[:source.index(needle)]
    line = prefix.count("\n") + 1
    column = len(prefix.rsplit("\n", 1)[-1]) + 1
    assert error["location"] == {
        "file": str(entry), "line": line, "column": column,
        "columnUnit": "unicode-codepoint",
    }, error
    assert "use an async helper or read scalar inputs" in error["message"], error
    assert "runtime error" not in result.stderr, result.stderr
    return error


target = OUT / "standalone"
good = compile_source(EXAMPLES / "Correct.gsx", target, "--async")
assert good.returncode == 0, good.stdout + good.stderr
before = snapshot(target)
error = reject(EXAMPLES / "Invalid.gsx", target, "let profile", "--async")
assert snapshot(target) == before
(OUT / "example-diagnostic.json").write_text(json.dumps(error, indent=2) + "\n")

unicode_source = OUT / "unicode.gsx"
unicode_source.write_text((EXAMPLES / "Invalid.gsx").read_text().replace(
    "    let profile", '    let banner = "π 🪿"; let profile'))
reject(unicode_source, target, "let profile", "--async")
assert snapshot(target) == before

scalar = OUT / "scalar.gsx"
scalar.write_text('fn next(id:i64)->i64 { let value=id+1; return value*2; }\n'
                  'fn text(id:i64)->string { let value="Ada"; return value; }\n'
                  'async fn App(id:i64)->i64 { return next(id); }\n')
accepted = compile_source(scalar, OUT / "scalar", "--async")
assert accepted.returncode == 0, accepted.stdout + accepted.stderr

shared = OUT / "Shared.gsx"
server = OUT / "Server.gsx"
view = OUT / "View.gsx"
shared.write_text('struct Address { count:i64 }\nstruct Profile { address:Address }\n'
                  'async fn load(id:i64)->i64 { return getScore(id); }\n')
view.write_text('fn App(){ signal id=1; signal value=load(id); return <p>{value}</p>; }\n')
server.write_text('server async fn getScore(id:i64)->i64 { return id; }\n')
server_target = OUT / "server"
flags = ("--async-view", "--functions", str(shared), "--server-functions", str(server))
valid = compile_source(view, server_target, *flags)
assert valid.returncode == 0, valid.stdout + valid.stderr
server_before = snapshot(server_target)
server.write_text('fn privateValue(id:i64)->i64 {\n'
                  '    let profile=Profile{address:Address{count:id}};\n'
                  '    return profile.address.count;\n}\n'
                  'server async fn getScore(id:i64)->i64 { return privateValue(id); }\n')
result = compile_source(view, server_target, *flags)
assert result.returncode == 1, (result.stdout, result.stderr)
private_error = json.loads(result.stdout)
assert MESSAGE in private_error["message"], private_error
assert private_error["location"] == {
    "file": str(server), "line": 2, "column": 5,
    "columnUnit": "unicode-codepoint",
}, private_error
assert snapshot(server_target) == server_before

probe = target / "probe.goose"
probe.write_text('import std; import sync_helper_guard;\n'
                 f'import async_tasks from "{ROOT / "packages/runtime/tasks"}";\n'
                 'fn main(){ let program=sync_helper_guard::begin(7); '
                 'assert(program.outcome.status==async_tasks::SUCCEEDED '
                 '&& program.outcome.value==7); print("PASS async record helper repair"); }\n')
native = target / "probe"
subprocess.run([str(ROOT / "scripts/goose"), "build", "--debug", "-o", str(native), str(probe)],
               cwd=ROOT, check=True)
subprocess.run([str(native)], cwd=ROOT, check=True)
(OUT / "report.json").write_text(json.dumps({
    "passed": True, "standaloneLocatedRejection": True,
    "unicodeCodepointColumn": True, "privateServerLocatedRejection": True,
    "lastValidOutputsPreserved": True, "scalarAndTextHelpersAccepted": True,
    "authoredAsyncRepairNativeExecution": True, "fullSuiteRun": False,
}, indent=2) + "\n")
print("PASS sync record helper diagnostics, original private-server repro, and authored repair")

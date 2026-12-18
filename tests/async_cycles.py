"""Focused B051 checks for deterministic async call-cycle diagnostics."""
from pathlib import Path
import subprocess
import tempfile

ROOT = Path(__file__).resolve().parents[1]
SUPPORT = ROOT / "examples/async/capabilities.goose"
COMPONENT = """fn App() {
    signal input = 1;
    signal value = entry(input);
    return (<p>{value}</p>);
}
"""


def run(source, *extra):
    with tempfile.TemporaryDirectory(prefix="goose-async-cycle-") as directory:
        directory = Path(directory)
        source_path = directory / "functions.gsx"
        source_path.write_text(source)
        result = subprocess.run(
            [str(ROOT / "scripts/gsxc"), str(source_path), "--async",
             "--support", str(SUPPORT), "--out", str(directory / "out"), *extra],
            cwd=ROOT, capture_output=True, text=True,
        )
        return result, source_path


def run_view(shared, server=None):
    with tempfile.TemporaryDirectory(prefix="goose-async-view-cycle-") as directory:
        directory = Path(directory)
        shared_path = directory / "shared.gsx"
        component_path = directory / "Component.gsx"
        shared_path.write_text(shared)
        component_path.write_text(COMPONENT)
        args = [str(ROOT / "scripts/gsxc"), str(component_path), "--async-view",
                "--functions", str(shared_path), "--support", str(SUPPORT),
                "--out", str(directory / "out")]
        if server is not None:
            server_path = directory / "server.gsx"
            server_path.write_text(server)
            args += ["--server-functions", str(server_path)]
        result = subprocess.run(args, cwd=ROOT, capture_output=True, text=True)
        return result, shared_path, (directory / "server.gsx" if server is not None else None)


def expect_cycle(label, source, path_names):
    result, source_path = run(source)
    assert result.returncode == 1, (label, result.stdout, result.stderr)
    assert "recursive/cyclic" in result.stderr
    assert "cycle: " + " -> ".join(path_names) in result.stderr, result.stderr
    assert str(source_path) in result.stderr, result.stderr
    print("PASS", label)


expect_cycle(
    "direct recursion names both endpoints",
    "async fn App(id:i64)->i64{return App(id);}",
    ["App", "App"],
)
expect_cycle(
    "mutual helper recursion reports deterministic path",
    "fn first(id:i64)->i64{return second(id);} fn second(id:i64)->i64{return first(id);} async fn App(id:i64)->i64{return first(id);}",
    ["first", "second", "first"],
)
expect_cycle(
    "long helper cycle reports the actual repeated segment",
    "fn first(id:i64)->i64{return second(id);} fn second(id:i64)->i64{return third(id);} fn third(id:i64)->i64{return second(id);} async fn App(id:i64)->i64{return first(id);}",
    ["second", "third", "second"],
)

diamond = (
    "fn leaf(id:i64)->i64{return id+1;} "
    "fn left(id:i64)->i64{return leaf(id);} "
    "fn right(id:i64)->i64{return leaf(id+2);} "
    "async fn App(id:i64)->i64{return left(id)+right(id);}"
)
result, _ = run(diamond)
assert result.returncode == 0, result.stderr
print("PASS reused-helper diamond remains accepted")

shared_cycle = "fn first(id:i64)->i64{return second(id);} fn second(id:i64)->i64{return first(id);} async fn entry(id:i64)->i64{return first(id);}"
result, shared_path, _ = run_view(shared_cycle)
assert result.returncode == 1 and "recursive/cyclic" in result.stderr
assert "cycle: first -> second -> first" in result.stderr
assert str(shared_path) in result.stderr, result.stderr
print("PASS shared async input cycle preserves source location")

server_cycle = "extern async fn lookupNumber(id:i64)->i64; fn first(id:i64)->i64{return second(id);} fn second(id:i64)->i64{return first(id);} server async fn serverEntry(id:i64)->i64{return first(id);}"
result, _, server_path = run_view(
    "async fn entry(id:i64)->i64{return id;}", server_cycle
)
assert result.returncode == 1 and "recursive/cyclic" in result.stderr
assert "cycle: first -> second -> first" in result.stderr
assert str(server_path) in result.stderr, result.stderr
print("PASS server async input cycle preserves source location")

print("6 async cycle diagnostics/DAG checks passed")

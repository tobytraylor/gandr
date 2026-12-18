#!/usr/bin/env python3
"""Focused compiler checks for record draft updates and nested paths."""
from pathlib import Path
import subprocess
import tempfile

ROOT = Path(__file__).resolve().parents[1]
COMPILER = ROOT / "scripts/gsxc"

def compile_source(source: str) -> subprocess.CompletedProcess[str]:
    with tempfile.TemporaryDirectory(prefix="gandr-store-update-") as directory:
        path = Path(directory) / "case.gsx"
        path.write_text(source)
        return subprocess.run([str(COMPILER), str(path), "--out", str(Path(directory) / "out")],
                              capture_output=True, text=True)

valid = """
struct User { age: i64, score: i64, active: bool }
fn App() {
    signal user: User = User { age: 20, score: 0, active: false };
    return (<section><p>{user.age} {user.score} {user.active}</p><button onClick={() => {
        update(user) { draft =>
            draft.age += 1;
        };
        update(user) { draft =>
            draft.score = draft.age;
            draft.active = user.age == 20;
        };
    }}>Update</button></section>);
}
"""
result = compile_source(valid)
assert result.returncode == 0, result.stderr
print("PASS flat record draft update compiles")

nested = (ROOT / "examples/records/NestedDraft.gsx").read_text()
nested_result = compile_source(nested)
assert nested_result.returncode == 0, nested_result.stderr
print("PASS nested record draft paths compile with scalar and owned-text leaves")

nested_sequential = nested.replace(
    "draft.address.visits = draft.address.visits + 1;",
    "draft.address.visits = 1;\n            draft.address.visits = draft.address.visits + 1;",
)
assert compile_source(nested_sequential).returncode == 0
print("PASS nested draft RHS reads the prior staged nested write")
shadowed = valid.replace("draft", "s")
result = compile_source(shadowed)
assert result.returncode == 0, result.stderr
print("PASS generated draft storage avoids source parameter name collisions")

with tempfile.TemporaryDirectory(prefix="gandr-store-update-native-") as directory:
    directory = Path(directory); source = directory / "source.gsx"; out = directory / "out"
    source.write_text(valid)
    subprocess.run([str(COMPILER), str(source), "--out", str(out)], check=True)
    (directory / "solid_model.goose").write_bytes((out / "solid_model.goose").read_bytes())
    fixture = directory / "fixture.goose"
    fixture.write_text("""import std;
import os;
import solid_model;
fn main() {
    let argv=args(); var state=solid_model::initial();
    var before:u8[>..]=[]; solid_model::html(before,state); assert(write_file(argv[1],before));
    var writes=solid_model::Writes{}; solid_model::stage(state,writes,0,solid_model::commit); solid_model::commit(state,writes);
    var after:u8[>..]=[]; solid_model::html(after,state); assert(write_file(argv[2],after));
}
""")
    binary = directory / "fixture"
    subprocess.run([str(ROOT / "scripts/goose"), "build", "--debug", "-o", str(binary), str(fixture)], cwd=directory, check=True)
    before, after = directory / "before.html", directory / "after.html"
    subprocess.run([str(binary), str(before), str(after)], check=True)
    assert ">20<" in before.read_text() and ">0<" in before.read_text()
    rendered = after.read_text(); assert ">21<" in rendered and ">true<" in rendered, rendered
    print("PASS native staged draft chaining and committed-vs-draft reads")

with tempfile.TemporaryDirectory(prefix="gandr-nested-draft-native-") as directory:
    directory = Path(directory); source = directory / "source.gsx"; out = directory / "out"
    source.write_text(nested)
    subprocess.run([str(COMPILER), str(source), "--out", str(out)], check=True)
    (directory / "solid_model.goose").write_bytes((out / "solid_model.goose").read_bytes())
    fixture = directory / "fixture.goose"
    fixture.write_text("""import std;
import os;
import solid_model;
fn main() {
    let argv=args(); var state=solid_model::initial();
    var before:u8[>..]=[]; solid_model::html(before,state); assert(write_file(argv[1],before));
    var writes=solid_model::Writes{}; solid_model::stage(state,writes,0,solid_model::commit); solid_model::commit(state,writes);
    var after:u8[>..]=[]; solid_model::html(after,state); assert(write_file(argv[2],after));
}
""")
    binary = directory / "fixture"
    subprocess.run([str(ROOT / "scripts/goose"), "build", "--debug", "-o", str(binary), str(fixture)], cwd=directory, check=True)
    before, after = directory / "before.html", directory / "after.html"
    subprocess.run([str(binary), str(before), str(after)], check=True)
    assert "Denver" in before.read_text() and "false" in before.read_text(), before.read_text()
    rendered = after.read_text()
    assert "Boulder" in rendered and "true" in rendered and ">1<" in rendered, rendered
    print("PASS native nested draft publication updates text, bool and integer leaves atomically")

with tempfile.TemporaryDirectory(prefix="gandr-nested-draft-sequential-") as directory:
    directory = Path(directory); source = directory / "source.gsx"; out = directory / "out"
    source.write_text(nested_sequential)
    subprocess.run([str(COMPILER), str(source), "--out", str(out)], check=True)
    (directory / "solid_model.goose").write_bytes((out / "solid_model.goose").read_bytes())
    fixture = directory / "fixture.goose"
    fixture.write_text("""import std;
import os;
import solid_model;
fn main() {
    let argv=args(); var state=solid_model::initial();
    var writes=solid_model::Writes{}; solid_model::stage(state,writes,0,solid_model::commit); solid_model::commit(state,writes);
    var after:u8[>..]=[]; solid_model::html(after,state); assert(write_file(argv[1],after));
}
""")
    binary = directory / "fixture"
    subprocess.run([str(ROOT / "scripts/goose"), "build", "--debug", "-o", str(binary), str(fixture)], cwd=directory, check=True)
    rendered = Path(directory / "after.html")
    subprocess.run([str(binary), str(rendered)], check=True)
    assert ">2<" in rendered.read_text(), rendered.read_text()
    print("PASS native sequential nested draft RHS sees the prior staged write")

for source, diagnostic in [
    (valid.replace("draft.age += 1;", "user.age += 1;"), "only assign fields of their draft parameter"),
    (valid.replace("draft.age += 1;", "missing.age = 1;"), "only assign fields of their draft parameter"),
    (valid.replace("draft.age += 1;", "draft.age = latest(draft.age);"), "latest(...) inside update is not supported"),
    (valid.replace("signal user: User = User { age: 20, score: 0, active: false };", "signal original: User = User { age: 20, score: 0, active: false }; signal user = original;"), "update currently requires a writable record"),
    (valid.replace("update(user)", "update(missing)"), "unknown update source"),
    (valid.replace("draft.active = user.age == 20;", "draft.active = 1;"), "update field active requires bool"),
    (valid.replace("draft.score = draft.age;", 'draft.score = "text";'), "update field score requires i64"),
    (nested.replace('draft.address.city = "Boulder";', 'draft.address.missing = "Boulder";'), "unknown record field"),
    (nested.replace('draft.address.city = "Boulder";', 'draft.address.visits.city = "Boulder";'), "field access requires a record"),
]:
    result = compile_source(source)
    assert result.returncode == 1 and diagnostic in result.stderr, (diagnostic, result.stderr)
    print(f"PASS {diagnostic}")

for label, edit in [
    ("nested update", "update(user) { inner => inner.age = 1; }"),
    ("flush", "flush();"),
    ("suspension", "await fetchUser();"),
    ("nonlocal return", "return;"),
    ("draft escape", "save(draft);"),
    ("empty block", ""),
]:
    source = valid.replace("draft.age += 1;", edit)
    if label == "empty block":
        source = source.replace("draft.score = draft.age;", "").replace("draft.active = user.age == 20;", "")
    result = compile_source(source)
    assert result.returncode == 1, (label, result.stdout, result.stderr)
    assert "case.gsx:" in result.stderr, (label, result.stderr)
    print(f"PASS rejects {label}")

#!/usr/bin/env python3
"""Build source-backed GSX-to-Goose teaching artifacts.

The generated directories are review artifacts, not authoring sources. Every
displayed source file comes from the canonical example or gsxc output with
portable runtime imports, and the manifest records both hashes and provenance.
"""
from __future__ import annotations

import argparse
import hashlib
import json
from os.path import relpath
import shutil
import subprocess
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
GOOSE_WASM = ROOT / ".tools/goose-to-wasm-v2026.6-10-linux-x64"
TASKS = ROOT / "packages/runtime/tasks"


def runtime_import(directory: Path) -> str:
    return f'import async_tasks from "{relpath(TASKS, directory)}";'


def digest(path: Path) -> str:
    return hashlib.sha256(path.read_bytes()).hexdigest()


def copy_source(source: Path, destination: Path) -> str:
    destination.parent.mkdir(parents=True, exist_ok=True)
    shutil.copyfile(source, destination)
    assert digest(source) == digest(destination)
    return digest(source)


def copy_projection(artifact_root: Path, artifact_relative: str, project_root: Path,
                    project_relative: str) -> dict[str, str]:
    source = artifact_root / artifact_relative
    destination = project_root / project_relative
    source_hash = copy_source(source, destination)
    return {str(destination.relative_to(artifact_root)): {
        "artifact": artifact_relative, "sha256": source_hash,
    }}


def run_sync(out: Path) -> dict[str, object]:
    source = ROOT / "examples/reactivity/Counter.gsx"
    generated = out / "generated"
    generated.mkdir(parents=True, exist_ok=True)
    subprocess.run([
        str(ROOT / "scripts/gsxc"), str(source), "--namespace", "counter_model",
        "--out", str(generated),
    ], cwd=ROOT, check=True)
    wasm = out / "counter.wasm"
    subprocess.run([
        str(GOOSE_WASM / "bin/goosew"), str(generated / "client.goose"),
        "--stdlib", str(GOOSE_WASM / "stdlib-web"), "-O2",
        "--wasm-max-pages", "256", "-o", str(wasm),
    ], cwd=ROOT, check=True)
    fixture = out / "counter_fixture.goose"
    fixture.write_text('''import std;
import os;
import counter_model from "./generated";

fn main() {
    var state = counter_model::initial();
    assert(counter_model::valid(state));
    counter_model::apply(state, 0);
    var html: u8[>..] = [];
    counter_model::html(html, state);
    assert(write_file("build/compilation/sync/execution.html", html));
    assert(find(html, "Count:") >= 0);
    assert(find(html, "3") >= 0);
    assert(find(html, "6") >= 0);
}
''')
    executable = out / "counter_fixture"
    subprocess.run([
        str(ROOT / "scripts/goose"), "build", "--debug", "--stdlib",
        str(ROOT / ".tools/goose-v2026.6-linux-x64/stdlib"), "-o", str(executable),
        str(fixture),
    ], cwd=ROOT, check=True)
    subprocess.run([str(executable)], cwd=ROOT, check=True)
    execution = ROOT / "build/compilation/sync/execution.html"
    html = execution.read_text()
    assert "<strong data-gs-node=\"6\"><span data-gs-text=\"1\">3</span></strong>" in html
    assert "<span data-gs-text=\"2\">6</span>" in html
    projection_root = out / "project"
    projection = projection_root / "src/App.gsx"
    source_hash = copy_source(source, projection)
    projection_files: dict[str, dict[str, str]] = {
        "project/src/App.gsx": {"artifact": "source:examples/reactivity/Counter.gsx", "sha256": source_hash}
    }
    for generated_name in ("counter_model.goose", "client.goose"):
        projection_files.update(copy_projection(out, "generated/" + generated_name,
                                                 projection_root, "generated/" + generated_name))
    projection_files["project/counter_fixture.goose"] = {"artifact": "counter_fixture.goose", "sha256": copy_source(out / "counter_fixture.goose", projection_root / "counter_fixture.goose")}
    projection_files["project/execution.html"] = {"artifact": "execution.html", "sha256": copy_source(ROOT / "build/compilation/sync/execution.html", projection_root / "execution.html")}
    (projection_root / "app.json").write_text(json.dumps({"exampleFiles": [
        "src/App.gsx", "generated/counter_model.goose", "generated/client.goose",
        "counter_fixture.goose", "execution.html",
    ]}, indent=2) + "\n")
    return {
        "title": "Counter: GSX to generated Goose",
        "artifactRoot": "sync",
        "rootSourcePath": "examples/reactivity/Counter.gsx",
        "sourceHash": source_hash,
        "namespace": "counter_model",
        "generated": [
            "generated/counter_model.goose", "generated/client.goose",
            "generated/manifest.json", "counter.wasm",
        ],
        "nativeExecution": {
            "fixture": "counter_fixture.goose",
            "assertion": "event 0 commits count 3 and derived doubled value 6",
            "output": "execution.html",
        },
        "projection": "project/src/App.gsx",
        "projectionFiles": projection_files,
    }


def run_async(out: Path) -> dict[str, object]:
    source = ROOT / "examples/compilation/AsyncParentChild.gsx"
    generated = out / "generated"
    generated.mkdir(parents=True, exist_ok=True)
    support = out / "async-parent-child-support.goose"
    support.write_text((ROOT / "examples/async/signal-capabilities.goose").read_text().replace(
        "namespace async_signal_model_support;", "namespace async_parent_child_model_support;", 1))
    subprocess.run([
        str(ROOT / "scripts/gsxc"), str(source), "--async-view",
        "--functions", str(ROOT / "examples/compilation/Requests.gsx"), "--support",
        str(support), "--support-namespace", "async_parent_child_model_support",
        "--namespace", "async_parent_child_model", "--out", str(generated),
    ], cwd=ROOT, check=True)
    # The compiler writes a checkout-specific path. Use relative imports in
    # the teaching artifacts so their checked Markdown survives a fresh build.
    absolute_import = f'import async_tasks from "{TASKS}";'
    generated_import = runtime_import(generated)
    for name in ("async_parent_child_model_owner.goose",
                 "async_parent_child_model_tasks.goose", "client.goose"):
        path = generated / name
        text = path.read_text()
        assert text.count(absolute_import) == 1, path
        path.write_text(text.replace(absolute_import, generated_import))
    wasm = out / "async-parent-child.wasm"
    subprocess.run([
        str(GOOSE_WASM / "bin/goosew"), str(generated / "client.goose"),
        "--stdlib", str(GOOSE_WASM / "stdlib-web"), "-O2",
        "--wasm-max-pages", "256", "-o", str(wasm),
    ], cwd=ROOT, check=True)
    # Goose packages require one source root per namespace. Keep the
    # compiler outputs in generated/ for the viewer, and make a private build
    # projection with only import paths adjusted for native fixture linking.
    compile_root = out / "compile"
    (compile_root / "model").mkdir(parents=True, exist_ok=True)
    (compile_root / "support").mkdir(parents=True, exist_ok=True)
    (compile_root / "tasks").mkdir(parents=True, exist_ok=True)
    (compile_root / "owner").mkdir(parents=True, exist_ok=True)
    shutil.copyfile(generated / "async_parent_child_model.goose", compile_root / "model/async_parent_child_model.goose")
    shutil.copyfile(generated / "async_parent_child_model_support.goose", compile_root / "support/async_parent_child_model_support.goose")
    tasks_text = (generated / "async_parent_child_model_tasks.goose").read_text().replace(
        "import async_parent_child_model_support;", "import async_parent_child_model_support from \"../support\";")
    tasks_text = tasks_text.replace(generated_import, runtime_import(compile_root / "tasks"))
    (compile_root / "tasks/async_parent_child_model_tasks.goose").write_text(tasks_text)
    owner_text = (generated / "async_parent_child_model_owner.goose").read_text()
    owner_text = owner_text.replace("import async_parent_child_model;", "import async_parent_child_model from \"../model\";")
    owner_text = owner_text.replace("import async_parent_child_model_tasks;", "import async_parent_child_model_tasks from \"../tasks\";")
    owner_text = owner_text.replace(generated_import, runtime_import(compile_root / "owner"))
    (compile_root / "owner/async_parent_child_model_owner.goose").write_text(owner_text)
    fixture = out / "async_trace_fixture.goose"
    fixture.write_text('''import std;
import os;
import async_parent_child_model from "./compile/model";
import async_parent_child_model_owner from "./compile/owner";
import async_parent_child_model_tasks from "./compile/tasks";
import async_parent_child_model_support from "./compile/support";
RUNTIME_IMPORT
namespace model = async_parent_child_model;
namespace view = async_parent_child_model_owner;
namespace q = async_tasks;
fn drain(state: view::Owner&, tokens: q::Token[16]&, count: i64&, trace: u8[>..]&) {
    loop { let work, ok = view::take_work(state); if !ok { break; }
        if work.kind == q::START { assert(count < 16); tokens[count] = work.ticket; count++; format(trace, "start owner=", work.ticket.owner, " slot=", work.ticket.slot, " store=", work.ticket.store, " gen=", work.ticket.generation, " key=", work.request.key, "\\n"); }
    }
}
fn complete_one(state: view::Owner&, token: q::Token, value: i64, trace: u8[>..]&, tokens: q::Token[16]&, count: i64&) {
    var body: u8[>..] = []; format(body, value);
    let accepted = view::complete(state, token, 200, body);
    assert(accepted);
    format(trace, "complete owner=", token.owner, " slot=", token.slot, " store=", token.store, " gen=", token.generation, " accepted=", accepted, "\\n"); assert(write_file("build/compilation/async-static/dispatch-trace.txt", trace)); drain(state, tokens, count, trace);
}
var state = view::empty();
fn main() {
    state = view::begin(0); var tokens: q::Token[16] = [q::Token{};16]; var count: i64 = 0; var trace: u8[>..] = [];
    drain(state, tokens, count, trace); assert(write_file("build/compilation/async-static/dispatch-initial.txt", trace)); assert(count == 8);
    complete_one(state, tokens[7], 34, trace, tokens, count); complete_one(state, tokens[1], 4, trace, tokens, count);
    complete_one(state, tokens[5], 24, trace, tokens, count); complete_one(state, tokens[0], 3, trace, tokens, count);
    complete_one(state, tokens[6], 33, trace, tokens, count); complete_one(state, tokens[3], 14, trace, tokens, count);
    complete_one(state, tokens[4], 23, trace, tokens, count); complete_one(state, tokens[2], 13, trace, tokens, count);
    assert(state.has_view && state.status == q::SUCCEEDED && model::valid(state.published));
    assert(state.published.v1 == 14 && state.published.v2 == 54 && state.published.v3 == 94 && state.published.v4 == 134);
    format(trace, "before-render status=", state.status, " has_view=", state.has_view, " valid=", model::valid(state.published), " values=", state.published.v1, ",", state.published.v2, ",", state.published.v3, ",", state.published.v4, "\\n");
    assert(write_file("build/compilation/async-static/dispatch-trace.txt", trace));
    var html: u8[>..] = []; model::html(html, state.published); trace.append("render model::html\\n");
    assert(write_file("build/compilation/async-static/dispatch-trace.txt", trace));
    assert(write_file("build/compilation/async-static/execution.html", html)); assert(write_file("build/compilation/async-static/dispatch-trace.txt", trace));
}
'''.replace("RUNTIME_IMPORT", runtime_import(out)))
    executable = out / "async_trace_fixture"
    subprocess.run([str(ROOT / "scripts/goose"), "build", "--debug", "--stdlib",
                    str(ROOT / ".tools/goose-v2026.6-linux-x64/stdlib"), "-o", str(executable), str(fixture)], cwd=ROOT, check=True)
    subprocess.run([str(executable)], cwd=ROOT, check=True)
    trace_path = ROOT / "build/compilation/async-static/dispatch-trace.txt"
    trace = trace_path.read_text(); assert trace.count("start owner=") == 8 and trace.count("complete owner=") == 8
    assert "Async parent and child" in (ROOT / "build/compilation/async-static/execution.html").read_text()
    projection_root = out / "project"
    source_hash = copy_source(source, projection_root / "src/App.gsx")
    projection_files: dict[str, dict[str, str]] = {
        "project/src/App.gsx": {"artifact": "source:examples/compilation/AsyncParentChild.gsx", "sha256": source_hash}
    }
    projection_files["project/src/Requests.gsx"] = {"artifact": "source:examples/compilation/Requests.gsx", "sha256": copy_source(ROOT / "examples/compilation/Requests.gsx", projection_root / "src/Requests.gsx")}
    for javascript in ("sequential.js", "parallel.js"):
        projection_files[f"project/src/{javascript}"] = {"artifact": f"source:examples/compilation/{javascript}", "sha256": copy_source(ROOT / "examples/compilation" / javascript, projection_root / "src" / javascript)}
    projection_files["project/src/signal-capabilities.goose"] = {"artifact": "source:examples/async/signal-capabilities.goose", "sha256": copy_source(ROOT / "examples/async/signal-capabilities.goose", projection_root / "src/signal-capabilities.goose")}
    projection_files["project/async_trace_fixture.goose"] = {"artifact": "async_trace_fixture.goose", "sha256": copy_source(out / "async_trace_fixture.goose", projection_root / "async_trace_fixture.goose")}
    projection_files["project/dispatch-trace.txt"] = {"artifact": "dispatch-trace.txt", "sha256": copy_source(ROOT / "build/compilation/async-static/dispatch-trace.txt", projection_root / "dispatch-trace.txt")}
    for generated_name in (
        "async_parent_child_model.goose", "async_parent_child_model_owner.goose",
        "async_parent_child_model_tasks.goose", "client.goose",
    ):
        projection_files.update(copy_projection(out, "generated/" + generated_name,
                                                 projection_root, "generated/" + generated_name))
    (projection_root / "app.json").write_text(json.dumps({"exampleFiles": [
        "src/App.gsx", "src/Requests.gsx", "src/sequential.js", "src/parallel.js", "src/signal-capabilities.goose",
        "generated/async_parent_child_model.goose", "generated/async_parent_child_model_owner.goose",
        "generated/async_parent_child_model_tasks.goose", "generated/client.goose",
        "async_trace_fixture.goose", "dispatch-trace.txt",
    ]}, indent=2) + "\n")
    task_file = generated / "async_parent_child_model_tasks.goose"
    lines = task_file.read_text().splitlines()
    selected = [(index + 1, line) for index, line in enumerate(lines)
                if "q::start" in line or "eval_" in line or "scope" in line]
    excerpt = {
        "sourcePath": "examples/compilation/AsyncParentChild.gsx",
        "generatedPath": "generated/async_parent_child_model_tasks.goose",
        "sourceHash": digest(source),
        "generatedHash": digest(task_file),
        "lines": selected[:24],
        "interpretation": [
            "The parent summary call becomes an owned task slot and starts when its input is ready.",
            "The two Metric instances and the different Profile component get generated owner/frame task slots.",
            "This is the current bounded static async slice, not arbitrary dynamic child ownership or streaming SSR.",
        ],
    }
    (out / "async-excerpts.json").write_text(json.dumps(excerpt, indent=2) + "\n")
    return {
        "title": "Async parent and nested child dispatch",
        "artifactRoot": "async-static",
        "rootSourcePath": "examples/compilation/AsyncParentChild.gsx",
        "sourceHash": source_hash,
        "namespace": "async_parent_child_model",
        "generated": [
            "generated/async_parent_child_model.goose",
            "generated/async_parent_child_model_owner.goose",
            "generated/async_parent_child_model_tasks.goose",
            "generated/client.goose", "async-parent-child.wasm",
        ],
        "excerpts": "async-excerpts.json",
        "trace": "dispatch-trace.txt",
        "nativeExecution": {
            "fixture": "async_trace_fixture.goose",
            "trace": "dispatch-trace.txt",
            "assertion": "eight starts before any completion or rendering; eight accepted out-of-order completions; validated succeeded model values before HTML rendering",
            "output": "execution.html",
        },
        "projection": "project/src/App.gsx",
        "projectionFiles": projection_files,
    }


def write_manifest(out: Path, sync: dict[str, object], async_example: dict[str, object]) -> None:
    files: dict[str, str] = {}
    for path in sorted(out.rglob("*")):
        if path.is_file() and path.name != "manifest.json":
            files[str(path.relative_to(out))] = digest(path)
    manifest = {
        "format": 1,
        "builder": "scripts/build-compilation-examples.py",
        "compiler": "scripts/gsxc",
        "toolchain": {str(path.relative_to(ROOT)): digest(path) for path in [
            ROOT / "build/gsxc", ROOT / "scripts/build-compilation-examples.py",
            ROOT / "scripts/check-compilation-examples.py",
            ROOT / ".tools/goose-v2026.6-linux-x64/goose", GOOSE_WASM / "bin/goosew",
        ]},
        "examples": [sync, async_example],
        "files": files,
    }
    (out / "manifest.json").write_text(json.dumps(manifest, indent=2, sort_keys=True) + "\n")


def main() -> None:
    parser = argparse.ArgumentParser()
    args = parser.parse_args()
    out_path = ROOT / "build/compilation"
    if out_path.is_symlink():
        raise SystemExit("compilation output must not be a symlink")
    out = out_path.resolve()
    if out.exists():
        shutil.rmtree(out)
    (out / "sync").mkdir(parents=True)
    (out / "async-static").mkdir(parents=True)
    sync = run_sync(out / "sync")
    async_example = run_async(out / "async-static")
    write_manifest(out, sync, async_example)
    print(f"compilation examples: {out}")


if __name__ == "__main__":
    main()

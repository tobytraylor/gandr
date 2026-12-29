#!/usr/bin/env python3
"""Source-backed async imported-helper proof.

The helper is ordinary Goose code; only the caller uses async lowering. This
keeps the test focused on module provenance and profile separation.
"""
from pathlib import Path
import hashlib
import json
import os
import subprocess
import tempfile

ROOT = Path(__file__).resolve().parents[1]
SUPPORT = ROOT / "examples/async/capabilities.goose"
TOOL = ROOT / ".tools/goose-to-wasm-v2026.6-10-linux-x64"


def run(*args, cwd=ROOT, check=True, extra_env=None):
    environment = os.environ.copy()
    if extra_env:
        environment.update({str(key): str(value) for key, value in extra_env.items()})
    return subprocess.run([str(value) for value in args], cwd=cwd, env=environment,
                          text=True, capture_output=True, check=check)


def compile_profile(source, out, *flags):
    result = run(ROOT / "scripts/gsxc", source, *flags, "--support", SUPPORT,
                 "--support-namespace", "async_support",
                 "--namespace", "async_import_model", "--out", out, check=False)
    assert result.returncode == 0, result.stderr
    manifest = json.loads((out / "manifest.json").read_text())
    assert manifest.get("profile") in {"scalar-async", "async-view-v1"}, manifest
    assert manifest.get("sourceSha256")
    return manifest


def assert_dependency_hash(manifest, path, expected):
    entries = {Path(item["path"]).resolve(): item["sha256"]
               for item in manifest.get("dependencies", [])}
    assert entries.get(path.resolve()) == expected, (path, expected, entries)


def component_import_checks(work, functions):
    source, child, out = work / "Composite.gsx", work / "Display.gsx", work / "components"
    entry = 'import .Display;\nfn App(){signal value=loadAdjusted(7);return <Display value={value}/>;}\n'
    source.write_text(entry)
    original = 'fn Display(value:i64){return <p>{value}</p>;}\n'
    child.write_text(original)
    first = compile_profile(source, out, "--async-view", "--functions", functions)
    assert_dependency_hash(first, child, hashlib.sha256(child.read_bytes()).hexdigest())
    def snapshot():
        return {str(p.relative_to(out)): hashlib.sha256(p.read_bytes()).hexdigest()
                for p in out.rglob("*") if p.is_file()}
    before = snapshot()
    try:
        for target, text, message, code in [
            (source, entry.replace(".Display", ".Missing"), "cannot resolve GSX module import", "GANDR-M018"),
            (child, "import .Composite;\n" + original, "cyclic GSX module import", "GANDR-M019"),
        ]:
            target.write_text(text)
            failed = run(ROOT / "scripts/gsxc", source, "--async-view", "--functions", functions,
                         "--support", SUPPORT, "--support-namespace", "async_support",
                         "--namespace", "async_import_model", "--out", out,
                         "--diagnostics", "json", check=False)
            assert failed.returncode != 0 and snapshot() == before
            diagnostic = json.loads(failed.stdout or failed.stderr)
            assert message in diagnostic["message"]
            assert diagnostic["code"] == code and diagnostic["hint"]
            assert diagnostic["help"] == {"path": f"docs/diagnostics/{code}.md"}
            assert diagnostic["location"]["file"] == str(target)
            assert diagnostic["location"]["line"] == 1
            assert diagnostic["location"]["column"] == 8 and diagnostic["excerpt"]
            source.write_text(entry)
            child.write_text(original)
        adapter_dir = work / "body_adapter"
        adapter_dir.mkdir()
        adapter = adapter_dir / "body_adapter.goose"
        adapter.write_bytes((ROOT / "examples/resources/body_adapter.goose").read_bytes())
        child.write_text((ROOT / "examples/resources/ResponseBody.gsx").read_text()
                         .replace("fn App()", "fn Display(value:i64)")
                         .replace("let value =", "let body_value =").replace("{value}", "{body_value}"))
        rejected = run(ROOT / "scripts/gsxc", source, "--async-view", "--functions", functions,
                       "--support", SUPPORT, "--support-namespace", "async_support",
                       "--namespace", "async_import_model", "--out", out, check=False)
        assert rejected.returncode != 0
        assert "private async-view component imports do not support server-only resource contracts" in rejected.stderr, rejected.stderr
        assert snapshot() == before
        child.write_text(original.replace("{value}", "{value + true}"))
        failed = run(ROOT / "scripts/gsxc", source, "--async-view", "--functions", functions,
                     "--support", SUPPORT, "--support-namespace", "async_support",
                     "--namespace", "async_import_model", "--out", out,
                     "--diagnostics", "json", check=False)
        assert failed.returncode != 0 and snapshot() == before
        diagnostic = json.loads(failed.stdout or failed.stderr)
        assert diagnostic["location"]["file"] == str(child)
        assert diagnostic["location"]["line"] == 1 and diagnostic["excerpt"]
        child.write_text(original.replace("<p>", "<strong>").replace("</p>", "</strong>"))
        changed = compile_profile(source, out, "--async-view", "--functions", functions)
        assert changed["schema"] != first["schema"]
        assert_dependency_hash(changed, child, hashlib.sha256(child.read_bytes()).hexdigest())
    finally:
        child.write_text(original)
    compile_profile(source, out, "--async-view", "--functions", functions)
    assert snapshot() == before


def execute_native_probe(out, helper):
    model = out / "async_import_model.goose"
    module_name = "async_import_model"
    if not model.exists():
        model = out / "model.goose"
        module_name = "model"
    assert model.exists(), list(out.iterdir())
    probe = out / "probe.goose"
    probe.write_text("""import std;
import __MODEL__ from "__MODEL_PATH__";
import helpers from "__HELPER__";
import async_tasks from "__TASKS__";
namespace q=async_tasks;
fn main() {
    assert(helpers::modeScore(helpers::Mode.warm)==1);
    assert(helpers::nextMode(helpers::Mode.warm)==helpers::Mode.cold);
    assert(helpers::label(2)=="π 🪿 value=2");
    var m=__MODEL__::begin_function(1,2);
    var work:q::Work[>..]=[];
    var body:u8[>..]=[];
    loop {
        work.clear();
        loop { let item,ok=q::take_work(m.scope); if !ok { break; } if item.kind==q::START { work.push(item); } }
        if work.len==0 { break; }
        for item in work {
            format(body,12);
            assert(__MODEL__::complete(m,item.ticket,200,body));
        }
    }
    assert(m.outcome.status==q::SUCCEEDED && m.outcome.value==27);
    var snapshot=__MODEL__::begin_function(2,2);
    work.clear();
    loop { let item,ok=q::take_work(snapshot.scope); if !ok { break; } if item.kind==q::START { work.push(item); } }
    assert(work.len==1);
    body.clear(); format(body,12);
    assert(__MODEL__::complete(snapshot,work[0].ticket,200,body));
    work.clear();
    loop { let item,ok=q::take_work(snapshot.scope); if !ok { break; } if item.kind==q::START { work.push(item); } }
    assert(work.len==1);
    body.clear(); format(body,13);
    assert(__MODEL__::complete(snapshot,work[0].ticket,200,body));
    assert(snapshot.outcome.status==q::SUCCEEDED);
    var rendered:u8[>..]=[]; __MODEL__::render(rendered,snapshot);
    assert(rendered=="{\\\"status\\\":2,\\\"error\\\":0,\\\"value\\\":\\\"π 🪿 value=12\\\"}");
    var summary=__MODEL__::begin_function(3,2);
    work.clear();
    loop { let item,ok=q::take_work(summary.scope); if !ok { break; } if item.kind==q::START { work.push(item); } }
    assert(work.len==1);
    body.clear(); format(body,12);
    assert(__MODEL__::complete(summary,work[0].ticket,200,body));
    work.clear();
    loop { let item,ok=q::take_work(summary.scope); if !ok { break; } if item.kind==q::START { work.push(item); } }
    assert(work.len==1);
    body.clear(); format(body,13);
    assert(__MODEL__::complete(summary,work[0].ticket,200,body));
    assert(summary.outcome.status==q::SUCCEEDED);
    rendered.clear(); __MODEL__::render(rendered,summary);
    assert(rendered=="{\\\"status\\\":2,\\\"error\\\":0,\\\"value\\\":{\\\"total\\\":27,\\\"ok\\\":true,\\\"label\\\":\\\"π 🪿 v12\\\"}}");
    var mode=__MODEL__::begin_function(4,2);
    work.clear();
    loop { let item,ok=q::take_work(mode.scope); if !ok { break; } if item.kind==q::START { work.push(item); } }
    assert(work.len==1);
    body.clear(); format(body,12);
    assert(__MODEL__::complete(mode,work[0].ticket,200,body));
    assert(mode.outcome.status==q::SUCCEEDED && mode.outcome.value==1);
    var positive=__MODEL__::begin_function(5,2);
    work.clear();
    loop { let item,ok=q::take_work(positive.scope); if !ok { break; } if item.kind==q::START { work.push(item); } }
    assert(work.len==1);
    body.clear(); format(body,12);
    assert(__MODEL__::complete(positive,work[0].ticket,200,body));
    assert(positive.outcome.status==q::SUCCEEDED && positive.outcome.value==0);
    var canceled=__MODEL__::begin_function(1,3);
    work.clear();
    loop { let item,ok=q::take_work(canceled.scope); if !ok { break; } if item.kind==q::START { work.push(item); } }
    assert(work.len==1);
    let late=work[0].ticket;
    __MODEL__::dispose(canceled);
    body.clear(); format(body,99);
    assert(!__MODEL__::complete(canceled,late,200,body));
    print("PASS imported helper awaited native completion");
}
""".replace("__HELPER__", str(helper.parent)).replace("__TASKS__", str(ROOT / "packages/runtime/tasks")).replace("__MODEL__", module_name).replace("__MODEL_PATH__", str(out)))
    native = out / "probe"
    result = run(ROOT / "scripts/goose", "build", "--debug", "-o", native, probe, check=False)
    assert result.returncode == 0, result.stderr
    executed = run(native, check=False)
    assert executed.returncode == 0, executed.stdout + executed.stderr
    assert "PASS imported helper awaited native completion" in executed.stdout
    wasm_probe = out / "probe.wasm"
    run(TOOL / "bin/goosew", probe, "--stdlib", TOOL / "stdlib-web", "-O2",
        "--wasm-max-pages", "256", "-o", wasm_probe)
    wasm_run = run("node", ROOT / "tests/async_imports.mjs", cwd=ROOT,
                   extra_env={"GANDR_ASYNC_IMPORTS_WASM": wasm_probe}, check=False)
    assert wasm_run.returncode == 0, wasm_run.stderr
    evidence_dir = ROOT / "build/async-imports-report"
    evidence_dir.mkdir(parents=True, exist_ok=True)
    (evidence_dir / "standalone-evidence.json").write_text(json.dumps({
        "scope": "standalone imported helper native and Wasm",
        "helperSha256": hashlib.sha256(helper.read_bytes()).hexdigest(),
        "wasmSha256": hashlib.sha256(wasm_probe.read_bytes()).hexdigest(),
        "nativeStdout": executed.stdout,
        "wasmStdout": wasm_run.stdout,
    }, ensure_ascii=False, indent=2) + "\n")


with tempfile.TemporaryDirectory(prefix="gandr-async-imports-") as directory:
    work = Path(directory)
    source = work / "Main.gsx"
    helper = work / "helpers.goose"
    source.write_text((ROOT / "examples/async_imports/Main.gsx").read_text())
    helper.write_text((ROOT / "examples/async_imports/helpers.goose").read_text())
    out = work / "standalone"
    first = compile_profile(source, out, "--async")
    helper_before = helper.read_bytes()
    source_hash = hashlib.sha256(helper_before).hexdigest()
    assert_dependency_hash(first, helper, source_hash)
    client = out / "client.goose"
    assert client.exists()
    wasm = out / "client.wasm"
    wasm_build = run(TOOL / "bin/goosew", client, "--stdlib", TOOL / "stdlib-web", "-O2",
                     "--wasm-max-pages", "256", "-o", wasm, check=False)
    assert wasm_build.returncode == 0, wasm_build.stderr
    assert wasm.read_bytes()[:4] == b"\0asm"
    execute_native_probe(out, helper)

    functions = work / "Functions.gsx"
    view = work / "AsyncView.gsx"
    functions.write_text((ROOT / "examples/async_imports/Functions.gsx").read_text())
    view.write_text((ROOT / "examples/async_imports/AsyncView.gsx").read_text())
    shared = work / "view"
    second = compile_profile(view, shared, "--async-view", "--functions", functions)
    assert second["profile"] == "async-view-v1", second
    component_import_checks(work, functions)
    assert (shared / "client.goose").exists()
    view_wasm = shared / "client.wasm"
    view_build = run(TOOL / "bin/goosew", shared / "client.goose", "--stdlib",
                     TOOL / "stdlib-web", "-O2", "--wasm-max-pages", "256",
                     "-o", view_wasm, check=False)
    assert view_build.returncode == 0, view_build.stderr
    view_env = {"GANDR_ASYNC_IMPORTS_VIEW_OUT": shared,
                "GANDR_ASYNC_IMPORTS_VIEW_SOURCE": helper.parent}
    view_native = run("python3", ROOT / "tests/async_imports_view.py",
                      check=False, extra_env=view_env)
    assert view_native.returncode == 0, view_native.stdout + view_native.stderr
    view_browser = run("node", ROOT / "tests/async_imports_view.mjs", cwd=ROOT,
                       check=False, extra_env=view_env)
    assert view_browser.returncode == 0, view_browser.stdout + view_browser.stderr

    helper.write_text(helper.read_text().replace("value * 2 + 3", "value * 3 + 4"))
    helper_after = helper.read_bytes()
    helper_after_hash = hashlib.sha256(helper_after).hexdigest()
    changed = compile_profile(source, work / "changed", "--async")
    assert changed.get("sourceSha256") != first.get("sourceSha256"), (first, changed)
    assert_dependency_hash(changed, helper, helper_after_hash)
    changed_view = compile_profile(view, work / "changed-view", "--async-view",
                                   "--functions", functions)
    assert changed_view.get("sourceSha256") != second.get("sourceSha256"), (second, changed_view)
    assert changed_view.get("schema") != second.get("schema"), (second, changed_view)
    assert_dependency_hash(changed_view, helper, helper_after_hash)

    bad = work / "bad.gsx"
    bad.write_text('import std from "./helpers";\nasync fn App(id:i64)->i64 { return await fetchNumber(id); }\n')
    failed = run(ROOT / "scripts/gsxc", bad, "--async", "--support", SUPPORT,
                 "--support-namespace", "async_support", "--namespace",
                 "bad_async_import", "--out", work / "bad-out", check=False)
    assert failed.returncode != 0

    def rejected_case(name, app_text, files, expected):
        case = work / ("reject-" + name)
        case.mkdir()
        (case / "Main.gsx").write_text(app_text)
        for relative, contents in files.items():
            target = case / relative
            target.parent.mkdir(parents=True, exist_ok=True)
            target.write_text(contents)
        result = run(ROOT / "scripts/gsxc", case / "Main.gsx", "--async",
                     "--support", SUPPORT, "--support-namespace", "async_support",
                     "--namespace", "reject_" + name.replace("-", "_"),
                     "--out", case / "out",
                     check=False, extra_env={"GANDR_PROJECT_ROOT": case})
        assert result.returncode != 0, (name, result.stdout, result.stderr)
        diagnostic = result.stdout + result.stderr
        assert expected in diagnostic, (name, expected, diagnostic)

    prefix = 'extern async fn fetchNumber(id:i64)->i64;\n'
    rejected_case("extern", 'import helpers from "./helpers";\n' + prefix +
        'async fn App(id:i64)->i64 { return await fetchNumber(id); }\n',
        {"helpers.goose": 'namespace helpers; extern fn native_only() -> i64 = "native_only";\n'},
        "native-only module")
    rejected_case("build-sidecar", 'import helpers from "./helpers";\n' + prefix +
        'async fn App(id:i64)->i64 { return await fetchNumber(id); }\n',
        {"helpers.goose": 'namespace helpers; fn adjust(value:i64)->i64 { return value; }\n',
         "helpers.build": 'c_sources = ["helper.c"];\n'}, "native .build sidecar")
    rejected_case("missing", 'import missing from "./missing";\n' + prefix +
        'async fn App(id:i64)->i64 { return await fetchNumber(id); }\n', {},
        "cannot resolve async Goose module import")
    rejected_case("wrong-argument", 'import helpers from "./helpers";\n' + prefix +
        'async fn App(id:i64)->i64 { return helpers::adjust(true); }\n',
        {"helpers.goose": 'namespace helpers; fn adjust(value:i64)->i64 { return value; }\n'},
        "imported helper argument type does not match")
    rejected_case("wrong-arity", 'import helpers from "./helpers";\n' + prefix +
        'async fn App(id:i64)->i64 { return helpers::adjust(); }\n',
        {"helpers.goose": 'namespace helpers; fn adjust(value:i64)->i64 { return value; }\n'},
        "imported helper argument count does not match")
    rejected_case("alias-collision", 'import helpers from "./helpers";\n'
        'import other from "./helpers";\n' + prefix +
        'async fn App(id:i64)->i64 { return await fetchNumber(id); }\n',
        {"helpers.goose": 'namespace helpers; fn adjust(value:i64)->i64 { return value; }\n'},
        "different aliases")
    rejected_case("transitive-cycle", 'import helpers from "helpers";\n' + prefix +
        'async fn App(id:i64)->i64 { return await fetchNumber(id); }\n',
        {"helpers/helpers.goose": 'namespace helpers; import detail from "./detail";\n'
            'fn adjust(value:i64)->i64 { return detail::triple(value); }\n',
         "helpers/detail/detail.goose": 'namespace detail; import helpers from "../helpers";\n'
            'fn triple(value:i64)->i64 { return helpers::adjust(value); }\n'},
        "cyclic transitive Goose helper import")

run("python3", ROOT / "tests/async_import_privacy.py")

print("PASS async imported ordinary Goose helper source/profile/dependency proof")

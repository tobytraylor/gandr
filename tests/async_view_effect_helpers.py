"""Focused proof for static async-view effects calling support helpers."""
from pathlib import Path
import hashlib, json, os, shutil, subprocess, tempfile, time

ROOT = Path(__file__).resolve().parents[1]
OUT = ROOT / "build" / "dec23-release" / "B008" / "async-view-effect-helpers"
OUT.mkdir(parents=True, exist_ok=True)
SOURCE = ROOT / "examples" / "async_effects" / "Component.gsx"
FUNCTIONS = ROOT / "examples" / "async_effects" / "Functions.gsx"
SUPPORT = ROOT / "examples" / "async_effects" / "capabilities.goose"
NAMESPACE = "async_view_effect_helpers"

def run(cmd, **kwargs):
    return subprocess.run(cmd, cwd=ROOT, check=True, **kwargs)

run([str(ROOT / "scripts/gsxc"), str(SOURCE), "--async-view", "--functions", str(FUNCTIONS),
     "--support", str(SUPPORT), "--support-namespace", "async_effects_support",
     "--namespace", NAMESPACE, "--out", str(OUT)])

# The compiler's derived support namespace remains a supported spelling.
run([str(ROOT / "scripts/gsxc"), str(SOURCE), "--async-view", "--functions", str(FUNCTIONS),
     "--support", str(SUPPORT), "--namespace", NAMESPACE + "_default", "--out", str(OUT.parent / "async-view-effect-default")])

probe = OUT / "conformance.goose"
probe.write_text(f'''import std;
import os;
import async_tasks from "../../../../packages/runtime/tasks";
import {NAMESPACE};
import {NAMESPACE}_owner;
namespace q=async_tasks;
fn answer(m:{NAMESPACE}_owner::Owner&, work:q::Work&, value:i64) {{
    var body:u8[>..]=[]; format(body, value);
    assert({NAMESPACE}_owner::complete(m, work.ticket, 200, body));
}}
fn main() {{
    var m={NAMESPACE}_owner::begin(); var starts:i64=0;
    loop {{
        let work,ok={NAMESPACE}_owner::take_work(m);
        if ok {{ if work.kind==q::START {{ starts+=1; answer(m,work,10); }} }}
        else if {NAMESPACE}_owner::continue_pending(m)>0 {{ }}
        else {{ break; }}
    }}
    assert(starts==1 && m.status==q::SUCCEEDED);
    var html:u8[>..]=[]; {NAMESPACE}::html(html,m.published);
    assert(find(html,"10")>=0 && find(html,"true")>=0);
    let image:{NAMESPACE}::State[1]=[m.published];
    assert(write_file("{OUT}/state.bin",to_bytes(image)));
    assert(write_file("{OUT}/initial.html",html));
    print("PASS static async-view effect helper native");
}}
''')
run([str(ROOT / "scripts/goose"), "build", "--debug", "--stdlib",
     str(ROOT / ".tools/goose-v2026.6-linux-x64/stdlib"), "-o", str(OUT / "conformance"), str(probe)])
native = subprocess.run([str(OUT / "conformance")], cwd=ROOT, check=True, text=True,
                        capture_output=True)
(OUT / "native-output.log").write_text(native.stdout)
assert "effect-value=" not in native.stdout and "effect-flag=" not in native.stdout

tool = ROOT / ".tools/goose-to-wasm-v2026.6-10-linux-x64"
run([str(tool / "bin/goosew"), str(OUT / "client.goose"), "--stdlib", str(tool / "stdlib-web"),
     "-O2", "--wasm-max-pages", "256", "-o", str(OUT / "client.wasm")])
env = dict(os.environ, ASYNC_VIEW_EFFECT_OUT=str(OUT))
if os.environ.get("B008_SKIP_BROWSER") != "1":
    run(["node", str(ROOT / "tests/async_view_effect_helpers.mjs")], env=env)

snapshot = {str(p.relative_to(OUT)): p.read_bytes() for p in OUT.rglob("*") if p.is_file()}
NEGATIVE = OUT.parent / f"async-view-effect-helpers-negative-{time.time_ns()}"
NEGATIVE.mkdir(parents=True)
# Strings are admitted by the bounded extension. Keep the unsupported-type
# controls meaningful with a declared record value rather than a string literal.
negative_functions = NEGATIVE / "record-functions.gsx"
negative_functions.write_text(FUNCTIONS.read_text() + "\nstruct UnsupportedEffect { value:i64 }\nasync fn loadUnsupported(id:i64)->UnsupportedEffect { return UnsupportedEffect { value:id }; }\n")
record_base = SOURCE.read_text().replace("signal result = load(input);", "signal result = load(input);\n    signal unsupported = loadUnsupported(input);")
record_control = NEGATIVE / "record-control.gsx"
record_control.write_text(record_base)
run([str(ROOT / "scripts/gsxc"), str(record_control), "--async-view", "--functions", str(negative_functions),
     "--support", str(SUPPORT), "--support-namespace", "async_effects_support",
     "--namespace", NAMESPACE, "--out", str(NEGATIVE / "record-control")])
bad_cases = {
    "bad-helper-argument": record_base.replace("observe_value(current);", "observe_value(unsupported);"),
    "bad-helper-first-argument": record_base.replace("observe_value(current);", "observe_pair(unsupported, true);"),
    "bad-trigger": record_base.replace("effect(isEven)", "effect(unsupported)"),
    "bad-cleanup-local": SOURCE.read_text().replace("effect(result) { current => observe_value(current); }", 'effect(result) { current => let local = acquire(current); cleanup(local) { handle => release_handle(handle); } }'),
    "bad-extra-child": SOURCE.read_text().replace("fn App() {", 'fn Extra() { return <p>extra</p>; }\n\nfn App() {').replace("<main>", "<main><Extra />", 1),
}
negative = []
expected = {
    "bad-helper-argument": "async-view effect helpers support only i64, bool or bounded string arguments",
    "bad-helper-first-argument": "async-view effect helpers support only i64, bool or bounded string arguments",
    "bad-trigger": "async-view effect helper triggers support only i64, bool or bounded string",
    "bad-cleanup-local": "effect cleanup locals and blocks, including owned UTF-8 cleanup captures, require the default synchronous profile",
    "bad-extra-child": "async-view effect helpers require one private static owner without UI or keyed boundaries",
}
for name, text in bad_cases.items():
    bad = NEGATIVE / f"{name}.gsx"
    bad.write_text(text)
    result = subprocess.run([str(ROOT / "scripts/gsxc"), str(bad), "--async-view", "--functions", str(negative_functions),
                             "--support", str(SUPPORT), "--support-namespace", "async_effects_support",
                             "--namespace", NAMESPACE, "--diagnostics", "json", "--out", str(OUT)], cwd=ROOT, text=True,
                            capture_output=True)
    assert result.returncode != 0 and result.stderr == "", (name, result.stdout, result.stderr)
    diagnostic = json.loads(result.stdout)
    assert expected[name] in diagnostic.get("message", ""), diagnostic
    assert diagnostic.get("location", {}).get("file") == str(bad), diagnostic
    assert diagnostic.get("location", {}).get("line", 0) > 0, diagnostic
    negative.append({"name": name, "code": diagnostic.get("code"), "message": diagnostic.get("message")})
    assert {str(p.relative_to(OUT)): p.read_bytes() for p in OUT.rglob("*") if p.is_file()} == snapshot, name

profile_functions = NEGATIVE / "profile-functions.gsx"
profile_functions.write_text("async fn load(id:i64) -> i64 { return await serverConstant(id); }\n")
profile_server = NEGATIVE / "profile-server.gsx"
profile_server.write_text("server async fn serverConstant(id:i64) -> i64 { return id + 9; }\n")
action_functions = NEGATIVE / "action-functions.gsx"
action_functions.write_text("// No shared computations.\n")
action_server = NEGATIVE / "action-server.gsx"
action_server.write_text("server action fn updateScore(id:i64) -> i64 { return id + 1; }\n")
action_source = '''fn App() {
    signal input = 1;
    signal response = 0;
    effect(response) { value => observe_value(value); }
    return <form onSubmit={() => response = updateScore(input)}><button type="submit">Update</button><p>{response}</p></form>;
}
'''
stream_source = '''fn App() {
    signal input = 3;
    signal result = loadPair(input);
    effect(result) { value => observe_value(value); }
    return <main><p>{result}</p></main>;
}
'''
profile_cases = [
    ("actions-profile", ["--actions", "--functions", str(action_functions), "--server-functions", str(action_server), "--support", str(SUPPORT), "--support-namespace", "async_effects_support"], action_source),
    ("server-profile", ["--functions", str(profile_functions), "--server-functions", str(profile_server), "--support", str(SUPPORT), "--support-namespace", "async_effects_support"], SOURCE.read_text()),
    ("stream-profile", ["--stream-output", "--functions", str(ROOT / "examples/async/Parallel.gsx"), "--support", str(ROOT / "examples/streaming/support.goose"), "--support-namespace", "stream_model_support"], stream_source),
]
profile_message = "effect helpers and cleanup, including owned UTF-8 cleanup captures, require a private non-streaming async-view; actions and server functions are not supported"
for name, flags, text in profile_cases:
    profile_flag = [] if "--actions" in flags else ["--async-view"]
    # Prove each surrounding profile is admitted without helper effects, so
    # rejection cannot pass through an unrelated missing call or bad form.
    baseline = NEGATIVE / f"{name}-baseline.gsx"
    baseline.write_text("\n".join(line for line in text.splitlines() if "effect(" not in line) + "\n")
    run([str(ROOT / "scripts/gsxc"), str(baseline), *profile_flag, *flags,
         "--namespace", NAMESPACE, "--out", str(NEGATIVE / f"{name}-baseline")])
    bad = NEGATIVE / f"{name}.gsx"
    bad.write_text(text)
    result = subprocess.run([str(ROOT / "scripts/gsxc"), str(bad), *profile_flag, *flags,
                             "--namespace", NAMESPACE, "--diagnostics", "json", "--out", str(OUT)], cwd=ROOT,
                            text=True, capture_output=True)
    assert result.returncode != 0 and result.stderr == "", (name, result.stdout, result.stderr)
    diagnostic = json.loads(result.stdout)
    assert profile_message in diagnostic.get("message", ""), diagnostic
    assert diagnostic.get("location", {}).get("file") == str(bad), diagnostic
    assert diagnostic.get("location", {}).get("line", 0) > 0, diagnostic
    assert {str(p.relative_to(OUT)): p.read_bytes() for p in OUT.rglob("*") if p.is_file()} == snapshot, name
    negative.append({"name": name, "code": diagnostic.get("code"), "message": diagnostic.get("message")})

browser_run = os.environ.get("B008_SKIP_BROWSER") != "1"
(OUT / "qualification.json").write_text(json.dumps({
    "sourceSha256": hashlib.sha256(SOURCE.read_bytes()).hexdigest(),
    "functionsSha256": hashlib.sha256(FUNCTIONS.read_bytes()).hexdigest(),
    "supportSha256": hashlib.sha256(SUPPORT.read_bytes()).hexdigest(),
    "native": True, "wasmCompiled": True, "executedWasm": browser_run, "qualified": browser_run,
    "browser": "Chromium and Firefox via synthetic 5589 route" if browser_run else "not run (B008_SKIP_BROWSER=1)",
    "negativeCases": negative, "fullSuiteRun": False,
    "limits": ["private static one-owner async-view", "i64/bool effect helper triggers and scalar arguments", "no cleanup, actions, server, stream or dynamic ownership claim"]
}, indent=2) + "\n")
print("PASS static async-view effect helper native/Wasm" + ("/browser proof" if browser_run else "; browser deferred"))

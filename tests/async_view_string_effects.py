"""Focused proof for static async-view effects calling support helpers."""
from pathlib import Path
import hashlib, json, os, shutil, subprocess, tempfile, time

ROOT = Path(__file__).resolve().parents[1]
OUT = Path(os.environ.get("GANDR_ASYNC_VIEW_STRING_EFFECTS_OUT", ROOT / "build" / "async-view-string-effects"))
OUT.mkdir(parents=True, exist_ok=True)
SOURCE = ROOT / "examples" / "async_effects" / "StringComponent.gsx"
FUNCTIONS = ROOT / "examples" / "async_effects" / "StringFunctions.gsx"
SUPPORT = ROOT / "examples" / "async_effects" / "string_capabilities.goose"
NAMESPACE = "async_view_string_effects"

def run(cmd, **kwargs):
    return subprocess.run(cmd, cwd=ROOT, check=True, **kwargs)

run([str(ROOT / "scripts/gsxc"), str(SOURCE), "--async-view", "--functions", str(FUNCTIONS),
     "--support", str(SUPPORT), "--support-namespace", "async_string_effects_support",
     "--namespace", NAMESPACE, "--out", str(OUT)])

# The compiler's derived support namespace remains a supported spelling.
run([str(ROOT / "scripts/gsxc"), str(SOURCE), "--async-view", "--functions", str(FUNCTIONS),
     "--support", str(SUPPORT), "--namespace", NAMESPACE + "_default", "--out", str(OUT.parent / "async-view-effect-default")])

manifest = json.loads((OUT / "manifest.json").read_text())
assert manifest["profile"].startswith("async-view") and manifest["root"] == "App"
message_field = next(field["id"] for field in manifest["fields"] if field["name"] == "message")

probe = OUT / "conformance.goose"
probe.write_text(f'''import std;
import os;
import async_tasks from "{ROOT / 'packages/runtime/tasks'}";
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
    assert({NAMESPACE}::valid(m.published));
    var html:u8[>..]=[]; {NAMESPACE}::html(html,m.published);
    assert(find(html,"π 🪿")>=0 && find(html,"true")>=0);
    let image:{NAMESPACE}::State[1]=[m.published];
    assert(write_file("{OUT}/state.bin",to_bytes(image)));
    assert(write_file("{OUT}/initial.html",html));
    var corrupt_length:{NAMESPACE}::State[1]=[m.published];
    corrupt_length[0].v{message_field}.len=257;
    assert(!{NAMESPACE}::valid(corrupt_length[0]));
    assert(write_file("{OUT}/corrupt-length.bin",to_bytes(corrupt_length)));
    var corrupt_utf8:{NAMESPACE}::State[1]=[m.published];
    corrupt_utf8[0].v{message_field}.bytes[0]=255;
    assert(!{NAMESPACE}::valid(corrupt_utf8[0]));
    assert(write_file("{OUT}/corrupt-utf8.bin",to_bytes(corrupt_utf8)));
    var corrupt_tail:{NAMESPACE}::State[1]=[m.published];
    corrupt_tail[0].v{message_field}.bytes[corrupt_tail[0].v{message_field}.len]=1;
    assert(!{NAMESPACE}::valid(corrupt_tail[0]));
    assert(write_file("{OUT}/corrupt-tail.bin",to_bytes(corrupt_tail)));
    print("PASS static async-view effect helper native");
}}
''')
run([str(ROOT / "scripts/goose"), "build", "--debug", "--stdlib",
     str(ROOT / ".tools/goose-v2026.6-linux-x64/stdlib"), "-o", str(OUT / "conformance"), str(probe)])
native = subprocess.run([str(OUT / "conformance")], cwd=ROOT, check=True, text=True,
                        capture_output=True)
(OUT / "native-output.log").write_text(native.stdout)
assert "effect-text=" not in native.stdout and "effect-flag=" not in native.stdout

tool = ROOT / ".tools/goose-to-wasm-v2026.6-10-linux-x64"
run([str(tool / "bin/goosew"), str(OUT / "client.goose"), "--stdlib", str(tool / "stdlib-web"),
     "-O2", "--wasm-max-pages", "256", "-o", str(OUT / "client.wasm")])
env = dict(os.environ, GANDR_ASYNC_VIEW_STRING_EFFECTS_OUT=str(OUT))
if os.environ.get("B008_SKIP_BROWSER") != "1":
    run(["node", str(ROOT / "tests/async_view_string_effects.mjs")], env=env)

snapshot = {str(p.relative_to(OUT)): p.read_bytes() for p in OUT.rglob("*") if p.is_file()}
NEGATIVE = OUT.parent / f"async-view-effect-helpers-negative-{time.time_ns()}"
NEGATIVE.mkdir(parents=True)
negative_functions = NEGATIVE / "record-functions.gsx"
negative_functions.write_text(FUNCTIONS.read_text() + "\nstruct Profile { count:i64, label:string }\nasync fn loadProfile(id:i64)->Profile { return Profile { count:id, label:\"profile\" }; }\n")
bad_cases = {
    "bad-helper-argument": SOURCE.read_text().replace("signal active = true;", "signal active = true;\n    signal profile = loadProfile(input);").replace('observe_text(text, "fixed π", input)', 'observe_text(text, "fixed π", profile)'),
    "bad-helper-first-argument": SOURCE.read_text().replace("signal active = true;", "signal active = true;\n    signal profile = loadProfile(input);").replace('observe_text(text, "fixed π", input)', 'observe_text(profile, "fixed π", input)'),
    "bad-trigger": SOURCE.read_text().replace("signal active = true;", "signal active = true;\n    signal profile = loadProfile(input);").replace("effect(message)", 'effect(profile)'),
    "bad-cleanup-local": SOURCE.read_text().replace('effect(message) { text => observe_text(text, "fixed π", input); }', 'effect(message) { text => let local = acquire(input); cleanup(local) { handle => release_handle(handle); } }'),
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
                             "--support", str(SUPPORT), "--support-namespace", "async_string_effects_support",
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
profile_functions.write_text('async fn loadLabel(id:i64) -> string { return "profile"; }\n')
profile_server = NEGATIVE / "profile-server.gsx"
profile_server.write_text((ROOT / "examples/server_functions/Server.gsx").read_text())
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
profile_effect_source = '''fn App() {
    signal input = 1;
    signal message = loadLabel(input);
    effect(input) { value => observe_flag(value, input); }
    return <main><p>{input}</p></main>;
}
'''
stream_effect_source = '''fn App() {
    signal input = 1;
    signal message = loadPair(input);
    effect(input) { value => observe_flag(value, input); }
    return <main><p>{input}</p></main>;
}
'''
profile_cases = [
    ("actions-profile", ["--actions", "--functions", str(action_functions), "--server-functions", str(action_server), "--support", str(SUPPORT), "--support-namespace", "async_string_effects_support"], action_source),
    ("server-profile", ["--functions", str(profile_functions), "--server-functions", str(profile_server), "--support", str(ROOT / "examples/server_functions/capabilities.goose"), "--support-namespace", "server_function_model_support"], profile_effect_source),
    ("stream-profile", ["--stream-output", "--functions", str(ROOT / "examples/async/Parallel.gsx"), "--support", str(ROOT / "examples/streaming/support.goose"), "--support-namespace", "stream_model_support"], stream_effect_source),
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
    "limits": ["private static one-owner async-view", "i64/bool/bounded-string helper triggers and arguments", "no cleanup, actions, server, stream or dynamic ownership claim"]
}, indent=2) + "\n")
print("PASS static async-view effect helper native/Wasm" + ("/browser proof" if browser_run else "; browser deferred"))

#!/usr/bin/env python3
"""B009 nominal fieldless enum local replacement native/Wasm proof."""
from pathlib import Path
import hashlib, json, os, re, shutil, subprocess, tempfile

ROOT = Path(__file__).resolve().parents[1]
OUT = Path(os.environ.get("GANDR_ASYNC_MUTABLE_ENUM_OUT", ROOT / "build/async-mutable-enum"))
SOURCE = ROOT / "examples/async_records/MutableEnum.gsx"
SUPPORT = ROOT / "examples/async/capabilities.goose"
WASM = ROOT / ".tools/goose-to-wasm-v2026.6-10-linux-x64"
OUT.mkdir(parents=True, exist_ok=True)

def run(command, **kwargs):
    return subprocess.run([str(x) for x in command], cwd=ROOT, text=True, **kwargs)

def compile_source(source, namespace, destination, diagnostics=False):
    command = [ROOT / "scripts/gsxc", source, "--async", "--support", SUPPORT,
               "--namespace", namespace, "--out", destination]
    if diagnostics: command += ["--diagnostics", "json"]
    return run(command, capture_output=True)

def inventory(root):
    return {str(p.relative_to(root)): hashlib.sha256(p.read_bytes()).hexdigest()
            for p in root.rglob("*") if p.is_file()}

result = compile_source(SOURCE, "mutable_enum_model", OUT / "generated")
assert result.returncode == 0, result.stdout + result.stderr
manifest = json.loads((OUT / "generated/manifest.json").read_text())
assert manifest["profile"] == "scalar-async" and manifest["root"] == "App"
declared_all = re.findall(r"(?m)^(?:extern )?async fn ([A-Za-z_][A-Za-z0-9_]*)\s*\(", SOURCE.read_text())
declared = re.findall(r"(?m)^async fn ([A-Za-z_][A-Za-z0-9_]*)\s*\(", SOURCE.read_text())
assert declared_all[0] == "fetchNumber" and declared_all[1:] == declared
ids = {name: i + 1 for i, name in enumerate(declared)}
assert declared[:5] == ["loadMode", "App", "Immediate", "Loop", "Echo"], declared
generated_model = OUT / "generated/mutable_enum_model.goose"
generated_text = generated_model.read_text()
assert f"begin_function({ids['App']},argument" in generated_text
(OUT / "function-ids.json").write_text(json.dumps(ids, indent=2) + "\n")

with tempfile.TemporaryDirectory(prefix="gandr-mutable-enum-negative-", dir=OUT) as temp:
    work = Path(temp)
    enum_import = os.path.relpath(ROOT / "examples/async_records", work)
    cases = {
        "wrong-nominal": f'import enum_modes from "{enum_import}";\nasync fn App()->enum_modes::Mode {{ var mode=enum_modes::Mode.cold; mode=enum_modes::OtherMode.warm; return mode; }}\n',
        "bool-mismatch": f'import enum_modes from "{enum_import}";\nasync fn App()->enum_modes::Mode {{ var mode=enum_modes::Mode.cold; mode=true; return mode; }}\n',
        "i64-mismatch": f'import enum_modes from "{enum_import}";\nasync fn App()->enum_modes::Mode {{ var mode=enum_modes::Mode.cold; mode=1; return mode; }}\n',
        "immutable": f'import enum_modes from "{enum_import}";\nasync fn App()->enum_modes::Mode {{ let mode=enum_modes::Mode.cold; mode=enum_modes::Mode.warm; return mode; }}\n',
        "enum-plus": f'import enum_modes from "{enum_import}";\nasync fn App()->enum_modes::Mode {{ var mode=enum_modes::Mode.cold; mode += enum_modes::Mode.warm; return mode; }}\n',
        "unawaited": f'import enum_modes from "{enum_import}";\nasync fn child(id:i64)->enum_modes::Mode {{ return enum_modes::Mode.warm; }}\nasync fn App(id:i64)->enum_modes::Mode {{ var mode=enum_modes::Mode.cold; mode=child(id); return mode; }}\n',
    }
    reports = {}
    positive_tree = inventory(OUT / "generated")
    for name, text in cases.items():
        source = work / (name + ".gsx"); source.write_text(text)
        before_source = source.read_bytes(); before_tree = inventory(OUT / "generated")
        rejected = compile_source(source, "mutable_enum_model", OUT / "generated", diagnostics=True)
        assert rejected.returncode != 0, name
        diagnostic = json.loads(rejected.stdout)
        assert diagnostic["location"] and diagnostic["location"]["line"] > 0
        assert diagnostic["location"]["file"] == str(source)
        assert diagnostic["location"]["columnUnit"] == "unicode-codepoint"
        line = diagnostic["location"]["line"]
        assert diagnostic["excerpt"]["text"] == text.splitlines()[line - 1]
        assert diagnostic["excerpt"]["caretColumn"] == diagnostic["location"]["column"]
        expected = {
            "wrong-nominal": "mutable local assignment type mismatch",
            "bool-mismatch": "mutable local assignment type mismatch",
            "i64-mismatch": "mutable local assignment type mismatch",
            "immutable": "only var locals may be reassigned",
            "enum-plus": "+= supports i64 accumulators only",
            "unawaited": "mutable local async assignments require await",
        }[name]
        assert diagnostic["message"] == expected
        assert source.read_bytes() == before_source and inventory(OUT / "generated") == before_tree == positive_tree
        reports[name] = diagnostic
    (OUT / "negative-diagnostics.json").write_text(json.dumps(reports, indent=2) + "\n")

if os.environ.get("GANDR_PREPARE_ONLY") == "1":
    print("PASS mutable enum source/diagnostic preparation")
    raise SystemExit(0)

package = OUT / "model"; package.mkdir(exist_ok=True)
shutil.copy2(generated_model, package / generated_model.name)
shutil.copy2(OUT / "generated/async_support.goose", package / "async_support.goose")
shutil.copy2(ROOT / "examples/async_records/enum_modes.goose", package / "enum_modes.goose")
probe = OUT / "conformance.goose"
enum_import_probe = os.path.relpath(ROOT / "examples/async_records", OUT)
probe.write_text(f'''import std;
import mutable_enum_model from "./model";
import enum_modes from "{enum_import_probe}";
import async_tasks from "{ROOT / 'packages/runtime/tasks'}";
namespace q=async_tasks;
fn gather(m:mutable_enum_model::Program&,out:q::Work[>..]&) {{ out.clear(); loop {{ let w,ok=q::take_work(m.scope); if !ok {{ break; }} out.push(w); }} }}
fn finish(m:mutable_enum_model::Program&,w:q::Work,value:i64) {{ var body:u8[>..]=[]; format(body,value); assert(mutable_enum_model::complete(m,w.ticket,200,body)); }}
fn main() {{
 var immediate=mutable_enum_model::begin_function({ids['Immediate']},0); assert(immediate.outcome.status==q::SUCCEEDED&&immediate.outcome.value==1); print("IMMEDIATE WARM");
 var looped=mutable_enum_model::begin_function({ids['Loop']},0); assert(looped.outcome.status==q::SUCCEEDED&&looped.outcome.value==0); print("LOOP COLD");
 var echo=mutable_enum_model::begin_function({ids['Echo']},1); assert(echo.outcome.status==q::SUCCEEDED&&echo.outcome.value==1); print("ECHO WARM");
 var work:q::Work[>..]=[]; var app=mutable_enum_model::begin_function({ids['App']},7); gather(app,work); assert(work.len==1&&work[0].kind==q::START&&work[0].request.key==7); finish(app,work[0],1); assert(app.outcome.status==q::SUCCEEDED&&app.outcome.value==1); print("APP WARM");
 var cold=mutable_enum_model::begin_function({ids['App']},0); gather(cold,work); assert(work.len==1&&work[0].request.key==0); finish(cold,work[0],-1); assert(cold.outcome.status==q::SUCCEEDED&&cold.outcome.value==0); print("APP COLD");
 for bad in [-1 as i64,2,99] {{ var invalid=mutable_enum_model::begin_function({ids['Echo']},bad); assert(invalid.outcome.status==q::FAILED&&invalid.outcome.error.kind==q::INVALID); }} print("INVALID ORDINALS");
 var cancelled=mutable_enum_model::begin_function({ids['App']},7); gather(cancelled,work); let stale=work[0].ticket; mutable_enum_model::dispose(cancelled); assert(!mutable_enum_model::complete(cancelled,stale,200,"1")); print("CANCEL STALE");
}}
''')
native = OUT / "conformance"
run([ROOT / "scripts/goose", "build", "--debug", "-o", native, probe], check=True)
native_output = run([native], capture_output=True, check=True).stdout
(OUT / "native.txt").write_text(native_output)
assert native_output.strip().splitlines() == ["IMMEDIATE WARM", "LOOP COLD", "ECHO WARM", "APP WARM", "APP COLD", "INVALID ORDINALS", "CANCEL STALE"], native_output
run([WASM / "bin/goosew", probe, "--stdlib", WASM / "stdlib-web", "-O2", "--wasm-max-pages", "256", "-o", OUT / "conformance.wasm"], check=True)
result = run(["node", str(ROOT / "tests/async_mutable_enum.mjs")], env={**os.environ, "GANDR_ASYNC_MUTABLE_ENUM_OUT": str(OUT)}, capture_output=True)
(OUT / "wasm-parity.log").write_text(result.stdout + result.stderr)
assert result.returncode == 0, result.stdout + result.stderr
print("PASS mutable enum native/Wasm, nominal and ordinal guards")

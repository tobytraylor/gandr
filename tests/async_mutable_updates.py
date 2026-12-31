#!/usr/bin/env python3
"""B004 proof for i64 -= and bool/string record replacement across awaits."""
from pathlib import Path
import hashlib, json, os, re, shutil, subprocess, tempfile

ROOT = Path(__file__).resolve().parents[1]
OUT = Path(os.environ.get("GANDR_ASYNC_MUTABLE_UPDATES_OUT", ROOT / "build/async-mutable-updates"))
SOURCE = ROOT / "examples/async_records/MutableUpdates.gsx"
SUPPORT = ROOT / "examples/async/capabilities.goose"
TOOL = ROOT / ".tools/goose-to-wasm-v2026.6-10-linux-x64"
OUT.mkdir(parents=True, exist_ok=True)

def snap(root):
    return {str(p.relative_to(root)): hashlib.sha256(p.read_bytes()).hexdigest()
            for p in root.rglob("*") if p.is_file()}

def compile_source(src, namespace, dest, diagnostics=False):
    cmd = [str(ROOT / "scripts/gsxc"), str(src), "--async", "--support", str(SUPPORT),
           "--namespace", namespace, "--out", str(dest)]
    if diagnostics: cmd += ["--diagnostics", "json"]
    return subprocess.run(cmd, cwd=ROOT, text=True, capture_output=True)

result = compile_source(SOURCE, "mutable_updates_model", OUT / "generated")
assert result.returncode == 0, result.stdout + result.stderr
manifest = json.loads((OUT / "generated/manifest.json").read_text())
assert manifest["profile"] == "scalar-async" and manifest["root"] == "App"
declared = re.findall(r"(?m)^(?:extern )?async fn ([A-Za-z_][A-Za-z0-9_]*)\s*\(", SOURCE.read_text())
assert declared == ["fetchNumber", "loadProfile", "App", "Scalar", "ScalarImplicit", "LoopSubtract", "loadBool", "loadLabel", "BoolMutation", "TextMutation", "Immediate", "DivideModulo", "DivideInvalid"], declared
ids = {name: index for index, name in enumerate(declared)}
generated = OUT / "generated/mutable_updates_model.goose"
text = generated.read_text()
for name in ("App", "Scalar", "ScalarImplicit", "LoopSubtract", "BoolMutation", "TextMutation", "Immediate"):
    assert re.search(rf"fn step_{ids[name]}\(m:Program&", text), name
app_step = re.search(rf"fn step_{ids['App']}\(m:Program&,slot:i64\) \{{(.*?)(?=\nfn step_|\nconst DEFAULT)", text, re.S)
assert app_step, "App step missing"
root_slots = sorted({int(x) for x in re.findall(r"m\.frames\[slot\]\.values\[(\d+)\]=__mut_", app_step.group(1))})
assert len(root_slots) == 1, root_slots
bool_step = re.search(rf"fn step_{ids['BoolMutation']}\(m:Program&,slot:i64\) \{{(.*?)(?=\nfn step_|\nconst DEFAULT)", text, re.S)
text_step = re.search(rf"fn step_{ids['TextMutation']}\(m:Program&,slot:i64\) \{{(.*?)(?=\nfn step_|\nconst DEFAULT)", text, re.S)
assert bool_step and text_step, "bool/text mutation step missing"
bool_slots = sorted({int(x) for x in re.findall(r"m\.frames\[slot\]\.values\[(\d+)\]=__mut_", bool_step.group(1))})
text_slots = sorted({int(x) for x in re.findall(r"m\.frames\[slot\]\.values\[(\d+)\]=__mut_", text_step.group(1))})
assert len(bool_slots) == 1 and len(text_slots) == 1, (bool_slots, text_slots)
dispatch = re.search(r"fn begin\(argument:i64.*?begin_function\((\d+),argument", text, re.S)
assert dispatch and int(dispatch.group(1)) == ids["App"]

before = snap(OUT / "generated")
authored_before = {path: path.read_bytes() for path in (SOURCE, SUPPORT)}
with tempfile.TemporaryDirectory(prefix="gandr-mutable-updates-negative-") as temp:
    work = Path(temp)
    cases = {
        "bool": "struct P { active:bool } async fn Bad()->i64 { var p=P { active:true }; p.active -= false; return 0; }\n",
        "string": 'struct P { label:string } async fn Bad()->i64 { var p=P { label:"x" }; p.label -= "y"; return 0; }\n',
        "immutable": "struct P { visits:i64 } async fn Bad()->i64 { let p=P { visits:1 }; p.visits -= 1; return p.visits; }\n",
        "wrong": "struct P { visits:i64 } async fn Bad()->i64 { var p=P { visits:1 }; p.visits -= false; return p.visits; }\n",
        "unawaited": "extern async fn fetchNumber(id:i64)->i64; struct P { visits:i64 } async fn Bad(id:i64)->i64 { var p=P { visits:1 }; p.visits -= fetchNumber(id); return p.visits; }\n",
        "scalar_unawaited": "extern async fn fetchNumber(id:i64)->i64; async fn Bad(id:i64)->i64 { var value=20; value -= fetchNumber(value); return value; }\n",
        "scalar_bool": "async fn Bad()->i64 { var value=true; value -= false; return 0; }\n",
        "scalar_string": 'async fn Bad()->i64 { var value="x"; value -= "y"; return 0; }\n',
        "scalar_divide_bool": "async fn Bad()->i64 { var value=true; value /= 2; return 0; }\n",
        "scalar_immutable": "async fn Bad()->i64 { let value=20; value -= 1; return value; }\n",
        "scalar_wrong": "async fn Bad()->i64 { var value=20; value -= false; return value; }\n",
    }
    cases["scalar_bool"] = '// CRLF input 🪿\r\n' + cases["scalar_bool"].replace('{ var', '{ let marker="é 🪿"; var', 1)
    diagnostics = {}
    for name, source in cases.items():
        path = work / f"{name}.gsx"; path.write_text(source)
        source_before = path.read_bytes()
        result = compile_source(path, "mutable_updates_model", OUT / "generated", True)
        assert result.returncode != 0, name
        diagnostics[name] = json.loads(result.stdout)
        assert snap(OUT / "generated") == before, name
        assert path.read_bytes() == source_before, name
    expected = {
        "bool": "record field -= requires an i64 leaf",
        "string": "record field -= requires an i64 leaf",
        "immutable": "only var locals may be reassigned",
        "wrong": "mutable record field assignment type mismatch: p.visits expects i64, received bool",
        "unawaited": "mutable record field async assignments require await",
        "scalar_unawaited": "unawaited async expressions cannot read mutable locals; snapshot the value first or use await",
        "scalar_bool": "-= supports i64 accumulators only",
        "scalar_string": "-= supports i64 accumulators only",
        "scalar_divide_bool": "/= supports i64 accumulators only",
        "scalar_immutable": "only var locals may be reassigned",
        "scalar_wrong": "mutable local assignment type mismatch: value expects i64, received bool",
    }
    for name, message in expected.items():
        assert diagnostics[name]["message"] == message, diagnostics[name]
        loc = diagnostics[name]["location"]
        assert Path(loc["file"]).resolve() == (work / f"{name}.gsx").resolve()
        line = cases[name].splitlines()[-1]
        marker = "p.active -=" if name == "bool" else "p.label -=" if name == "string" else "value /=" if name == "scalar_divide_bool" else "value -=" if name.startswith("scalar_") else "p.visits -="
        column = line.index(marker) + 1
        assert loc["line"] == len(cases[name].splitlines()) and loc["column"] == column
        assert loc["columnUnit"] == "unicode-codepoint"
        assert diagnostics[name]["excerpt"]["text"] == line
        assert diagnostics[name]["excerpt"]["caretColumn"] == column
        assert diagnostics[name]["code"] is None
    (OUT / "negative-diagnostics.json").write_text(json.dumps(diagnostics, indent=2) + "\n")

assert all(path.read_bytes() == content for path, content in authored_before.items())

package = OUT / "mutable_updates_model"
package.mkdir(exist_ok=True)
shutil.copy2(generated, package / generated.name)
shutil.copy2(OUT / "generated/async_support.goose", package / "async_support.goose")
fixture = OUT / "conformance.goose"
template = (ROOT / "tests/fixtures/async_mutable_updates.goose.in").read_text()
record_types = re.findall(r"fn valid_record_\d+\(.*?valid_record_handle\(m.payloads,handle,(\d+),", text, re.S)
assert len(record_types) == 2
replacements = {"__TASKS__": str(ROOT / "packages/runtime/tasks"), "__CHILD_TYPE__": record_types[0], "__PROFILE_TYPE__": record_types[1],
    "__APP_ID__": str(ids["App"]), "__SCALAR_ID__": str(ids["Scalar"]), "__IMPLICIT_ID__": str(ids["ScalarImplicit"]), "__LOOP_ID__": str(ids["LoopSubtract"]), "__DIVIDE_ID__": str(ids["DivideModulo"]), "__DIVIDE_INVALID_ID__": str(ids["DivideInvalid"]),
    "__BOOL_ID__": str(ids["BoolMutation"]), "__TEXT_ID__": str(ids["TextMutation"]), "__IMMEDIATE_ID__": str(ids["Immediate"]),
    "__APP_ROOT__": str(root_slots[0]), "__BOOL_ROOT__": str(bool_slots[0]), "__TEXT_ROOT__": str(text_slots[0])}
for marker, value in replacements.items(): template = template.replace(marker, value)
assert not re.search(r"__[A-Z_]+__", template)
fixture.write_text(template)

native = OUT / "conformance"
subprocess.run([str(ROOT / "scripts/goose"), "build", "--debug", "-o", str(native), str(fixture)], cwd=ROOT, check=True)
run = subprocess.run([str(native)], cwd=ROOT, text=True, capture_output=True)
(OUT / "native.stdout").write_text(run.stdout); (OUT / "native.stderr").write_text(run.stderr)
assert run.returncode == 0 and not run.stderr, run.stdout + run.stderr
(OUT / "native.txt").write_text(run.stdout)
subprocess.run([str(TOOL / "bin/goosew"), str(fixture), "--stdlib", str(TOOL / "stdlib-web"), "-O2", "--wasm-max-pages", "256", "-o", str(OUT / "conformance.wasm")], cwd=ROOT, check=True)
subprocess.run(["node", str(ROOT / "tests/async_mutable_updates.mjs")], cwd=ROOT, env={**os.environ, "GANDR_ASYNC_MUTABLE_UPDATES_OUT": str(OUT)}, check=True)
print("PASS mutable i64 compounds and bool/string record replacement native/Wasm")
(OUT / "qualification.json").write_text(json.dumps({"status": "passed", "native": True, "executedWasm": "O2", "browserEngineRun": False,
    "sourceSha256": {str(p.relative_to(ROOT)): hashlib.sha256(p.read_bytes()).hexdigest() for p in (SOURCE, SUPPORT, ROOT / "tests/fixtures/async_mutable_updates.goose.in", Path(__file__), ROOT / "tests/async_mutable_updates.mjs")},
    "negativeCases": len(cases), "exactSourceLocations": True, "priorOutputPreserved": True, "compilerSha256": hashlib.sha256((ROOT / "build/gsxc").read_bytes()).hexdigest(),
    "limits": ["integer compounds only", "existing bool/text replacement", "append-only bounded payload store", "no new recovery, owner or ABI contract", "no overflow guarantee"]}, indent=2) + "\n")

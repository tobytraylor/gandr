#!/usr/bin/env python3
"""B084 actionable imported-helper arguments, source locations and output preservation."""
from pathlib import Path
from html.parser import HTMLParser
import hashlib, json, os, shutil, subprocess, tempfile

ROOT = Path(__file__).resolve().parents[1]
OUT = Path(os.environ.get("GANDR_IMPORTED_HELPER_LOCATIONS_OUT", ROOT / "build/imported-helper-call-locations"))
GSXC = Path(os.environ.get("GANDR_IMPORTED_HELPER_LOCATIONS_GSXC", ROOT / "scripts/gsxc"))
OUT.mkdir(parents=True, exist_ok=True)

def run(source, destination):
    return subprocess.run([str(GSXC), str(source), "--namespace", "imported_helper_location_model",
                           "--out", str(destination), "--diagnostics", "json"],
                          cwd=ROOT, text=True, capture_output=True)

with tempfile.TemporaryDirectory(prefix="call-locations-", dir=OUT) as temp:
    project = Path(temp)
    (project / "helpers.goose").write_text("""namespace helpers;
enum Mode { cold, warm }
enum OtherMode { cold, warm }
struct Profile { value:i64 }
fn adjust(value:i64)->i64 { return value * 2; }
fn combine(value:i64, enabled:bool)->i64 { if enabled { return value * 2; } else { return value; } }
fn choose(mode:Mode)->i64 { return if mode == Mode.warm { 1 } else { 0 }; }
fn score(profile:Profile)->i64 { return profile.value; }
""")
    (project / "Child.gsx").write_text("fn Child() { return (<span>included 🦢</span>); }\n")
    valid = project / "Valid.gsx"
    valid.write_text('import helpers from "./helpers";\r\nfn App() { let title="🦢"; return (<p>{helpers::adjust(21)}</p>); }\r\n')
    valid_out = OUT / "generated"
    positive = subprocess.run([str(GSXC), str(valid), "--include", str(project / "Child.gsx"), "--namespace", "imported_helper_location_model", "--out", str(valid_out)], cwd=ROOT, text=True, capture_output=True)
    assert positive.returncode == 0, positive.stdout + positive.stderr
    # The launcher has prepared the compiler. Query the same binary directly
    # for the remaining cases instead of repeating contributor bootstraps.
    if GSXC == ROOT / "scripts/gsxc":
        GSXC = ROOT / "build/gsxc"
    package = project / project.name
    shutil.copytree(valid_out, project / "generated")
    package.mkdir()
    shutil.copy2(project / "helpers.goose", package / "helpers.goose")
    fixture = project / "native.goose"
    fixture.write_text(f'''import std; import os; import imported_helper_location_model from "./generated"; import helpers from "./{project.name}";
fn main() {{ let state=imported_helper_location_model::initial(); var html:u8[>..]=[]; imported_helper_location_model::html(html,state); assert(find(html,"42")>=0); let argv=args(); if argv.len>1 {{ assert(write_file(argv[1],html)); }} if argv.len>2 {{ assert(write_file(argv[2],to_bytes([state]))); }} print("PASS imported helper native HTML 42"); }}
''')
    native = project / "native"
    subprocess.run([str(ROOT / "scripts/goose"), "build", "--debug", "-o", str(native), str(fixture)], cwd=ROOT, check=True)
    native_run = subprocess.run([str(native), str(OUT / "initial.html"), str(OUT / "initial.bin")], cwd=ROOT, text=True, capture_output=True)
    (OUT / "native-output.log").write_text(native_run.stdout + native_run.stderr)
    assert native_run.returncode == 0, native_run.stdout + native_run.stderr
    texts=[]; html_parser=HTMLParser(); html_parser.handle_data=texts.append; html_parser.feed((OUT / "initial.html").read_text()); assert "".join(texts)=="42"
    assert "PASS imported helper native HTML 42" in native_run.stdout
    tool = ROOT / ".tools/goose-to-wasm-v2026.6-10-linux-x64"
    subprocess.run([str(tool / "bin/goosew"), str(valid_out / "client.goose"), "--stdlib", str(tool / "stdlib-web"), "-O2", "-o", str(OUT / "client.wasm")], cwd=ROOT, check=True)
    resume = project / "resume.mjs"
    resume.write_text('''import assert from "node:assert/strict"; import {readFileSync} from "node:fs"; import {createSolid} from "__BRIDGE__";
const app=await createSolid(new WebAssembly.Module(readFileSync("__WASM__")),readFileSync("__IMAGE__"),{document:{querySelector:()=>null},fetch:()=>{throw Error("resume must not fetch");}}); assert.equal(app.accepted,true); assert.equal(app.metrics.textWrites.length,0); app.dispose(); console.log("PASS imported helper O2 resume");
'''.replace("__BRIDGE__", str(ROOT / "packages/browser/solid-bridge.js")).replace("__WASM__", str(OUT / "client.wasm")).replace("__IMAGE__", str(OUT / "initial.bin")))
    resumed = subprocess.run(["node", str(resume)], cwd=ROOT, text=True, capture_output=True, check=False)
    (OUT / "wasm-resume.log").write_text(resumed.stdout + resumed.stderr)
    assert resumed.returncode == 0, resumed.stdout + resumed.stderr
    assert "PASS imported helper O2 resume" in resumed.stdout
    before = {str(p.relative_to(valid_out)): hashlib.sha256(p.read_bytes()).hexdigest()
              for p in valid_out.rglob("*") if p.is_file()}

    cases = {
        "arity": 'import helpers from "./helpers";\r\nfn App() { let title="🦢"; return (<p>{helpers::adjust()}</p>); }\r\n',
        "literal": 'import helpers from "./helpers";\r\nfn App() { let title="🦢"; return (<p>{helpers::adjust(true)}</p>); }\r\n',
        "name": 'import helpers from "./helpers";\r\nfn App() { let title="🦢"; let flag=true; return (<p>{helpers::adjust(flag)}</p>); }\r\n',
        "member": 'import helpers from "./helpers";\r\nstruct Box { value:bool }\r\nfn App() { let title="🦢"; let box=Box { value:true }; return (<p>{helpers::adjust(box.value)}</p>); }\r\n',
        "conditional": 'import helpers from "./helpers";\r\nfn App() { let title="🦢"; return (<p>{helpers::adjust(true ? true : false)}</p>); }\r\n',
        "arity-too-many": 'import helpers from "./helpers";\r\nfn App() { let title="🦢"; return (<p>{helpers::adjust(1, 2)}</p>); }\r\n',
        "combine-second": 'import helpers from "./helpers";\r\nfn App() { let title="🦢"; return (<p>{helpers::combine(21, 1)}</p>); }\r\n',
    }
    cases.update({
        "text": 'import helpers from "./helpers";\r\nfn App() { return <p>{helpers::adjust("wrong")}</p>; }\r\n',
        "enum": 'import helpers from "./helpers";\r\nfn App() { return <p>{helpers::choose(helpers::OtherMode.warm)}</p>; }\r\n',
        "record": 'import helpers from "./helpers";\r\nstruct OtherProfile { value:i64 }\r\nfn App() { let other=OtherProfile { value:21 }; return <p>{helpers::score(other)}</p>; }\r\n',
    })
    anchors = {"arity": "helpers::adjust", "literal": "true", "name": "flag", "member": "box.value", "conditional": "true ? true : false", "arity-too-many": "helpers::adjust", "combine-second": "1", "text": '"wrong"', "enum": "helpers::OtherMode.warm", "record": "other"}
    mismatch = "imported helper argument type does not match its declaration: "
    arity = "imported helper argument count does not match its declaration: "
    messages = {name: mismatch + "helpers::adjust argument 1 expects i64, received bool"
                for name in ("literal", "name", "member", "conditional")}
    messages.update({
        "arity": arity + "helpers::adjust expects 1, received 0",
        "arity-too-many": arity + "helpers::adjust expects 1, received 2",
        "combine-second": mismatch + "helpers::combine argument 2 expects bool, received i64",
        "text": mismatch + "helpers::adjust argument 1 expects i64, received string",
        "enum": mismatch + "helpers::choose argument 1 expects helpers::Mode, received helpers::OtherMode",
        "record": mismatch + "helpers::score argument 1 expects helpers::Profile, received OtherProfile",
    })
    reports = {}
    for name, text in cases.items():
        path = project / (name + ".gsx")
        path.write_bytes(text.encode())
        result = run(path, valid_out)
        assert result.returncode != 0 and not result.stderr, (name, result.stdout, result.stderr)
        record = json.loads(result.stdout)
        code = "GANDR-M024" if name.startswith("arity") else "GANDR-M023"
        assert record["code"] == code, record
        assert record["help"]["path"] == f"docs/diagnostics/{code}.md", record
        assert record["message"] == messages[name], record
        location = record["location"]
        assert location["file"] == str(path) and location["columnUnit"] == "unicode-codepoint", record
        line = text.splitlines()[location["line"] - 1]
        assert record["excerpt"] == {"text": line, "caretColumn": location["column"], "columnUnit": "unicode-codepoint"}, record
        assert location["column"] == line.rindex(anchors[name]) + 1, (name, record)
        assert {str(p.relative_to(valid_out)): hashlib.sha256(p.read_bytes()).hexdigest()
                for p in valid_out.rglob("*") if p.is_file()} == before, name
        assert path.read_bytes() == text.encode()
        reports[name] = record
    child_text='// included source\r\nfn Child() { let title="🪿"; return <p>{helpers::adjust(true)}</p>; }\r\n'
    child=project / "BadChild.gsx"; child.write_bytes(child_text.encode())
    caller_text='import helpers from "./helpers";\r\nfn App() { return <Child />; }\r\n'
    caller=project / "Caller.gsx"; caller.write_bytes(caller_text.encode())
    result=subprocess.run([str(GSXC),str(caller),"--include",str(child),"--namespace","imported_helper_location_model","--out",str(valid_out),"--diagnostics","json"],cwd=ROOT,text=True,capture_output=True)
    assert result.returncode!=0 and not result.stderr,result.stdout+result.stderr
    record=json.loads(result.stdout); expected_line=child_text.splitlines()[1]; column=expected_line.rindex("true")+1
    assert record["message"] == messages["literal"] and record["code"] == "GANDR-M023", record
    assert record["location"]=={"file":str(child),"line":2,"column":column,"columnUnit":"unicode-codepoint"},record
    assert record["excerpt"]=={"text":expected_line,"caretColumn":column,"columnUnit":"unicode-codepoint"},record
    assert child.read_bytes()==child_text.encode() and caller.read_bytes()==caller_text.encode()
    assert {str(p.relative_to(valid_out)):hashlib.sha256(p.read_bytes()).hexdigest() for p in valid_out.rglob("*") if p.is_file()}==before
    reports["included-child"]=record
    (OUT / "diagnostics.json").write_text(json.dumps(reports, indent=2) + "\n")

print("PASS imported helper call source locations and output preservation")

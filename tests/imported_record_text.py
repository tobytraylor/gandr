"""Focused guards for bounded imported-record text."""
from pathlib import Path
import subprocess
import tempfile

ROOT = Path(__file__).resolve().parents[1]

def reject(helper: str, marker: str) -> None:
    with tempfile.TemporaryDirectory(dir=ROOT / "build") as raw:
        root = Path(raw); package = root / "helpers"; package.mkdir()
        (package / "people.goose").write_text(helper)
        (root / "App.gsx").write_text('import people from "helpers"; fn App(){ signal p=people::profile(0); return <p>{p.title}</p>; }\n')
        result = subprocess.run([str(ROOT / "scripts/gsxc"), str(root / "App.gsx"), "--namespace", "record_text_negative", "--out", str(root / "out")], cwd=ROOT, text=True, capture_output=True)
        assert result.returncode != 0 and marker in result.stdout + result.stderr, result.stdout + result.stderr

reject("namespace people; struct Person { title:u8[..0], active:bool } fn profile(seed:i64)->Person { return Person{}; }\n", "capacity must be a literal")
reject("namespace people; struct Person { title:u8[16], active:bool } fn profile(seed:i64)->Person { return Person{}; }\n", "bounded u8[..N]")
reject("namespace people; struct Person { title:u8[>..], active:bool } fn profile(seed:i64)->Person { return Person{}; }\n", "bounded u8[..N]")

with tempfile.TemporaryDirectory(dir=ROOT / "build") as raw:
    root = Path(raw); package = root / "helpers"; package.mkdir()
    (package / "people.goose").write_text("namespace people; struct Person { title:u8[..16], active:bool } fn invalid()->Person { var title:u8[..16]=[0xff]; return Person { title:title, active:true }; }\n")
    (root / "App.gsx").write_text('import people from "helpers"; fn App(){ signal p=people::invalid(); return <p>{p.title}</p>; }\n')
    subprocess.run([str(ROOT / "scripts/gsxc"), str(root / "App.gsx"), "--namespace", "record_text_invalid", "--out", str(root / "out")], cwd=ROOT, check=True)
    (root / "conformance.goose").write_text('import std; import people from "./helpers"; import record_text_invalid from "./out"; fn main(){ let s=record_text_invalid::initial(); assert(record_text_invalid::valid(s)); }\n')
    subprocess.run([str(ROOT / "scripts/goose"), "build", "--debug", "-o", str(root / "conformance"), str(root / "conformance.goose")], cwd=ROOT, check=True)
    result = subprocess.run([str(root / "conformance")], cwd=ROOT, text=True, capture_output=True)
    assert result.returncode != 0, result.stdout + result.stderr
    print("PASS invalid UTF-8 result rejects before owned-text publication")

with tempfile.TemporaryDirectory(dir=ROOT / "build") as raw:
    root = Path(raw); package = root / "helpers"; package.mkdir()
    (package / "people.goose").write_text("""namespace people;
import std;
struct Person { title:u8[..16], active:bool, visits:i64 }
fn profile(seed:i64)->Person { print("helper-call\\n"); var title:u8[..16]=[]; format(title,"Ada",seed); return Person { title:title, active:true, visits:seed }; }
""")
    (root / "App.gsx").write_text('import people from "helpers"; fn App(){ signal seed=0; signal p=people::profile(seed); return <button onClick={() => seed=seed+1}>Next</button>; }\n')
    out = root / "out"
    subprocess.run([str(ROOT / "scripts/gsxc"), str(root / "App.gsx"), "--namespace", "record_text_calls", "--out", str(out)], cwd=ROOT, check=True)
    (root / "conformance.goose").write_text('import std; import people from "./helpers"; import record_text_calls from "./out"; fn main(){ var s=record_text_calls::initial(); assert(record_text_calls::apply(s,0)!=0); }\n')
    subprocess.run([str(ROOT / "scripts/goose"), "build", "--debug", "-o", str(root / "conformance"), str(root / "conformance.goose")], cwd=ROOT, check=True)
    calls = subprocess.check_output([str(root / "conformance")], cwd=ROOT, text=True)
    assert calls.splitlines().count("helper-call") == 2, calls
    print("PASS imported result adapter invokes helper once per evaluation")
print("PASS bounded imported text shape guards")

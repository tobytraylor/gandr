"""B099 proof for bounded UTF-8 fields in imported Goose record parameters."""
from pathlib import Path
import os, subprocess, tempfile

ROOT = Path(__file__).resolve().parents[1]
OUT = Path(tempfile.mkdtemp(prefix="imported-record-text-parameters-", dir=ROOT / "build"))
PROJECT = OUT / "project"
HELPERS = PROJECT / "helpers"
HELPERS.mkdir(parents=True, exist_ok=True)

# The public example is the source-backed fixture.  Keep the larger generated
# matrix below temporary so malformed/nominal negatives cannot become teaching
# examples.
CANONICAL = ROOT / "examples/modules/record-text-args/App.gsx"
CANONICAL_OUT = OUT / "canonical"
subprocess.run([str(ROOT / "scripts/gsxc"), str(CANONICAL), "--namespace", "record_text_args_model", "--out", str(CANONICAL_OUT)], cwd=ROOT, check=True)
canonical_generated = (CANONICAL_OUT / "record_text_args_model.goose").read_text()
assert "_bytes.len <= 6" in canonical_generated and ".append(__gs_arg_0_title_bytes)" in canonical_generated
canonical_package = "../../../examples/modules/record-text-args/helpers"
(CANONICAL_OUT / "conformance.goose").write_text(f"""import std;
import people from "{canonical_package}";
import record_text_args_model;
fn main() {{ var state=record_text_args_model::initial(); assert(record_text_args_model::valid(state)); var html:u8[>..]=[]; record_text_args_model::html(html,state); assert(find(html,">3<")>=0); assert(record_text_args_model::apply(state,0)!=0); html.clear(); record_text_args_model::html(html,state); assert(find(html,">7<")>=0); assert(record_text_args_model::apply(state,1)!=0); html.clear(); record_text_args_model::html(html,state); assert(find(html,">1<")>=0); print(html); }}
""")
subprocess.run([str(ROOT / "scripts/goose"), "build", "--debug", "-o", str(CANONICAL_OUT / "conformance"), str(CANONICAL_OUT / "conformance.goose")], cwd=ROOT, check=True)
(CANONICAL_OUT / "native.stdout").write_text(subprocess.check_output([str(CANONICAL_OUT / "conformance")], cwd=ROOT, text=True))
tool = ROOT / ".tools/goose-to-wasm-v2026.6-10-linux-x64"
subprocess.run([str(tool / "bin/goosew"), str(CANONICAL_OUT / "conformance.goose"), "--stdlib", str(tool / "stdlib-web"), "-O2", "--wasm-max-pages", "256", "-o", str(CANONICAL_OUT / "conformance.wasm")], cwd=ROOT, check=True)

(HELPERS / "people.goose").write_text("""namespace people;
import std;
struct Person { title: u8[..16], active: bool, visits: i64 }
fn profile(seed: i64) -> Person {
    var title: u8[..16] = [];
    if seed == 0 { title.append("Gandr"); } else { title.append("日本"); }
    return Person { title: title, active: true, visits: seed + 2 };
}
fn summarize(value: Person) -> i64 {
    print(value.title); print("\\n");
    return value.title.len + value.visits;
}
""")
(PROJECT / "App.gsx").write_text("""import people from "helpers";
fn App() {
    signal seed = 0;
    signal person = people::profile(seed);
    signal total = people::summarize(person);
    return <main><p>{total}</p><button onClick={() => seed = seed + 1}>Next</button></main>;
}
""")

subprocess.run([str(ROOT / "scripts/gsxc"), str(PROJECT / "App.gsx"), "--namespace", "imported_record_text_parameters_model", "--out", str(OUT)], cwd=ROOT, check=True)
generated = (OUT / "imported_record_text_parameters_model.goose").read_text()
assert "u8[..16] = []" in generated and "_bytes.len <= 16" in generated
assert ".append(__gs_arg_0_title_bytes)" in generated
assert "people::summarize(people::Person" in generated

package = "./" + str(HELPERS.relative_to(OUT))
(OUT / "conformance.goose").write_text(f"""import std;
import people from "{package}";
import imported_record_text_parameters_model;
fn main() {{
    var state = imported_record_text_parameters_model::initial();
    assert(imported_record_text_parameters_model::valid(state));
    assert(state.v2 == 7);
    var html:u8[>..]=[]; imported_record_text_parameters_model::html(html,state);
    assert(find(html,">7<") >= 0); print("initial:"); print(html); print("\\n");
    assert(imported_record_text_parameters_model::apply(state,0) != 0);
    assert(state.v2 == 9);
    html.clear(); imported_record_text_parameters_model::html(html,state);
    assert(find(html,">9<") >= 0); print("updated:"); print(html); print("\\n");
}}
""")
subprocess.run([str(ROOT / "scripts/goose"), "build", "--debug", "-o", str(OUT / "conformance"), str(OUT / "conformance.goose")], cwd=ROOT, check=True)
run = subprocess.run([str(OUT / "conformance")], cwd=ROOT, check=True, capture_output=True, text=True)
(OUT / "native.stdout").write_text(run.stdout)

subprocess.run([str(tool / "bin/goosew"), str(OUT / "conformance.goose"), "--stdlib", str(tool / "stdlib-web"), "-O2", "--wasm-max-pages", "256", "-o", str(OUT / "conformance.wasm")], cwd=ROOT, check=True)

OTHER_HELPERS = OUT / "other"; OTHER_HELPERS.mkdir(parents=True, exist_ok=True)
other = OTHER_HELPERS / "other.goose"
other.write_text("""namespace other;
struct Person { title: u8[..16], active: bool, visits: i64 }
fn take(value: Person) -> i64 { return value.visits; }
""")
(PROJECT / "Mismatch.gsx").write_text("""import people from "helpers";
import other from "../other";
fn App() { signal person = people::profile(0); signal value = other::take(person); return <p>{value}</p>; }
""")
bad = subprocess.run([str(ROOT / "scripts/gsxc"), str(PROJECT / "Mismatch.gsx"), "--namespace", "imported_record_text_parameters_bad", "--out", str(OUT / "bad")], cwd=ROOT, text=True, capture_output=True)
assert bad.returncode != 0 and "argument type does not match" in bad.stdout + bad.stderr, bad.stdout + bad.stderr

OVERFLOW_HELPERS = HELPERS / "overflow"; OVERFLOW_HELPERS.mkdir(parents=True, exist_ok=True)
(OVERFLOW_HELPERS / "overflow.goose").write_text("""namespace overflow;
struct Person { title: u8[..4], visits: i64 }
fn profile() -> Person { var title:u8[..4]=[]; title.append("日本語"); return Person { title:title, visits:1 }; }
""")
(PROJECT / "Overflow.gsx").write_text("""import overflow from "helpers/overflow";
fn App() { signal person = overflow::profile(); return <p>{person.visits}</p>; }
""")
overflow_out = OUT / "overflow"
subprocess.run([str(ROOT / "scripts/gsxc"), str(PROJECT / "Overflow.gsx"), "--namespace", "imported_record_text_parameters_overflow", "--out", str(overflow_out)], cwd=ROOT, check=True)
(overflow_out / "main.goose").write_text("""import std;
import overflow from "../project/helpers/overflow";
import imported_record_text_parameters_overflow;
fn main() { let state=imported_record_text_parameters_overflow::initial(); assert(imported_record_text_parameters_overflow::valid(state)); }
""")
subprocess.run([str(ROOT / "scripts/goose"), "build", "--debug", "-o", str(overflow_out / "main"), str(overflow_out / "main.goose")], cwd=ROOT, check=True)
failed = subprocess.run([str(overflow_out / "main")], cwd=ROOT, capture_output=True, text=True)
assert failed.returncode != 0, failed.stdout + failed.stderr

(HELPERS / "bad.goose").write_text("""namespace bad;
struct Person { title: u8[..16], visits: i64 }
fn profile() -> Person { var title:u8[..16]=[0xff]; return Person { title:title, visits:1 }; }
""")
(PROJECT / "Bad.gsx").write_text("""import bad from "helpers";
fn App() { signal person = bad::profile(); return <p>{person.visits}</p>; }
""")
bad_out = OUT / "bad-text"
subprocess.run([str(ROOT / "scripts/gsxc"), str(PROJECT / "Bad.gsx"), "--namespace", "imported_record_text_parameters_bad_text", "--out", str(bad_out)], cwd=ROOT, check=True)
(bad_out / "main.goose").write_text("""import std;
import bad from "../project/helpers";
import imported_record_text_parameters_bad_text;
fn main() { let state=imported_record_text_parameters_bad_text::initial(); assert(imported_record_text_parameters_bad_text::valid(state)); }
""")
subprocess.run([str(ROOT / "scripts/goose"), "build", "--debug", "-o", str(bad_out / "main"), str(bad_out / "main.goose")], cwd=ROOT, check=True)
invalid = subprocess.run([str(bad_out / "main")], cwd=ROOT, capture_output=True, text=True)
assert invalid.returncode != 0, invalid.stdout + invalid.stderr

# A temporary copy changes the canonical empty-text button to a seven-byte
# value. Instrument only this temporary copy to prove the
# generated capacity guard runs before the helper body.
guard = OUT / "guard"; guard_project = guard / "project"; guard_helpers = guard_project / "helpers"
guard_helpers.mkdir(parents=True, exist_ok=True)
guard_helper = (ROOT / "examples/modules/record-text-args/helpers/people.goose").read_text()
guard_helper = guard_helper.replace("return value.title.len + value.visits;", 'print("summarize-call\\n"); return value.title.len + value.visits;')
(guard_helpers / "people.goose").write_text(guard_helper)
guard_source = (ROOT / "examples/modules/record-text-args/App.gsx").read_text().replace('draft.title = ""', 'draft.title = "日本a"')
(guard_project / "App.gsx").write_text(guard_source)
subprocess.run([str(ROOT / "scripts/gsxc"), str(guard_project / "App.gsx"), "--namespace", "imported_record_text_parameters_guard", "--out", str(guard)], cwd=ROOT, check=True)
(guard / "main.goose").write_text("""import std;
import people from "./project/helpers";
import imported_record_text_parameters_guard;
fn main() { var state=imported_record_text_parameters_guard::initial(); assert(imported_record_text_parameters_guard::apply(state,0)!=0); print("after-exact\\n"); assert(imported_record_text_parameters_guard::apply(state,1)!=0); print("after-over\\n"); }
""")
subprocess.run([str(ROOT / "scripts/goose"), "build", "--debug", "-o", str(guard / "main"), str(guard / "main.goose")], cwd=ROOT, check=True)
guard_run = subprocess.run([str(guard / "main")], cwd=ROOT, capture_output=True, text=True)
assert guard_run.returncode != 0
assert guard_run.stdout.count("summarize-call") == 2, guard_run.stdout
assert "after-exact" in guard_run.stdout and "after-over" not in guard_run.stdout
(guard / "native.stdout").write_text(guard_run.stdout)
subprocess.run([str(tool / "bin/goosew"), str(guard / "main.goose"), "--stdlib", str(tool / "stdlib-web"), "-O2", "--wasm-max-pages", "256", "-o", str(guard / "main.wasm")], cwd=ROOT, check=True)
subprocess.run(["node", str(ROOT / "tests/imported_record_text_parameters.mjs")], cwd=ROOT,
               env={**os.environ, "GANDR_IMPORTED_RECORD_TEXT_OUT": str(OUT)}, check=True)
print("PASS imported text-bearing record parameters: native/Wasm copy, Unicode, cap guard, and nominal mismatch")

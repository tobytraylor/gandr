"""Focused direct proof of the generated nested record codec helpers."""
from pathlib import Path
import subprocess

root = Path(__file__).resolve().parents[1]
out = root / "build" / "nested-async-codec"
out.mkdir(parents=True, exist_ok=True)
support = root / "examples" / "async_records" / "NestedSupport.goose"
source = root / "examples" / "async_records" / "NestedFunctions.gsx"
subprocess.run([
    str(root / "scripts" / "gsxc"), str(source), "--async", "--support", str(support),
    "--support-namespace", "nested_support", "--out", str(out),
], cwd=root, check=True)

(out / "codec.goose").write_text("""import std;
import async_tasks from \"../../packages/runtime/tasks\";
import async_tasks.async_values;
import solid_model;
namespace av=async_values;

fn main() {
    var m=solid_model::empty();
    var body:u8[>..]=\"7\\n11:nested 🪿\\ntrue\\n\";
    var r=av::Reader{};
    let value,ok=solid_model::decode_record_1(m,r,body);
    assert(ok && r.ok && r.at==body.len && solid_model::valid_record_1(m,value));
    var encoded:u8[>..]=[];
    assert(solid_model::encode_record_1(encoded,m,value));
    assert(encoded==body);
    m.payloads.objects[value-1].typ=100;
    assert(!solid_model::valid_record_1(m,value));
    var malformed:u8[>..]=\"7\\n11:nested 🪿\\n\";
    var before=m.payloads.count;
    var bad_reader=av::Reader{};
    let bad,bad_ok=solid_model::decode_record_1(m,bad_reader,malformed);
    assert(!bad_ok && !bad_reader.ok);
    // The generated record helper is a low-level decoder: the caller-owned
    // decode_payload transaction is the rollback boundary.  This direct
    // helper intentionally does not claim rollback on its own.
    assert(m.payloads.count>before);
    print(\"PASS direct nested codec roundtrip with owned UTF-8\");
}
""")
subprocess.run([
    str(root / "scripts" / "goose"), "build", "--debug", "-o", str(out / "codec"),
    str(out / "codec.goose"),
], cwd=root, check=True)
run = subprocess.run([str(out / "codec")], cwd=root, text=True, capture_output=True, check=True)
assert "PASS direct nested codec roundtrip" in run.stdout
tool = root / ".tools" / "goose-to-wasm-v2026.6-10-linux-x64"
subprocess.run([
    str(tool / "bin" / "goosew"), str(out / "codec.goose"),
    "--stdlib", str(tool / "stdlib-web"), "-O2", "--wasm-max-pages", "256",
    "-o", str(out / "codec.wasm"),
], cwd=root, check=True)
subprocess.run(["node", str(root / "tests" / "nested_async_codec.mjs")], cwd=root, check=True)
print(run.stdout, end="")

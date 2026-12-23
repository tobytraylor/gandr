#!/usr/bin/env python3
"""Focused native proof for the compiler's incomplete-body projection."""
from pathlib import Path
import os
import subprocess

ROOT = Path(__file__).resolve().parents[1]
OUT = ROOT / "build/b312-completion-projection"
OUT.mkdir(parents=True, exist_ok=True)
source = OUT / "projection_driver.goose"
module = os.path.relpath(ROOT / "packages/compiler", OUT)
(OUT / "helper.gsx").write_text("fn Helper() { return (<span>helper</span>); }\n")
(OUT / "helper.goose").write_text("fn helper() -> i64 { return 1; }\n")
source.write_text("""import .helper;
import os;
import completion_projection from "__MODULE__";
fn main() {
    let source = "import .helper;\\nstruct Props { title: string }\\nfn Card(title: string, cb: fn(i64, string = \\\"x)\\\")) { return <div>{title}</div>; }\\nfn App() { return <Car";
    var projected: u8[>..] = [];
    assert(completion_projection::project(source, projected));
    assert(find(projected, "import .helper;") >= 0);
    assert(find(projected, "struct Props { title: string }") >= 0);
    assert(find(projected, "fn Card(title: string, cb: fn(i64, string = \\\"x)\\\")) { return <></>; }") >= 0);
    assert(find(projected, "fn App() { return <></>; }") >= 0);
    var lexical: u8[>..] = [];
    let fake = "let text = \\\"fn Fake() { not a declaration }\\\"; // fn Comment() { nope }\\n/* fn Block() { nope } */\\nfn App() { return <Car";
    assert(completion_projection::project(fake, lexical));
    assert(find(lexical, "fn Fake() { not a declaration }") >= 0);
    assert(find(lexical, "fn Comment() { nope }") >= 0);
    assert(find(lexical, "fn Block() { nope }") >= 0);
    assert(find(lexical, "fn App() { return <></>; }") >= 0);
    var incomplete: u8[>..] = [];
    assert(!completion_projection::project("fn App(title: ", incomplete));
    let argv = args();
    if argv.len > 1 { assert(write_file(argv[1], projected)); }
    let simple = "import .helper;\\nstruct Props { title: string }\\nfn Card(title: string) { return <div>{title}</div>; }\\nfn App() { return <Car";
    var simple_projected: u8[>..] = [];
    assert(completion_projection::project(simple, simple_projected));
    if argv.len > 2 { assert(write_file(argv[2], simple_projected)); }
    print("PASS completion projection preserves declarations and recovers incomplete body");
}
""".replace("__MODULE__", module))
subprocess.run([str(ROOT / "scripts/goose"), "build", "--debug", "--stdlib",
                str(ROOT / ".tools/goose-v2026.6-linux-x64/stdlib"), "-o", str(OUT / "driver"),
                str(source)], cwd=ROOT, check=True)
projected = OUT / "projected.gsx"
simple_projected = OUT / "simple-projected.gsx"
subprocess.run([str(OUT / "driver"), str(projected), str(simple_projected)], cwd=ROOT, check=True)
compiled = OUT / "compiled"
result = subprocess.run([str(ROOT / "scripts/gsxc"), str(simple_projected), "--root", "App",
                         "--namespace", "completion_projection_fixture", "--out", str(compiled)],
                        cwd=ROOT, text=True, capture_output=True)
assert result.returncode == 0, result.stdout + result.stderr

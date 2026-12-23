from pathlib import Path
import subprocess, tempfile

ROOT = Path(__file__).resolve().parents[1]
OUT = ROOT / "build/flush-value"
subprocess.run([str(ROOT / "scripts/gsxc"), str(ROOT / "examples/reactivity/FlushValue.gsx"), "--out", str(OUT), "--root", "App", "--namespace", "flush_value"], cwd=ROOT, check=True)
package = OUT / "flush_value"
package.mkdir(exist_ok=True)
(package / "flush_value.goose").write_text((OUT / "flush_value.goose").read_text())
probe = OUT / "native.goose"
probe.write_text('''import std;
import os;
import flush_value from "./flush_value";
fn main() {
    let argv = args();
    var image: flush_value::State[1] = [flush_value::initial()];
    assert(write_file(argv[1], to_bytes(image)));
    var s = image[0];
    let dirty = flush_value::apply(s, 0);
    print(dirty, " ", s.v0, " ", s.v1, " ", s.v2);
    assert(s.v0 == 4 && s.v1 == 0 && s.v2 == 4 && s.v3 == 4 && s.v7 == 1 && s.v8 == 0);
    assert(flush_value::view(s.v4) == "π 🪿" && flush_value::view(s.v5) == "old" && flush_value::view(s.v6) == "π 🪿");
    print("PASS return-valued flush native");
}
''')
native = OUT / "native"
subprocess.run([str(ROOT / "scripts/goose"), "build", "--debug", "-o", str(native), str(probe)], cwd=ROOT, check=True)
subprocess.run([str(native), str(OUT / "state.bin")], cwd=ROOT, check=True)
tool = ROOT / ".tools/goose-to-wasm-v2026.6-10-linux-x64"
client = OUT / "client.goose"
subprocess.run([str(tool / "bin/goosew"), str(client), "--stdlib", str(tool / "stdlib-web"), "-O2", "-o", str(OUT / "app.wasm")], cwd=ROOT, check=True)
subprocess.run(["node", str(ROOT / "tests/flush_value.mjs")], cwd=ROOT, check=True)

with tempfile.TemporaryDirectory(prefix="gandr-flush-value-reject-") as d:
    def reject(text, fragment, *options):
        source = Path(d) / ("Bad" + str(len(list(Path(d).glob("Bad*.gsx"))) + 1) + ".gsx")
        source.write_text(text)
        rejected = subprocess.run([str(ROOT / "scripts/gsxc"), str(source), "--out", str(Path(d) / "out"), *options], cwd=ROOT, capture_output=True, text=True)
        assert rejected.returncode == 1 and fragment in rejected.stderr, rejected.stderr
    reject("fn App() { signal count = 0; signal seen = 0; return (<button onClick={() => { seen = flush() { count = 1; }; }}>Go</button>); }\n", "final expression")
    reject("fn App() { signal count = 0; signal seen = 0; return (<button onClick={() => { seen = flush() { count = 1; latest(count); }; }}>Go</button>); }\n", "synchronous profile", "--collections", "--support", str(ROOT / "packages/runtime/collections/collections_runtime.goose"))
    reject("struct Pair { left: i64 } fn App() { signal pair = Pair { left: 0 }; signal seen = 0; return (<button onClick={() => { pair = flush() { seen }; }}>Go</button>); }\n", "scalar or owned UTF-8")

    reject("fn App() { signal seen = 0; return <button onClick={() => { seen = flush() { true }; }}>Go</button>; }\n", "result type does not match")
    reject("fn App() { signal count = 0; signal seen = 0; return <button onClick={() => { seen = flush() { count }; }}>Go</button>; }\n", "synchronous profile", "--actions", "--functions", str(ROOT / "examples/actions/Functions.gsx"), "--server-functions", str(ROOT / "examples/actions/Server.gsx"), "--support", str(ROOT / "examples/actions/Backend.goose"))

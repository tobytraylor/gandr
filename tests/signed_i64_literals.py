#!/usr/bin/env python3
"""B005 signed-i64 literal boundary proof."""
from pathlib import Path
from html.parser import HTMLParser
import hashlib, json, os, shutil, subprocess

ROOT = Path(__file__).resolve().parents[1]
OUT = Path(os.environ.get("GANDR_SIGNED_I64_OUT", ROOT / "build/signed-i64-literals"))
WASM = ROOT / ".tools/goose-to-wasm-v2026.6-10-linux-x64"
SOURCE = ROOT / "examples/literals/IntegerLimits.gsx"
FUNCTIONS = ROOT / "examples/literals/Functions.gsx"
OUT.mkdir(parents=True, exist_ok=True)

def run(command, **kwargs):
    return subprocess.run([str(x) for x in command], cwd=ROOT, text=True, **kwargs)

def compile_source(source, namespace, destination, *flags, diagnostics=False):
    command = [ROOT / "scripts/gsxc", source, "--namespace", namespace, "--out", destination, *flags]
    if diagnostics: command += ["--diagnostics", "json"]
    return run(command, capture_output=True)

def snapshot(root):
    return {str(p.relative_to(root)): hashlib.sha256(p.read_bytes()).hexdigest()
            for p in root.rglob("*") if p.is_file()}

class RenderedIntegers(HTMLParser):
    def __init__(self):
        super().__init__(); self.current = None; self.values = {}
    def handle_starttag(self, tag, attrs):
        if tag == "p":
            self.current = dict(attrs).get("id")
            if self.current: self.values[self.current] = ""
    def handle_data(self, data):
        if self.current: self.values[self.current] += data
    def handle_endtag(self, tag):
        if tag == "p": self.current = None


def default_proof():
    folder = OUT / "default"
    result = compile_source(SOURCE, "signed_i64_model", folder)
    assert result.returncode == 0, result.stdout + result.stderr
    manifest = json.loads((folder / "manifest.json").read_text())
    assert manifest["root"] == "App"
    model = folder / "signed_i64_model.goose"
    package = folder / "model"; package.mkdir(exist_ok=True)
    shutil.copy2(model, package / model.name)
    probe = folder / "probe.goose"
    probe.write_text('''import std;
import signed_i64_model from "./model";
fn main() { var s=signed_i64_model::initial(); assert(signed_i64_model::valid(s)); var html:u8[>..]=[]; signed_i64_model::html(html,s); print(html); }
''')
    binary = folder / "probe"
    run([ROOT / "scripts/goose", "build", "--debug", "-o", binary, probe], check=True)
    native = run([binary], capture_output=True, check=True).stdout
    (folder / "native.txt").write_text(native)
    rendered = RenderedIntegers(); rendered.feed(native)
    assert rendered.values == {"max": "9223372036854775807", "min": "-9223372036854775808", "zero": "0", "sum": "9223372036854775807"}, rendered.values
    run([WASM / "bin/goosew", probe, "--stdlib", WASM / "stdlib-web", "-O2", "--wasm-max-pages", "256", "-o", folder / "probe.wasm"], check=True)

def async_proof():
    folder = OUT / "async"; folder.mkdir(parents=True, exist_ok=True)
    source = folder / "AsyncMinimum.gsx"
    source.write_text(FUNCTIONS.read_text() + '\nasync fn App(id:i64)->i64 { return minimumValue(id); }\n')
    result = compile_source(source, "signed_i64_async", folder / "generated", "--async", "--support", ROOT / "examples/async/capabilities.goose")
    assert result.returncode == 0, result.stdout + result.stderr
    model = folder / "generated/signed_i64_async.goose"
    package = folder / "model"; package.mkdir(exist_ok=True); shutil.copy2(model, package / model.name)
    generated_text = model.read_text()
    assert "fn begin(argument:i64" in generated_text and "begin_function(1,argument" in generated_text
    probe = folder / "probe.goose"
    probe.write_text(f'''import std;
import signed_i64_async from "./model";
import async_tasks from "{ROOT / 'packages/runtime/tasks'}";
namespace q=async_tasks;
fn main() {{ var m=signed_i64_async::begin(0); assert(m.outcome.status==q::SUCCEEDED&&m.outcome.value==-9223372036854775808); print(m.outcome.value); }}
''')
    binary = folder / "probe"
    run([ROOT / "scripts/goose", "build", "--debug", "-o", binary, probe], check=True)
    native = run([binary], capture_output=True, check=True).stdout
    (folder / "native.txt").write_text(native)
    assert native.strip() == "-9223372036854775808", native
    run([WASM / "bin/goosew", probe, "--stdlib", WASM / "stdlib-web", "-O2", "--wasm-max-pages", "256", "-o", folder / "probe.wasm"], check=True)


def negative_proof():
    folder = OUT / "negative"; folder.mkdir(parents=True, exist_ok=True)
    cases = {
        "below-min": "fn App(){ return <p>{-9223372036854775809}</p>; }\n",
        "above-max": "fn App(){ return <p>{9223372036854775808}</p>; }\n",
        "oversized": "fn App(){ return <p>{999999999999999999999999999999999999999999999999999999999}</p>; }\n",
    }
    reports = {}
    for name, text in cases.items():
        source = folder / (name + ".gsx"); source.write_text(text)
        output = OUT / "default"
        before_source, before_output = source.read_bytes(), snapshot(output)
        result = compile_source(source, "signed_i64_model", output, diagnostics=True)
        assert result.returncode != 0, name
        diagnostic = json.loads(result.stdout)
        assert diagnostic["message"] in {"integer literal exceeds i64 range", "async integer literal exceeds i64 range"}, diagnostic
        assert diagnostic["location"]["file"] == str(source.resolve()), diagnostic
        assert diagnostic["location"]["line"] == 1, diagnostic
        assert diagnostic["location"]["column"] == text.index("{", text.index("<p>")) + 2, diagnostic
        assert diagnostic["location"]["columnUnit"] == "unicode-codepoint"
        assert diagnostic["excerpt"]["text"] == text.rstrip("\n")
        assert source.read_bytes() == before_source and snapshot(output) == before_output
        reports[name] = diagnostic
    async_source = folder / "async-below-min.gsx"
    async_source.write_text("async fn App(id:i64)->i64 { return -9223372036854775809; }\n")
    async_out = OUT / "async/generated"
    async_before = async_source.read_bytes()
    before = snapshot(async_out)
    result = compile_source(async_source, "signed_i64_async", async_out, "--async", "--support", ROOT / "examples/async/capabilities.goose", diagnostics=True)
    assert result.returncode != 0
    diagnostic = json.loads(result.stdout)
    assert diagnostic["message"] == "async integer literal exceeds i64 range"
    assert diagnostic["location"]["line"] == 1 and diagnostic["location"]["columnUnit"] == "unicode-codepoint"
    assert snapshot(async_out) == before and async_source.read_bytes() == async_before
    reports["async-below-min"] = diagnostic
    fallback_source = folder / "fallback-below-min.gsx"
    fallback_source.write_text((ROOT / "examples/async/StaticLoadingProps.gsx").read_text().replace('count={-3}', 'count={-9223372036854775809}'))
    fallback_out = OUT / "loading"
    fallback_before = fallback_source.read_bytes()
    before = snapshot(fallback_out)
    fallback_support = folder / "negative-support.goose"
    fallback_support.write_text((ROOT / "examples/async/signal-capabilities.goose").read_text().replace("namespace async_signal_model_support;", "namespace signed_negative_support;", 1))
    result = compile_source(fallback_source, "signed_loading_model", fallback_out, "--async-view", "--functions", ROOT / "examples/async/Parallel.gsx", "--support", fallback_support, "--support-namespace", "signed_negative_support", diagnostics=True)
    assert result.returncode != 0
    diagnostic = json.loads(result.stdout)
    assert diagnostic["message"] == "Loading fallback integer prop exceeds the i64 range"
    assert diagnostic["location"]["line"] > 0 and diagnostic["location"]["columnUnit"] == "unicode-codepoint"
    assert snapshot(fallback_out) == before and fallback_source.read_bytes() == fallback_before
    reports["fallback-below-min"] = diagnostic
    (folder / "diagnostics.json").write_text(json.dumps(reports, indent=2) + "\n")

def loading_proof():
    loading_out = OUT / "loading"; loading_out.mkdir(parents=True, exist_ok=True)
    source = loading_out / "IntegerLoading.gsx"
    source.write_text((ROOT / "examples/async/StaticLoadingProps.gsx").read_text().replace('count={-3}', 'count={-9223372036854775808}'))
    support = loading_out / "capabilities.goose"
    support.write_text((ROOT / "examples/async/signal-capabilities.goose").read_text().replace("namespace async_signal_model_support;", "namespace signed_loading_support;", 1))
    result = run([ROOT / "scripts/gsxc", source, "--async-view", "--functions", ROOT / "examples/async/Parallel.gsx", "--support", support, "--support-namespace", "signed_loading_support", "--namespace", "signed_loading_model", "--out", loading_out], capture_output=True)
    assert result.returncode == 0, result.stdout + result.stderr
    manifest = json.loads((loading_out / "manifest.json").read_text())
    event = next(item["id"] for item in manifest["events"] if "true" in " ".join(i.get("code", "") for i in item.get("instructions", [])))
    probe = loading_out / "probe.goose"
    probe.write_text(f'''import std;
import signed_loading_model;
import signed_loading_model_owner;
import async_tasks from "{ROOT / 'packages/runtime/tasks'}";
namespace model=signed_loading_model; namespace owner=signed_loading_model_owner; namespace q=async_tasks;
fn drain(m:owner::Owner&,out:q::Work[>..]&) {{ out.clear(); loop {{ let w,ok=owner::take_work(m); if !ok {{ break; }} out.push(w); }} }}
fn main() {{ var m=owner::begin(); var work:q::Work[>..]=[]; drain(m,work); assert(model::valid(m.published)); assert(work.len==0); var html:u8[>..]=[]; model::html(html,m.published); assert(find(html,"-9223372036854775808")<0); assert(owner::stage(m,{event})!=0); owner::flush(m); drain(m,work); assert(work.len==2); html.clear(); model::html(html,m.published); assert(find(html,"-9223372036854775808")>=0); print(html); }}
''')
    native = loading_out / "native"
    run([ROOT / "scripts/goose", "build", "--debug", "-o", native, probe], check=True)
    native_output = run([native], capture_output=True, check=True).stdout
    (loading_out / "native.txt").write_text(native_output)
    assert "-9223372036854775808" in native_output
    run([WASM / "bin/goosew", probe, "--stdlib", WASM / "stdlib-web", "-O2", "--wasm-max-pages", "256", "-o", loading_out / "probe.wasm"], check=True)

def emission_controls():
    folder = OUT / "controls"; folder.mkdir(exist_ok=True)
    ordinary = folder / "Ordinary.gsx"
    ordinary.write_text("fn App(){ return <p>{-3}</p>; }\n")
    result = compile_source(ordinary, "ordinary_negative", folder / "default")
    assert result.returncode == 0, result.stdout + result.stderr
    metadata = json.loads((folder / "default/manifest.json").read_text())
    assert metadata["bindings"][0]["code"] == "(-(3))", metadata["bindings"]
    ordinary.write_text("async fn App(id:i64)->i64 { return -3; }\n")
    result = compile_source(ordinary, "ordinary_async", folder / "async", "--async", "--support", ROOT / "examples/async/capabilities.goose")
    assert result.returncode == 0, result.stdout + result.stderr
    assert "]=-(m.frames[slot].values[" in (folder / "async/ordinary_async.goose").read_text()
    leading = folder / "LeadingMinimum.gsx"
    leading.write_text(SOURCE.read_text().replace("{-9223372036854775808}", "{-0009223372036854775808}"))
    result = compile_source(leading, "leading_minimum", folder / "leading")
    assert result.returncode == 0, result.stdout + result.stderr
    baseline = json.loads((OUT / "default/manifest.json").read_text())
    current = json.loads((folder / "leading/manifest.json").read_text())
    assert current["bindings"] == baseline["bindings"]


if os.environ.get("GANDR_PREPARE_ONLY") == "1":
    # Preparation still performs the compiler and negative diagnostics; the
    # full Loading/native/Wasm run is reserved for the release owner's GO.
    default_proof(); async_proof(); loading_proof(); negative_proof(); emission_controls()
else:
    default_proof(); async_proof(); loading_proof(); negative_proof(); emission_controls()
    result = subprocess.run(["node", str(ROOT / "tests/signed_i64_literals.mjs")], cwd=ROOT,
                            env={**os.environ, "GANDR_SIGNED_I64_OUT": str(OUT)},
                            text=True, capture_output=True)
    (OUT / "wasm-parity.log").write_text(result.stdout + result.stderr)
    assert result.returncode == 0, result.stdout + result.stderr

(OUT / "qualification.json").write_text(json.dumps({
    "passed": os.environ.get("GANDR_PREPARE_ONLY") != "1",
    "defaultNativeO2Wasm": os.environ.get("GANDR_PREPARE_ONLY") != "1",
    "asyncMinimumNativeO2Wasm": os.environ.get("GANDR_PREPARE_ONLY") != "1",
    "loadingLiteralProps": os.environ.get("GANDR_PREPARE_ONLY") != "1",
    "negativeSourceAndOutputPreservation": True,
    "browserClaim": False,
}, indent=2) + "\n")
print("PASS signed i64 default/async/Loading boundary proof" if os.environ.get("GANDR_PREPARE_ONLY") != "1" else "Prepared signed i64 native/codegen checks; Wasm execution pending")

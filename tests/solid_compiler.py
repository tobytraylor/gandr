#!/usr/bin/env python3
"""Language rejection checks plus an independently named native/Wasm fixture."""
from pathlib import Path
import json
import subprocess

ROOT = Path(__file__).resolve().parents[1]
COMPILER = ROOT / 'scripts/gsxc'
DIAGNOSTICS = ROOT / 'build/compiler-diagnostics'
DIAGNOSTICS.mkdir(parents=True, exist_ok=True)

checks = []
def check(name):
    checks.append(name)
    print('PASS', name, flush=True)

def rejected(name, source, fragment):
    path = DIAGNOSTICS / f'case-{len(checks)}.gsx'
    path.write_text(source)
    result = subprocess.run([str(COMPILER), str(path), '--out', str(DIAGNOSTICS / 'output')], capture_output=True, text=True)
    assert result.returncode == 1, (name, result.returncode, result.stderr)
    assert fragment in result.stderr, (name, result.stderr)
    check(name)

rejected('iframe loading rejects invalid literal', 'fn App() { return (<iframe src="/solid" loading="soon" />); }', 'loading requires')
rejected('iframe loading rejects invalid conditional branch', 'fn App() { signal show = false; return (<iframe src="/solid" loading={show ? "eager" : "soon"} />); }', 'loading requires')
rejected('iframe loading checks conditional type', 'fn App() { signal show = 1; return (<iframe src="/solid" loading={show ? "eager" : "lazy"} />); }', 'conditional requires')
rejected('iframe loading rejects boolean attribute', 'fn App() { signal show = false; return (<iframe src="/solid" loading={show} />); }', 'loading requires')
rejected('iframe loading stays iframe-only', 'fn App() { signal show = false; return (<div loading={show ? "eager" : "lazy"} />); }', 'loading requires')
rejected('unknown bare reactive name', 'fn App() { return (<p>{missing}</p>); }', 'unknown binding')
rejected('obsolete getter-call syntax has an actionable diagnostic', 'fn App() { let [n, put] = createSignal(0); return (<p>{n()}</p>); }', 'use the bare name n')
rejected('forward memo dependency', 'fn App() { let a = createMemo(() => b); let b = createMemo(() => 2); return (<p>{a}</p>); }', 'unknown binding')
rejected('signal assignment type error', 'fn App() { signal n = 0; return (<button onClick={() => n = true}>Go</button>); }', 'requires an i64')
rejected('updater parameter shadows outer getter', 'fn App() { let [n, put] = createSignal(0); return (<button onClick={() => put(n => n() + 1)}>Go</button>); }', 'not a callable getter')
rejected('memo is not a setter', 'fn App() { let a = createMemo(() => 2); return (<button onClick={() => a(3)}>Go</button>); }', 'not a signal setter')
rejected('component recursion', 'fn App() { return (<App />); }', 'recursive component')
rejected('prop expression type checked', 'fn Child(seed: i64) { return (<p>{seed}</p>); } fn App() { signal n = true; return (<Child seed={n} />); }', 'component prop type does not match its declaration')
rejected('missing component props', 'fn Child(seed: i64) { return (<p>{seed}</p>); } fn App() { return (<Child />); }', 'expects props')
rejected('non-handler input event rejected', 'fn App() { return (<input onInput={true} />); }', 'expected (')
rejected('boolean attribute type checked', 'fn App() { return (<button disabled={2}>Go</button>); }', 'requires a boolean')
rejected('duplicate binding rejected', 'fn App() { let [n, put] = createSignal(0); let n = createMemo(() => 1); return (<p>{n}</p>); }', 'duplicate binding')
rejected('mismatched markup has a source location', 'fn App() { return (<p></div>); }', '1:')
rejected('script tags are outside the supported subset', 'fn App() { return (<script>no</script>); }', 'unsupported intrinsic')
rejected('navigation rejects executable URL schemes', 'fn App() { return (<a href="javascript:alert(1)">Go</a>); }', 'href requires a static')
rejected('navigation rejects control characters in URLs', 'fn App() { return (<a href="java\\nscript:alert(1)">Go</a>); }', 'href requires a static')
rejected('navigation rejects dynamic URL bindings in the initial subset', 'fn App() { signal n = 1; return (<a href={n}>Go</a>); }', 'href requires a static')
rejected('navigation does not apply href to arbitrary elements', 'fn App() { return (<div href="/docs">Go</div>); }', 'href is supported only on a')
rejected('memo assignment rejected', 'fn App() { signal n = 0; let twice = createMemo(() => n * 2); return (<button onClick={() => twice = 4}>Go</button>); }', 'not a writable signal')
rejected('prop assignment rejected', 'fn Child(seed: i64) { return (<button onClick={() => seed++}>Go</button>); } fn App() { return (<Child seed={1} />); }', 'not a writable signal')
rejected('unknown assignment rejected', 'fn App() { return (<button onClick={() => missing = 1}>Go</button>); }', 'not a writable signal')
rejected('signal keyword preserves initializer type checks', 'fn App() { signal n: i64 = true; return (<p>{n}</p>); }', 'initializer requires i64')
rejected('string signal annotation preserves type checks', 'fn App() { signal name: i64 = "Ada"; return (<p>{name}</p>); }', 'initializer requires i64')
rejected('inferred derived signal is read-only', 'fn App() { signal n = 1; signal twice = n * 2; return (<button onClick={() => twice++}>Go</button>); }', 'not a writable signal')
rejected('unknown name inside untrack remains an error', 'fn App() { signal n = untrack(missing); return (<p>{n}</p>); }', 'unknown binding')
rejected('untrack preserves type checks', 'fn App() { signal n: i64 = untrack(true); return (<p>{n}</p>); }', 'initializer requires i64')
rejected('reactive ordinary let requires an explicit decision', 'fn App() { signal n = 1; let copied = n; return (<p>{copied}</p>); }', 'requires signal')
rejected('effect body cannot assign signals', 'fn App() { signal n = 1; effect(n) { value => n = value; } return (<p>{n}</p>); }', 'effect bodies cannot assign signals')
rejected('returned cleanup block is explicitly unsupported', 'fn App() { signal n = 1; effect(n) { value => return {}; } return (<p>{n}</p>); }', 'cleanup')
rejected('effect parameter does not escape its block', 'fn App() { signal n = 1; effect(n) { value => print(value); } return (<p>{value}</p>); }', 'unknown binding')
rejected('effect trigger rejects stored text', 'fn App() { effect("hello") { value => print(value); } return (<p>Hello</p>); }', 'effect triggers require')
rejected('latest in views rejects unimplemented async-view semantics', 'fn App() { signal n = 1; return (<p>{latest(n)}</p>); }', 'requires an event expression')
rejected('latest preserves event assignment type checks', 'fn App() { signal n = 1; return (<button onClick={() => n = latest(true)}>Go</button>); }', 'requires an i64')

source = '''fn Gauge(seed: i64) {
    signal amount: i64 = untrack(seed);
    signal absolute = amount < 0 ? -amount : amount;
    signal tripled = absolute * 3;
    return (<div><output>{tripled}</output><button onClick={() => { amount++; amount--; amount += 2; amount -= 1; amount = tripled; }}>Apply</button></div>);
}
fn App() { return (<Gauge seed={-2} />); }
'''
def build_case(folder, source, expected):
    out = ROOT / 'build' / folder
    out.mkdir(parents=True, exist_ok=True)
    path = out / 'source.gsx'
    path.write_text(source)
    subprocess.run([str(COMPILER), str(path), '--out', str(out)], check=True)
    manifest = json.loads((out / 'manifest.json').read_text())
    (out / 'fixture.goose').write_text('''import std;
import os;
import solid_model;
fn main() {
    let argv = args();
    let image: solid_model::State[1] = [solid_model::initial()];
    assert(write_file(argv[1], to_bytes(image)));
    var html: u8[>..] = [];
    solid_model::html(html, image[0]);
    assert(write_file(argv[2], html));
    var s = solid_model::initial();
    solid_model::apply(s, 0);
    var out: u8[>..] = [];
    out.append("[");
    for i in FIELD_COUNT {
        if i > 0 { out.append(","); }
        format(out, solid_model::read(s, i as i32));
    }
    out.append("]"); print(out);
}
'''.replace('FIELD_COUNT', str(len(manifest['fields']))))
    tool = ROOT / '.tools/goose-to-wasm-v2026.6-10-linux-x64'
    subprocess.run([str(ROOT / 'scripts/goose'), 'build', '--debug', '-o', str(out / 'fixture'), str(out / 'fixture.goose')], cwd=ROOT, check=True)
    native = subprocess.check_output([str(out / 'fixture'), str(out / 'state.bin'), str(out / 'view.html')], cwd=ROOT, text=True)
    assert json.loads(native) == expected, native
    (out / 'expected.json').write_text(native)
    subprocess.run([str(tool / 'bin/goosew'), str(out / 'client.goose'), '--stdlib', str(tool / 'stdlib-web'), '-O2', '-o', str(out / 'app.wasm')], cwd=ROOT, check=True)

build_case('solid-variant', source, [6, 6, 18])
check('staged writes preserve committed memo reads between assignments natively')
build_case('solid-minimal', (ROOT / 'examples/reactivity/Minimal.gsx').read_text(), [3, 6])
check('minimal signal-keyword component compiles and executes natively')
escape_source = '''fn App() {
    signal active: bool = true;
    return (<p title={active ? "<Ada & Co>" : "Off"}>{active ? "<Ada & Co>" : "Off"}<button onClick={() => active = !active}>Toggle</button></p>);
}'''
build_case('solid-escaped', escape_source, [0])
escaped = (ROOT / 'build/solid-escaped/view.html').read_text()
assert 'title="&lt;Ada &amp; Co&gt;"' in escaped and '>&lt;Ada &amp; Co&gt;</span>' in escaped
assert '<Ada & Co>' not in escaped
check('conditional string text and attributes are HTML escaped by native SSR')
build_case('signal-effects', (ROOT / 'examples/reactivity/SignalEffects.gsx').read_text(),
           [2, 1, 10, 2, 11, 0, 1, 2, 5, 10, 10, 15, 5, 1])
check('unified signals, constants and untracked seeds execute natively without SSR effects')
seed_source = '''fn Child(start: i64) {
    signal copied = untrack(start);
    signal following = start * 2;
    let fixed = untrack(start);
    let increment = 2;
    signal local = increment;
    return (<section><p>{copied} {following} {fixed} {local}</p><button onClick={() => copied++}>Copy</button><button onClick={() => local++}>Local</button></section>);
}
fn App() {
    signal start = 3;
    return (<main><button onClick={() => start++}>Parent</button><Child start={start} /></main>);
}'''
build_case('signal-seeds', seed_source, [4, 3, 8, 3, 2, 2])
check('live prop derivations follow while explicit signal and let snapshots retain initial values')
build_case('scheduling', (ROOT / 'examples/reactivity/Scheduling.gsx').read_text(), [5, 10, 0, 5, 0, 10, 1, 0])
check('committed reads, latest scalar and memo projections execute natively')
build_case('scheduling-text', '''fn App() {
    signal count = 0; signal active = false;
    return (<button onClick={() => { count = 1; active = latest(count > 0 ? "yes" : "no") == "yes"; }}>Apply</button>);
}''', [1, 1])
check('latest supports inline string expressions without introducing stored string state')
subprocess.run([str(ROOT / 'scripts/goose'), 'build', '--debug', '-o', str(ROOT / 'build/scheduling-native'), str(ROOT / 'examples/reactivity/scheduling_native.goose')], cwd=ROOT, check=True)
subprocess.run([str(ROOT / 'build/scheduling-native')], cwd=ROOT, check=True)
check('native model write queues, commit, cancellation and explicit flush obey scheduling contract')
(ROOT / 'build/compiler-diagnostics/current-checks.json').write_text(json.dumps({'checks': checks}, indent=2) + '\n')

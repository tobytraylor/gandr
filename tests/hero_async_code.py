"""Compile the exact hero memo/effect snippet in a real async owner."""
from pathlib import Path
import hashlib
import json
import subprocess

root = Path(__file__).resolve().parents[1]
out = root / 'build/hero-async-code'
out.mkdir(parents=True, exist_ok=True)
snippet = root / 'website/snippets/AsyncMemoEffect.gsx'
body = snippet.read_bytes()
source = out / 'App.gsx'
source.write_bytes(b'fn App() {\n    signal input = 17;\n'
                  b'    signal first = loadPair(input);\n'
                  b'    signal second = loadPair(input + 10);\n'
                  + body + b'\n    return <p>{total}</p>;\n}\n')
subprocess.run([str(root/'scripts/gsxc'), str(source), '--async-view',
                '--functions', 'examples/async/Parallel.gsx',
                '--support', 'examples/async/signal-capabilities.goose',
                '--support-namespace', 'async_signal_model_support',
                '--namespace', 'hero_async_model', '--out', str(out)], cwd=root, check=True)
manifest = json.loads((out/'manifest.json').read_text())
assert [(f['name'], f['kind']) for f in manifest['fields']] == [
    ('input', 'signal'), ('first', 'async'), ('second', 'async'), ('total', 'memo')]
assert len(manifest['effects']) == 1
(out/'proof.goose').write_text('''import std;
import hero_async_model;
import hero_async_model_owner;
import async_tasks from "../../packages/runtime/tasks";
namespace model = hero_async_model;
namespace owner = hero_async_model_owner;
fn main() {
    var page = owner::begin();
    var work: async_tasks::Work[>..] = [];
    loop {
        let item, ok = owner::take_work(page);
        if !ok { break; }
        if item.kind == async_tasks::START { work.push(item); }
    }
    assert(work.len == 4 && !page.has_view);
    for i in 4 {
        let item = work[3 - i];
        var response: u8[>..] = [];
        format(response, item.request.key);
        assert(owner::complete(page, item.ticket, 200, response));
    }
    assert(page.has_view && model::valid(page.published));
    assert(page.published.v3 == 180);
    print(page.published.v3);
}
''')
subprocess.run([str(root/'scripts/goose'), 'build', '--debug', '-o', str(out/'proof'), str(out/'proof.goose')], cwd=root, check=True)
result = subprocess.run([str(out/'proof')], capture_output=True, check=True)
assert result.stdout == b'180\n', result.stdout
wasm = root/'.tools/goose-to-wasm-v2026.6-10-linux-x64'
subprocess.run([str(wasm/'bin/goosew'), str(out/'client.goose'), '--stdlib', str(wasm/'stdlib-web'), '-O2',
                '--wasm-max-pages', '256', '-o', str(out/'client.wasm')], cwd=root, check=True)
(out/'proof.json').write_text(json.dumps({
    'snippet': str(snippet.relative_to(root)), 'sha256': hashlib.sha256(body).hexdigest(),
    'asyncRequests': 4, 'memo': 180, 'effects': 1,
    'nativeExecuted': True, 'wasmCompiled': True, 'wasmExecuted': False,
}, indent=2) + '\n')
print('PASS source-backed hero async memo/effect: native owner and Wasm compilation')

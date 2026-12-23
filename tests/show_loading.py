#!/usr/bin/env python3
"""Focused B005 conditional-membership proof; no complete suite."""
from pathlib import Path
import importlib.util
import subprocess

ROOT = Path(__file__).resolve().parents[1]
spec = importlib.util.spec_from_file_location('loading_builder', ROOT / 'scripts/build-loading.py')
builder = importlib.util.module_from_spec(spec)
spec.loader.exec_module(builder)
out = ROOT / 'build/show-loading'
builder.build('ShowLoading.gsx', out, 'show_loading_model', 'show_loading_support', 'show-loading', 'show-loading')
(out / 'conformance.goose').write_text((ROOT / 'tests/fixtures/loading/show.goose').read_text())
subprocess.run([str(ROOT / 'scripts/goose'), 'build', '--debug', '-o', str(out / 'conformance'), str(out / 'conformance.goose')], cwd=ROOT, check=True)
tool = ROOT / '.tools/goose-to-wasm-v2026.6-10-linux-x64'
subprocess.run([str(tool / 'bin/goosew'), str(out / 'client.goose'), '--stdlib', str(tool / 'stdlib-web'), '-O2', '--wasm-max-pages', '256', '-o', str(out / 'client.wasm')], cwd=ROOT, check=True)
native = subprocess.run([str(out / 'conformance'), str(out / 'state.bin'), str(out / 'initial.bin'), str(out / 'initial.html'), str(out / 'final.html')], cwd=ROOT, capture_output=True, text=True, check=True)
assert native.stdout == 'PASS Show membership inside Loading cancels, remounts and preserves boundary readiness\n', native.stdout
subprocess.run([str(builder.TOOL / 'bin/goosew'), str(out / 'conformance.goose'), '--stdlib', str(builder.TOOL / 'stdlib-web'), '-O2', '--wasm-max-pages', '256', '-o', str(out / 'conformance.wasm')], cwd=ROOT, check=True)
subprocess.run(['node', str(ROOT / 'tests/show_loading.mjs')], cwd=ROOT, check=True)
print('B005 Show-in-Loading native/Wasm proof passed')

# Compile the real component with an initially true selector as a second source
# variant, rather than fabricating boundary bits in a typed State.
visible_source = out / 'InitiallyVisible.gsx'
visible_source.write_text((ROOT / 'examples/async/ShowLoading.gsx').read_text().replace('signal visible = false;', 'signal visible = true;', 1))
visible_out = out / 'initially-visible'
subprocess.run([str(ROOT / 'scripts/gsxc'), str(visible_source), '--async-view',
                '--functions', str(ROOT / 'examples/async/Parallel.gsx'), '--support', str(out / 'capabilities.input.goose'),
                '--support-namespace', 'show_loading_support', '--namespace', 'show_visible_model', '--out', str(visible_out)], cwd=ROOT, check=True)
visible_probe = visible_out / 'visible-conformance.goose'
visible_probe.write_text("""import std; import show_visible_model; import show_visible_model_owner; import async_tasks from \"../../../packages/runtime/tasks\";
namespace model=show_visible_model; namespace owner=show_visible_model_owner; namespace q=async_tasks;
fn main() {
    var m=owner::begin(); var work:q::Work[>..]=[];
    loop { let item,ok=owner::take_work(m); if !ok {break;} if item.kind==q::START {work.push(item);} }
    assert(work.len==2); var html:u8[>..]=[]; model::html(html,m.published); assert(find(html,\"Waiting for panel\")>=0);
    for item,i in work { var body:u8[>..]=[]; format(body,item.request.key); assert(owner::complete(m,item.ticket,200,body)); html.clear(); model::html(html,m.published); if i==0 {assert(find(html,\"Waiting for panel\")>=0);} }
    assert(model::valid(m.published)); assert(find(html,\"Waiting for panel\")<0 && find(html,\"Panel result: \")>=0);
    print(\"PASS initially visible Show retains fallback until coherent completion\");
}
""")
subprocess.run([str(ROOT / 'scripts/goose'), 'build', '--debug', '-o', str(visible_out / 'visible-conformance'), str(visible_probe)], cwd=ROOT, check=True)
subprocess.run([str(visible_out / 'visible-conformance')], cwd=ROOT, check=True)

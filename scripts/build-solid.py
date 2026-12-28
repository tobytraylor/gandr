#!/usr/bin/env python3
"""Compile GSX through generated Goose into native and Wasm targets."""
from pathlib import Path
import json
import subprocess
import sys
from example_profile import capture, finish, output_path, build_test_fixtures
root = Path(__file__).resolve().parent.parent
bool_raw, bool_plan = capture(root, 'bool-callbacks')
teaching_plans = {slug: capture(root, slug) for slug in ['shipping', 'cart', 'props']}
tool = root / '.tools/goose-to-wasm-v2026.6-10-linux-x64'
out = root / 'build/solid_app'
public = root / 'build/public'
subprocess.run([str(root / 'scripts/gsxc'),
                str(root / 'examples/reactivity/Counter.gsx'), '--out', str(out)], check=True)
subprocess.run([str(tool / 'bin/goosew'), str(out / 'client.goose'), '--stdlib', str(tool / 'stdlib-web'),
                '-O2', '--wasm-max-pages', '256', '-o', str(public / 'solid.wasm')], cwd=root, check=True)
if build_test_fixtures():
    subprocess.run([str(root / 'scripts/goose'), 'build', '--debug', '-o',
                    'build/solid-fixture', 'examples/reactivity/fixture.goose'], cwd=root, check=True)

for slug, source in [('shipping', 'examples/ShippingEstimate.gsx'),
                     ('cart', 'examples/DerivedCart.gsx'),
                     ('props', 'examples/ReactiveProps.gsx'),
                     ('stores', 'StoreUpdate.gsx'),
                     ('callbacks', 'examples/Callbacks.gsx'),
                     ('flush', 'FlushScopes.gsx'),
                     ('checkbox', 'examples/Checkbox.gsx')]:
    if slug in teaching_plans:
        plan = teaching_plans[slug][1]
        example_out = output_path(root, plan, 'out')
        namespace = plan['namespace']
        entry = root / plan['entry']
        wasm = output_path(root, plan, 'publicWasm')
    else:
        example_out = root / 'build/solid_examples' / slug
        namespace = slug.replace('-', '_') + '_model'
        entry = root / 'examples/reactivity' / source
        wasm = public / f'solid-{slug}.wasm'
    subprocess.run([str(root / 'scripts/gsxc'),
                    str(entry), '--out', str(example_out), '--namespace', namespace], check=True)
    subprocess.run([str(tool / 'bin/goosew'), str(example_out / 'client.goose'), '--stdlib', str(tool / 'stdlib-web'),
                    '-O2', '--wasm-max-pages', '256', '-o', str(wasm)], cwd=root, check=True)
    count = len(json.loads((example_out / 'manifest.json').read_text())['fields'])
    fixture = f'''import std;
import os;
import {namespace};
fn main() {{
    var s = {namespace}::initial();
    let argv = args();
    for i in argv.len {{
        if i == 0 {{ continue; }}
        let event, ok = parse_int(argv[i]); assert(ok);
        {namespace}::apply(s, event as i32);
    }}
    var out: u8[>..] = [];
    out.append("[");
    for i in {count} {{
        if i > 0 {{ out.append(","); }}
        format(out, {namespace}::read(s, i as i32));
    }}
    out.append("]"); print(out);
}}
'''
    (example_out / 'fixture.goose').write_text(fixture)
    if build_test_fixtures():
        subprocess.run([str(root / 'scripts/goose'), 'build', '--debug', '-o', str(example_out / 'fixture'),
                        str(example_out / 'fixture.goose')], cwd=root, check=True)

for slug, (raw, plan) in teaching_plans.items():
    finish(root, slug, raw, plan)

# BoolCallbacks is the first profile-driven branch.  Its entry, namespace and
# generated output names come from the Goose plan; fixture generation remains
# the existing build specialization.
example_out = output_path(root, bool_plan, 'out')
namespace = bool_plan['namespace']
subprocess.run([str(root / 'scripts/gsxc'), str(root / bool_plan['entry']),
                '--out', str(example_out), '--namespace', namespace], check=True)
wasm = output_path(root, bool_plan, 'publicWasm')
subprocess.run([str(tool / 'bin/goosew'), str(example_out / 'client.goose'),
                '--stdlib', str(tool / 'stdlib-web'), '-O2', '--wasm-max-pages', '256',
                '-o', str(wasm)], cwd=root, check=True)
count = len(json.loads((example_out / 'manifest.json').read_text())['fields'])
fixture = f'''import std;
import os;
import {namespace};
fn main() {{
    var s = {namespace}::initial();
    let argv = args();
    for i in argv.len {{
        if i == 0 {{ continue; }}
        let event, ok = parse_int(argv[i]); assert(ok);
        {namespace}::apply(s, event as i32);
    }}
    var out: u8[>..] = [];
    out.append("[");
    for i in {count} {{
        if i > 0 {{ out.append(","); }}
        format(out, {namespace}::read(s, i as i32));
    }}
    out.append("]"); print(out);
}}
'''
(example_out / 'fixture.goose').write_text(fixture)
if build_test_fixtures():
    subprocess.run([str(root / 'scripts/goose'), 'build', '--debug', '-o', str(example_out / 'fixture'),
                    str(example_out / 'fixture.goose')], cwd=root, check=True)
finish(root, 'bool-callbacks', bool_raw, bool_plan)

subprocess.run([sys.executable, str(root / 'scripts/build-keyed.py')], cwd=root, check=True)

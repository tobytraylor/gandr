#!/usr/bin/env python3
"""Focused B010 nested keyed native SSR, O2 client and Chromium proof."""
from pathlib import Path
import json, os, subprocess

ROOT = Path(__file__).resolve().parents[1]
OUT = Path(os.environ.get('GANDR_NESTED_KEYED_OUT', ROOT / 'build/nested-keyed'))
OUT.mkdir(parents=True, exist_ok=True)
env = {**os.environ, 'GANDR_REPO_ROOT': str(ROOT), 'GANDR_PROJECT_ROOT': str(ROOT)}
gsxc = os.environ.get('GANDR_GSXC', str(ROOT / 'scripts/gsxc'))
source = ROOT / 'examples/reactivity/NestedKeyed.gsx'
gen = OUT / 'generated'; gen.mkdir(exist_ok=True)
subprocess.run([gsxc, str(source), '--namespace', 'nested_keyed_model', '--out', str(gen)], cwd=ROOT, env=env, check=True)
if 'GANDR_GSXC' not in os.environ:
    gsxc = str(ROOT / 'build/gsxc')
manifest = json.loads((gen / 'manifest.json').read_text())
instances = manifest.get('instances', [])
assert any(item.get('component') == 'TeamRow' for item in instances)
assert any(item.get('component') == 'MemberRow' for item in instances)
groups = manifest.get('keyed', [])
assert len(groups) >= 3
assert all('parentOwner' in item for item in groups)
assert all('sourceField' in item and 'keyField' in item for item in groups)
assert max(item['capacity'] for item in groups) == 5
# Static Children attributes must not hide a nested group from capacity discovery.
wrapped_source = OUT / 'NestedChildren.gsx'
wrapped_source.write_text('fn Frame(children: Children) { return <section>{children}</section>; }\n' + source.read_text().replace('<Members members={members} />', '<Frame children={<Members members={members} />} />'))
assert '<Frame children=' in wrapped_source.read_text()
wrapped_gen = OUT / 'children-generated'
subprocess.run([gsxc, str(wrapped_source), '--namespace', 'nested_children_model', '--out', str(wrapped_gen)], cwd=ROOT, env=env, check=True)
wrapped_manifest = json.loads((wrapped_gen / 'manifest.json').read_text())
assert len(wrapped_manifest['keyed']) >= 3
assert all(item['capacity'] == 5 for item in wrapped_manifest['keyed'])

# A deliberately heavier local row stays within the compiler's smaller
# capacity choice instead of rejecting the older two-row layout.
heavy_source = OUT / 'NestedHeavy.gsx'
heavy_source.write_text(source.read_text().replace(
    'signal count = untrack(member.id * 10);',
    'signal count = untrack(member.id * 10);\n' +
    '\n'.join(f'    signal spare{i} = untrack(member.id + {i});' for i in range(6))
))
heavy_gen = OUT / 'heavy-generated'
subprocess.run([gsxc, str(heavy_source), '--namespace', 'nested_heavy_model', '--out', str(heavy_gen)], cwd=ROOT, env=env, check=True)
heavy_manifest = json.loads((heavy_gen / 'manifest.json').read_text())
assert len(heavy_manifest['keyed']) >= 3
assert all(item['capacity'] == 2 for item in heavy_manifest['keyed'])

# A flat keyed list keeps the wider capacity when there is no nested owner
# family competing for the page budget. This is compile/manifest-only: the
# nested runtime trace above remains the behavioral proof.
flat_source = OUT / 'NestedFlat.gsx'
flat_source.write_text('''
struct Item { id: i64 }
fn itemKey(value: Item) -> i64 { return value.id; }
fn App() {
    signal items = untrack([Item { id: 1 }, Item { id: 2 }]);
    return <main><For each={items} keyed={itemKey}>{item => <span>{item.id}</span>}</For></main>;
}
''')
flat_gen = OUT / 'flat-generated'
subprocess.run([gsxc, str(flat_source), '--namespace', 'nested_flat_model', '--out', str(flat_gen)], cwd=ROOT, env=env, check=True)
flat_manifest = json.loads((flat_gen / 'manifest.json').read_text())
assert len(flat_manifest['keyed']) == 1
assert flat_manifest['keyed'][0]['capacity'] == 8

# Record-valued nested lists use the same ownership planner while validating
# the complete record before publishing. Exercise the compact mutation table
# natively and through the existing exact-stdout Wasm helper.
record_source = ROOT / 'examples/reactivity/NestedRecordLists.gsx'
record_gen = OUT / 'record-lists-generated'
subprocess.run([gsxc, str(record_source), '--namespace', 'nested_records_model', '--out', str(record_gen)], cwd=ROOT, env=env, check=True)
record_manifest = json.loads((record_gen / 'manifest.json').read_text())
record_groups = record_manifest['keyed']
assert len(record_groups) >= 2 and all(item['capacity'] == 5 for item in record_groups[:2])
root_field = record_groups[0]['sourceField']
root_events = [item['id'] for item in record_manifest['events'] if item['instance'] == 0]
assert len(root_events) >= 5
reverse_id, duplicate_id, parent_duplicate_id, clear_id, replace_id = root_events[:5]
member_event = next(item for item in record_manifest['events'] if item['instance'] != 0)
member_event_id = member_event['id']
member_field = int(member_event['instructions'][0]['field'][1:])
child_group = next(group['id'] for group in record_groups if group['parentOwner'] == 0)
record_probe = OUT / 'record-lists-probe.goose'
record_probe.write_text(f'''import std; import nested_records_model from "./record-lists-generated";
fn main() {{
    var s = nested_records_model::initial(); var q = nested_records_model::Writes {{}};
    assert(nested_records_model::valid(s));
    let before_id = s.v{root_field}.items[0].members.items[0].id;
    let old_generation = s.g{child_group}.generation[0];
    let old_count = s.v{member_field};
    assert(nested_records_model::stage(s, q, {member_event_id}, old_generation, -1, [], false, nested_records_model::commit) != 0);
    nested_records_model::commit(s, q);
    assert(s.v{member_field} == old_count + 1);
    let reverse = nested_records_model::stage(s, q, {reverse_id}, nested_records_model::commit);
    assert(reverse != 0 && q.p{root_field}.items[0].members.items[0].id == 2);
    let kept = q;
    assert(nested_records_model::stage(s, q, {duplicate_id}, nested_records_model::commit) == 0);
    assert(q == kept);
    
    assert(nested_records_model::stage(s, q, {parent_duplicate_id}, nested_records_model::commit) == 0);
    assert(q == kept);
    nested_records_model::commit(s, q);
    assert(s.v{root_field}.items[0].members.items[0].id == 2);
    assert(s.v{member_field} == old_count + 1);
    assert(nested_records_model::stage(s, q, {clear_id}, nested_records_model::commit) != 0);
    nested_records_model::commit(s, q);
    assert(s.v{root_field}.items[0].members.len == 0);
    assert(nested_records_model::stage(s, q, {replace_id}, nested_records_model::commit) != 0);
    nested_records_model::commit(s, q);
    assert(s.v{root_field}.items[0].members.len == 1 && s.v{root_field}.items[0].members.items[0].id == 3);
    assert(nested_records_model::stage(s, q, {member_event_id}, old_generation, -1, [], false, nested_records_model::commit) == 0);
    let new_generation = s.g{child_group}.generation[0]; assert(new_generation != old_generation);
    assert(nested_records_model::stage(s, q, {member_event_id}, new_generation, -1, [], false, nested_records_model::commit) != 0);
    nested_records_model::commit(s, q);
    var stale = s; stale.v{root_field}.items[0].members.items[0].active = 2; assert(!nested_records_model::valid(stale));
    stale = s; stale.v{root_field}.items[0].members.items[0].label.len = 1; stale.v{root_field}.items[0].members.items[0].label.bytes[0] = 0xff; assert(!nested_records_model::valid(stale));
    stale = s; stale.magic = 0; assert(!nested_records_model::valid(stale));
    assert(before_id == 1 && nested_records_model::valid(s));
    print("PASS record-valued nested lists reject malformed state and preserve queued edits");
}}
''')
record_native = OUT / 'record-lists-probe'
subprocess.run([str(ROOT / 'scripts/goose'), 'build', '--debug', '-o', str(record_native), str(record_probe)], cwd=ROOT, env=env, check=True)
record_stdout = OUT / 'record-lists-native.txt'
record_stdout.write_text(subprocess.run([str(record_native)], cwd=ROOT, env=env, check=True, capture_output=True, text=True).stdout)
assert record_stdout.read_text().strip() == 'PASS record-valued nested lists reject malformed state and preserve queued edits'
record_wasm = OUT / 'record-lists-probe.wasm'
subprocess.run([str(tool / 'bin/goosew'), str(record_probe), '--stdlib', str(tool / 'stdlib-web'), '-O2', '-o', str(record_wasm)], cwd=ROOT, env=env, check=True)
subprocess.run(['node', str(ROOT / 'tests/wasm_stdout_parity.mjs'), str(record_wasm), str(record_stdout)], cwd=ROOT, env=env, check=True)

# Compiler-only depth control: each row owns its next list, so this uses only
# existing local-list lowering and scalar/record prop forwarding.
deep_source_text = '''
struct Item { id: i64 }
fn itemKey(value: Item) -> i64 { return value.id; }
fn Level3(item3: Item) {
    signal items3 = untrack([Item { id: item3.id + 1 }]);
    return <For each={items3} keyed={itemKey}>{item4 => <span>{item4.id}</span>}</For>;
}
fn Level2(item2: Item) {
    signal items2 = untrack([Item { id: item2.id + 1 }]);
    return <For each={items2} keyed={itemKey}>{item3 => <Level3 item3={item3}/>}</For>;
}
fn Level1(item1: Item) {
    signal items1 = untrack([Item { id: item1.id + 1 }]);
    return <For each={items1} keyed={itemKey}>{item2 => <Level2 item2={item2}/>}</For>;
}
fn App() {
    signal roots = untrack([Item { id: 1 }]);
    return <main><For each={roots} keyed={itemKey}>{root => <Level1 item1={root}/>}</For></main>;
}
'''
deep_source = OUT / 'NestedDepth4.gsx'; deep_source.write_text(deep_source_text)
deep_gen = OUT / 'depth4-generated'
tool = ROOT / '.tools/goose-to-wasm-v2026.6-10-linux-x64'
subprocess.run([gsxc, str(deep_source), '--namespace', 'nested_depth4_model', '--out', str(deep_gen)], cwd=ROOT, env=env, check=True)
deep_manifest = json.loads((deep_gen / 'manifest.json').read_text())
assert len(deep_manifest['keyed']) == 15
def owner_depth(index):
    depth = 1; parent = deep_manifest['keyed'][index]['parentOwner']; seen = set()
    while parent >= 0:
        parent_group = parent // 8
        assert parent_group not in seen and parent_group < len(deep_manifest['keyed'])
        seen.add(parent_group); depth += 1; parent = deep_manifest['keyed'][parent_group]['parentOwner']
    return depth
assert max(owner_depth(i) for i in range(len(deep_manifest['keyed']))) == 4
subprocess.run([str(tool / 'bin/goosew'), str(deep_gen / 'client.goose'), '--stdlib', str(tool / 'stdlib-web'), '-O2', '-o', str(OUT / 'depth4.wasm')], cwd=ROOT, env=env, check=True)
deep_fixture = OUT / 'depth4-fixture.goose'
deep_fixture.write_text('''import std; import nested_depth4_model from "./depth4-generated";
fn main() { var s=nested_depth4_model::initial(); assert(nested_depth4_model::valid(s)); print("PASS nested keyed depth4 native"); }
''')
subprocess.run([str(ROOT / 'scripts/goose'), 'build', '--debug', '-o', str(OUT / 'depth4-fixture'), str(deep_fixture)], cwd=ROOT, env=env, check=True)
subprocess.run([str(OUT / 'depth4-fixture')], cwd=ROOT, env=env, check=True)
too_deep = OUT / 'NestedDepth5.gsx'
too_deep.write_text(deep_source_text.replace(
    'fn Level3(item3: Item) {',
    'fn Level4(item4: Item) {\n    signal items4 = untrack([Item { id: item4.id + 1 }]);\n    return <For each={items4} keyed={itemKey}>{item5 => <span>{item5.id}</span>}</For>;\n}\nfn Level3(item3: Item) {'
).replace(
    '<span>{item4.id}</span>', '<Level4 item4={item4}/>'
))
too_deep_gen = OUT / 'depth5-generated'; too_deep_gen.mkdir(exist_ok=True)
sentinel = too_deep_gen / 'sentinel.txt'; sentinel.write_text('preserve')
before_tree = {p.relative_to(too_deep_gen): p.read_bytes() for p in too_deep_gen.rglob('*') if p.is_file()}
failed = subprocess.run([gsxc, str(too_deep), '--namespace', 'nested_depth5_model', '--out', str(too_deep_gen), '--diagnostics', 'json'], cwd=ROOT, env=env, capture_output=True, text=True)
diagnostic = json.loads(failed.stdout)
assert failed.returncode != 0
assert diagnostic['message'] == 'nested keyed layout exceeds the bounded field or group budget'
assert diagnostic['location']['file'] == str(too_deep)
assert diagnostic['location']['line'] > 0 and diagnostic['location']['column'] > 0
after_tree = {p.relative_to(too_deep_gen): p.read_bytes() for p in too_deep_gen.rglob('*') if p.is_file()}
assert after_tree == before_tree
subprocess.run([str(tool / 'bin/goosew'), str(gen / 'client.goose'), '--stdlib', str(tool / 'stdlib-web'), '-O2', '-o', str(OUT / 'app.wasm')], cwd=ROOT, env=env, check=True)
fixture = OUT / 'fixture.goose'
fixture.write_text('''import std; import os; import nested_keyed_model from "./generated";
fn main() { var s=nested_keyed_model::initial(); assert(nested_keyed_model::valid(s)); var image:nested_keyed_model::State[1]=[s]; var html:u8[>..]=[]; nested_keyed_model::html(html,s); assert(write_file(args()[1],to_bytes(image))); assert(write_file(args()[2],html)); print("PASS nested keyed native SSR"); }
''')
native = OUT / 'fixture'
subprocess.run([str(ROOT / 'scripts/goose'), 'build', '--debug', '-o', str(native), str(fixture)], cwd=ROOT, env=env, check=True)
subprocess.run([str(native), str(OUT / 'initial.bin'), str(OUT / 'initial.html')], cwd=ROOT, env=env, check=True)
subprocess.run(['node', str(ROOT / 'tests/nested_keyed.mjs')], cwd=ROOT, env={**env, 'GANDR_NESTED_KEYED_OUT': str(OUT)}, check=True)
assert (OUT / 'initial.bin').stat().st_size > 0 and (OUT / 'initial.html').stat().st_size > 0
print('PASS nested keyed native SSR, O2 client and Chromium trace')

#!/usr/bin/env python3
"""Focused shared application-owner proof: one SSR/Wasm app, two views."""
from __future__ import annotations

import hashlib
import json
import os
import subprocess
import shutil
import sys
from pathlib import Path

ROOT = Path(os.environ.get('GANDR_REPO_ROOT', Path(__file__).resolve().parents[1])).resolve()
BASE = Path(__file__).resolve().parents[1]
SOURCE = BASE / 'examples' / 'async_app_state'
OUT = Path(os.environ.get('GANDR_SHARED_APP_STATE_OUT', ROOT / 'build/shared-app-state')).resolve()
GENERATED = OUT / 'generated'
GSXC = Path(os.environ.get('GANDR_GSXC', ROOT / 'scripts/gsxc'))
GOOSEW = Path(os.environ.get('GOOSEW_BIN', ROOT / '.tools/goose-to-wasm-v2026.6-10-linux-x64/bin/goosew'))
WASM_STDLIB = Path(os.environ.get('GOOSEW_STDLIB', ROOT / '.tools/goose-to-wasm-v2026.6-10-linux-x64/stdlib-web'))
SYNC = '--sync' in sys.argv
PREPARE_ONLY = '--prepare-only' in sys.argv


def run(command: list[str], *, env: dict[str, str] | None = None) -> None:
    subprocess.run(command, cwd=ROOT, env={**os.environ, **(env or {})}, check=True)


def field(manifest: dict, name: str, instance: int | None = None) -> str:
    matches = [item for item in manifest['fields'] if item['name'] == name]
    if instance is not None:
        matches = [item for item in matches if item['instance'] == instance]
    assert len(matches) == 1, (name, instance, matches)
    return matches[0]['field']


def event_for(manifest: dict, instance: int, *, callback: bool | None = None,
              source: str | None = None, field_name: str | None = None) -> int:
    candidates = [item for item in manifest['events'] if item['instance'] == instance]
    if callback is not None:
        candidates = [item for item in candidates if any(
            ('callback_next' in instruction.get('code', '')) == callback
            for instruction in item.get('instructions', []))]
    if source is not None:
        candidates = [item for item in candidates if any(
            source in instruction.get('code', '') for instruction in item.get('instructions', []))]
    if field_name is not None:
        candidates = [item for item in candidates if any(
            instruction.get('field') == field_name for instruction in item.get('instructions', []))]
    assert len(candidates) == 1, (instance, callback, source, candidates)
    return candidates[0]['id']


def write_probe(manifest: dict, sync: bool = False) -> Path:
    instances = {item['component']: item['id'] for item in manifest['instances']}
    root = instances['App']
    route_a = instances['RouteA']
    route_b = instances['RouteB']
    branch_b = next(item['branch'] for item in manifest['instances'] if item['component'] == 'RouteB')
    shared = field(manifest, 'shared', root)
    active = field(manifest, 'active', root)
    local_a = field(manifest, 'local', route_a)
    local_b = field(manifest, 'local', route_b)
    seeded_a = seeded_b = None
    if sync:
        seeded_a = field(manifest, 'seeded', route_a)
        seeded_b = field(manifest, 'seeded', route_b)
    switch = event_for(manifest, root, field_name=active)
    shared_a = event_for(manifest, route_a, callback=True)
    shared_b = event_for(manifest, route_b, callback=True)
    local_a_event = event_for(manifest, route_a, callback=False)
    local_b_event = event_for(manifest, route_b, callback=False)
    model = 'shared_app_state_model'
    owner = f'{model}_owner'
    out = str(OUT).replace('\\', '\\\\')
    probe = GENERATED / 'conformance.goose'
    header = f'''import std;
import os;
import {model};
import {owner};
import async_tasks from "{ROOT}/packages/runtime/tasks";
import async_tasks.component_scopes;
namespace model={model}; namespace owner={owner}; namespace q=async_tasks; namespace life=component_scopes;
'''
    write_initial = f'''    let image:model::State[1]=[m.published]; assert(write_file("{out}/state.frame", to_bytes(image)));
    var html:u8[>..]=[]; model::html(html,m.published); assert(write_file("{out}/state.html",html));
'''
    if sync:
        body = f'''{header}
fn main() {{
    var m=owner::begin(); assert(m.published.{shared}==0 && m.published.{active}==0);
{write_initial}
    var failure=model::initial(); failure.branch_generation[{branch_b}]=q::MAX; assert(model::valid(failure)); let failure_image:model::State[1]=[failure]; assert(write_file("{out}/failure.frame",to_bytes(failure_image)));
    var old=owner::child(m,{route_a}); old.generation=owner::event_generation(m,{route_a});
    assert(owner::stage_scoped(m,{local_a_event},old)!=0); assert(owner::stage_scoped(m,{local_a_event},old)!=0);
    assert(m.published.{local_a}==0 && m.published.{seeded_a}==0 && m.writes.p{local_a[1:]}==2);
    assert(owner::stage(m,{switch})!=0); assert(owner::stage_scoped(m,{shared_a},old)==0); assert(m.published.{active}==1 && m.published.{shared}==1 && m.published.{seeded_a}==0 && m.writes.mask==0);
    var fresh=owner::child(m,{route_b}); fresh.generation=owner::event_generation(m,{route_b}); assert(owner::stage_scoped(m,{shared_b},fresh)!=0); assert(m.published.{shared}==2 && m.published.{seeded_b}==1 && m.writes.mask==0);
    assert(owner::stage_scoped(m,{local_b_event},fresh)!=0); owner::flush(m); assert(m.published.{local_b}==1);
    assert(owner::stage(m,{switch})!=0); owner::flush(m); assert(m.published.{active}==0 && m.published.{shared}==2 && m.published.{local_a}==0 && m.published.{seeded_a}==2);
    var second=owner::begin(); assert(second.published.{shared}==0 && second.published.{active}==0 && m.published.{shared}==2);
    let second_handle=owner::child(second,{route_a});
    let stopped=owner::stage_scoped_with_publish(second,{shared_a},second_handle,[],false,-1) {{ dirty => owner::dispose(second); 0 }};
    assert(stopped==0 && second.closed && second.writes.mask==0);
    var failed=owner::restore(failure); let failed_image:model::State[1]=[failed.published]; let failure_bytes=to_bytes(failure_image); let failed_bytes=to_bytes(failed_image); assert(failure_bytes.len==failed_bytes.len); for i in failure_bytes.len {{ assert(failure_bytes[i]==failed_bytes[i]); }} let failed_handle=owner::child(failed,{route_a}); failed_handle.generation=owner::event_generation(failed,{route_a});
    assert(owner::stage(failed,{switch})!=0); assert(owner::flush(failed)==0 && owner::status(failed)==q::FAILED && owner::error(failed)==q::CAPACITY);
    let unchanged_image:model::State[1]=[failed.published]; let unchanged_bytes=to_bytes(unchanged_image); assert(unchanged_bytes.len==failure_bytes.len); for i in failure_bytes.len {{ assert(unchanged_bytes[i]==failure_bytes[i]); }} assert(owner::latest_state(failed)==failed.published);
    assert(owner::stage(failed,{switch})==0 && owner::stage_scoped(failed,{shared_a},failed_handle)==0 && failed.writes.mask==0);
    owner::dispose(failed);
    owner::dispose(m); print("PASS shared app synchronous owner callbacks, route reset and stale rejection");
}}
'''
    else:
        body = f'''{header}
fn gather(m:owner::Owner&, out:q::Work[>..]&) {{ out.clear(); loop {{ let item,ok=owner::take_work(m); if !ok {{ break; }} if item.kind==q::START {{ out.push(item); }} }} }}
fn main() {{
    var m=owner::begin(); var work:q::Work[>..]=[]; gather(m,work); assert(work.len==1); assert(owner::complete(m,work[0].ticket,200,"10"));
    assert(m.has_view && model::valid(m.published)); assert(m.published.{field(manifest, 'loaded', root)}==10 && m.published.{shared}==0 && m.published.{active}==0);
{write_initial}
    var failure=m.published; failure.branch_generation[{branch_b}]=q::MAX; assert(model::valid(failure));
    var failed=owner::restore(failure); let failed_handle=owner::child(failed,{route_a});
    assert(owner::refresh(failed,{int(field(manifest, 'loaded', root)[1:])})); var held:q::Work[>..]=[]; gather(failed,held); assert(held.len==1); let held_token=held[0].ticket;
    assert(owner::stage(failed,{switch})!=0); owner::flush(failed);
    assert(failed.status==q::FAILED && failed.error.kind==q::CAPACITY && failed.published==failure && owner::latest_state(failed)==failure);
    assert(owner::stage(failed,{switch})==0 && owner::stage_scoped(failed,{shared_a},failed_handle)==0 && failed.writes.mask==0);
    assert(!owner::complete(failed,held_token,200,"99") && !owner::advance(failed,failed.now+1) && !owner::continue_work(failed,held_token.owner));
    var canceled:i64=0; loop {{ let item,ok=owner::take_work(failed); if !ok {{ break; }} assert(item.kind==q::CANCEL || item.kind==q::CANCEL_SCOPE); if item.kind==q::CANCEL_SCOPE {{ assert(item.ticket.owner==held_token.owner); canceled+=1; }} }}
    assert(canceled==1 && failed.status==q::FAILED && failed.error.kind==q::CAPACITY && owner::deadline(failed)<0); owner::service(failed); owner::flush(failed); assert(failed.status==q::FAILED && failed.published==failure); owner::dispose(failed);
    print("PASS async conditional mount failure retains the view and drains cancellation");
    var old=owner::child(m,{route_a}); old.generation=owner::event_generation(m,{route_a}); assert(owner::stage_scoped(m,{shared_a},old)!=0); owner::flush(m); assert(m.published.{shared}==1);
    assert(owner::stage_scoped(m,{local_a_event},old)!=0); owner::flush(m); assert(m.published.{local_a}==1 && m.published.{shared}==1);
    var second=owner::begin(); var second_work:q::Work[>..]=[]; gather(second,second_work); assert(second_work.len==1); assert(owner::complete(second,second_work[0].ticket,200,"20")); assert(second.published.{shared}==0 && second.published.{field(manifest, 'loaded', root)}==20 && m.published.{shared}==1); owner::dispose(second);
    assert(owner::stage(m,{switch})!=0); owner::flush(m); assert(m.published.{active}==1 && m.published.branches==m.current.branches && model::valid(m.published)); assert(owner::stage_scoped(m,{shared_a},old)==0);
    var fresh=owner::child(m,{route_b}); fresh.generation=owner::event_generation(m,{route_b}); assert(owner::stage_scoped(m,{shared_b},fresh)!=0); owner::flush(m); assert(m.published.{shared}==2);
    assert(owner::stage_scoped(m,{local_b_event},fresh)!=0); owner::flush(m); assert(m.published.{local_b}==1);
    assert(owner::stage(m,{switch})!=0); owner::flush(m); assert(m.published.{active}==0 && m.published.{shared}==2 && m.published.{local_a}==0 && m.published.branches==m.current.branches && model::valid(m.published));
    owner::dispose(m); print("PASS shared app owner callbacks, request isolation, route reset and stale rejection");
}}
'''
    probe.write_text(body)
    return probe


def main() -> None:
    assert GSXC.exists(), GSXC
    OUT.mkdir(parents=True, exist_ok=True)
    GENERATED.mkdir(parents=True, exist_ok=True)
    namespace = 'shared_app_state_model'
    source = OUT / 'source'
    source.mkdir(parents=True, exist_ok=True)
    for name in ('App.gsx', 'RouteA.gsx', 'RouteB.gsx'):
        shutil.copy2(SOURCE / name, source / name)
    app = (source / 'App.gsx').read_text()
    assert app.count('<Show when={active}>') == 1
    app = app.replace('<Show when={active}>', '<Show when={untrack(active)}>')
    (source / 'App.gsx').write_text(app)
    if SYNC:
        support = OUT / 'sync_effect_support.goose'
        support.write_text('namespace shared_app_state_model_support;\nimport std;\nvar next_handle:i64 = 1;\nfn acquire(view:i64, value:i64) -> i64 { let handle=next_handle; next_handle+=1; print("ACQUIRE ",handle," ",view," ",value); return handle; }\nfn release(handle:i64, view:i64, value:i64) { print("RELEASE ",handle," ",view," ",value); }\n')
        app = (source / 'App.gsx').read_text()
        async_only = (
            '    signal loaded = loadValue(1);\n',
            '        <p class="loaded-root">{loaded}</p>\n',
            '        <button onClick={() => refresh(loaded)}>Refresh value</button>\n',
        )
        for text in async_only:
            assert app.count(text) == 1
            app = app.replace(text, '')
        assert app.count('remoteValue={loaded}') == 1
        app = app.replace('remoteValue={loaded}', 'remoteValue={shared}')
        app = app.replace('    signal shared = 0;\n', '    signal shared = 0;\n    effect(shared) { value => print("ROOT ", value); }\n')
        (source / 'App.gsx').write_text(app)
        for route, view in (('RouteA.gsx', 1), ('RouteB.gsx', 2)):
            route_path = source / route
            route_text = route_path.read_text()
            marker = '    signal local = 0;\n'
            assert route_text.count(marker) == 1
            seeded = '    signal seeded = untrack(value);\n'
            value_markup = '        <p>{value}</p>\n'
            assert route_text.count(value_markup) == 1
            route_text = route_text.replace(marker, marker + seeded).replace(value_markup, value_markup + '        <span class="seeded">{seeded}</span>\n')
            effect = ('    effect(local) { value =>\n'
                      f'        let handle = acquire({view}, value);\n'
                      f'        cleanup(handle) {{ token => release(token, {view}, value); }}\n'
                      '    }\n')
            route_path.write_text(route_text.replace(marker, marker + effect))
        for route, view in (('RouteA.gsx', 'a'), ('RouteB.gsx', 'b')):
            route_path = source / route
            route_text = route_path.read_text()
            props = 'value: i64, remoteValue: i64, updated: bool' if view == 'a' else 'value: i64'
            declaration = f'fn Route{view.upper()}<increment: fn()>({props}) {{'
            button = f'        <button onClick={{() => increment()}}>Increment shared from {view.upper()}</button>\n'
            assert route_text.count(declaration) == 1
            assert route_text.count(button) == 1
            route_text = route_text.replace(declaration, f'fn Route{view.upper()}({props}, children: Children) {{')
            route_text = route_text.replace(button, '        {children}\n')
            route_path.write_text(route_text)
        app = (source / 'App.gsx').read_text()
        for view in ('A', 'B'):
            context = ' remoteValue={shared} updated={shared > 0}' if view == 'A' else ''
            old = (
                '<RouteA\n'
                '                value={shared}\n'
                '                remoteValue={shared}\n'
                '                updated={shared > 0}\n'
                '                increment={increment}\n'
                '            />'
                if view == 'A' else '<RouteB value={shared} increment={increment} />'
            )
            new = f'<Route{view} value={{shared}}{context}><button onClick={{() => increment()}}>Increment shared from {view}</button></Route{view}>'
            assert app.count(old) == 1
            app = app.replace(old, new)
        (source / 'App.gsx').write_text(app)
        command = [str(GSXC), str(source / 'App.gsx'), '--async-view', '--support', str(support), '--support-namespace', 'shared_app_state_model_support', '--root', 'App', '--namespace', namespace, '--out', str(GENERATED)]
    else:
        command = [str(GSXC), str(source / 'App.gsx'), '--async-view', '--functions', str(SOURCE / 'Functions.gsx'),
                   '--support', str(SOURCE / 'capabilities.goose'), '--support-namespace', 'shared_app_state_support',
                   '--root', 'App', '--namespace', namespace, '--out', str(GENERATED)]
    run(command,
        env={'GANDR_PROJECT_ROOT': str(ROOT)})
    if SYNC:
        declaration = '    signal shared = 0;\n'
        selector = '<Show when={untrack(active)}>'
        assert app.count(declaration) == app.count(selector) == 1
        loading = app.replace(selector, '<Loading fallback={<p>Waiting</p>}>\n        ' + selector, 1)
        loading = loading.replace('</Show>', '</Show>\n        </Loading>', 1)
        reveal = loading.replace('<Loading fallback=', '<Reveal order="natural"><Loading fallback=', 1)
        reveal = reveal.replace('</Loading>', '</Loading></Reveal>', 1)
        errored = app.replace(selector, '<Errored fallback={Failure}>\n        ' + selector, 1)
        errored = errored.replace('</Show>', '</Show>\n        </Errored>', 1)
        errored += '\nfn Failure(error: FailureInfo, reset: fn()) { return <button onClick={() => reset()}>{error.message}</button>; }\n'
        cases = (
            ('UnsupportedField', app.replace(declaration, declaration + '    signal note = "unsupported";\n'),
             '"unsupported"', 'job-free conditional view field note has unsupported type string; '
             'only i64/bool signals, props and memos are supported'),
            ('UnsupportedLifecycle', 'fn App() { signal shared = 0; onSettled() { shared++; } return <p>{shared}</p>; }\n',
             'onSettled', 'job-free conditional views do not support lifecycle hooks'),
            ('UnsupportedKeyedShow', app.replace(selector, '<Show when={untrack(active)} keyed={true}>'),
             'keyed', 'job-free conditional views require unkeyed Show'),
            ('UnsupportedLoading', loading, 'Loading', 'job-free conditional views do not support Loading'),
            ('UnsupportedReveal', reveal, 'Reveal', 'job-free conditional views do not support Reveal'),
            ('UnsupportedErrored', errored, 'Errored', 'job-free conditional views do not support Errored'),
            ('MissingAncestor', 'fn App() { return <Show when={false}><Child /></Show>; }\n'
             'fn Child() from (locale: i64) { return <p>{locale}</p>; }\n',
             'locale: i64', 'missing context value locale required by Child'),
            ('UnsupportedAncestorType', 'fn App() { return <Show when={true}><Child /></Show>; }\n'
             'fn Child() from (label: string) { return <p>{label}</p>; }\n',
             'label: string', 'job-free conditional views support only i64/bool inherited context values'),
        )
        before = {str(path.relative_to(GENERATED)): hashlib.sha256(path.read_bytes()).hexdigest()
                  for path in GENERATED.rglob('*') if path.is_file()}
        for name, bad_source, token, message in cases:
            bad_file = source / f'{name}.gsx'
            bad_file.write_text(bad_source)
            bad_command = command.copy()
            bad_command[1] = str(bad_file)
            rejected = subprocess.run([*bad_command, '--diagnostics', 'json'], cwd=ROOT,
                                      env={**os.environ, 'GANDR_PROJECT_ROOT': str(ROOT)},
                                      capture_output=True, text=True)
            assert rejected.returncode == 1 and not rejected.stderr, rejected.stdout + rejected.stderr
            diagnostic = json.loads(rejected.stdout)
            assert diagnostic['message'] == message, diagnostic
            line, text = next((i, text) for i, text in enumerate(bad_source.splitlines(), 1) if token in text)
            column = text.index(token) + 1
            assert diagnostic['location'] == {'file': str(bad_file.resolve()), 'line': line,
                                              'column': column, 'columnUnit': 'unicode-codepoint'}, diagnostic
            assert diagnostic['excerpt']['text'] == text, diagnostic
            if name == 'MissingAncestor':
                assert diagnostic['code'] == 'GANDR-R005', diagnostic
                assert diagnostic['help'] == {'path': 'docs/diagnostics/GANDR-R005.md'}, diagnostic
                assert 'ancestor' in diagnostic['hint'], diagnostic
            assert before == {str(path.relative_to(GENERATED)): hashlib.sha256(path.read_bytes()).hexdigest()
                              for path in GENERATED.rglob('*') if path.is_file()}
    manifest = json.loads((GENERATED / 'manifest.json').read_text())
    assert sorted(item['component'] for item in manifest['instances']) == ['App', 'RemoteSummary', 'RouteA', 'RouteB']
    inherited = next(item for item in manifest['instances'] if item['component'] == 'RemoteSummary')
    provider = next(item for item in manifest['instances'] if item['component'] == 'RouteA')
    for name in ('remoteValue', 'updated'):
        assert inherited['props'][name] == provider['props'][name], inherited
        assert inherited['props'][name]['deps'] != 0, inherited
    branch_b = next(item['branch'] for item in manifest['instances'] if item['component'] == 'RouteB')
    assert next(item['dependencies'] for item in manifest['branches'] if item['id'] == branch_b) == 0, manifest
    if SYNC:
        assert manifest['childrenSlots'] == 1, manifest
        assert sum('children' in item.get('props', {}) for item in manifest['instances']) == 2, manifest
        assert all('increment' not in item.get('props', {}) for item in manifest['instances']), manifest
    plan = {'manifest': str(GENERATED / 'manifest.json'), 'namespace': namespace,
            'profile': 'sync-owned-view' if SYNC else 'async-owner',
            'instances': manifest['instances'], 'fields': manifest['fields'], 'events': manifest['events']}
    (OUT / 'plan.json').write_text(json.dumps(plan, indent=2) + '\n')
    write_probe(manifest, SYNC)
    run(['scripts/goose', 'build', '--debug', '-o', str(OUT / 'conformance'), str(GENERATED / 'conformance.goose')])
    run([str(OUT / 'conformance')])
    run([str(GOOSEW), str(GENERATED / 'client.goose'), '--stdlib', str(WASM_STDLIB), '-O2',
         '--wasm-max-pages', '256', '-o', str(OUT / 'app.wasm')])
    if not PREPARE_ONLY:
        run(['node', str(Path(__file__).with_suffix('.mjs'))], env={'GANDR_SHARED_APP_STATE_OUT': str(OUT)})
    checks = ['native owner', 'O2 Wasm build'] if PREPARE_ONLY else ['native owner', 'executed O2 Wasm']
    if not PREPARE_ONLY:
        checks.append('Chromium createSolid/SSR resume')
    report = {'status': 'passed', 'profile': 'sync-owned-view' if SYNC else 'async-owner', 'manifestSha256': hashlib.sha256((GENERATED / 'manifest.json').read_bytes()).hexdigest(),
              'wasmSha256': hashlib.sha256((OUT / 'app.wasm').read_bytes()).hexdigest(),
              'checks': checks}
    (OUT / 'qualification.json').write_text(json.dumps(report, indent=2) + '\n')
    print('PASS shared application state source, native/O2' + ('' if PREPARE_ONLY else ' and Chromium') + ' proof')


if __name__ == '__main__':
    main()

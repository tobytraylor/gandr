#!/usr/bin/env python3
"""One checked blur operation, with native SSR and real browser dispatch."""
import json
import os
from pathlib import Path
import subprocess

ROOT = Path(__file__).resolve().parents[1]
OUT = Path(os.environ.get('GANDR_REF_BLUR_OUT', ROOT / 'build/ref-blur')).resolve()
SOURCE = ROOT / 'examples/reactivity/RefBlur.gsx'


def run(command, **kwargs):
    return subprocess.run([str(x) for x in command], cwd=ROOT, check=True, **kwargs)


def main():
    OUT.mkdir(parents=True, exist_ok=True)
    run([ROOT / 'scripts/gsxc', SOURCE, '--out', OUT, '--namespace', 'ref_blur_model'])
    manifest = json.loads((OUT / 'manifest.json').read_text())
    assert len(manifest['browserRefs']) == 1
    ref_props = [instance['props']['field'] for instance in manifest['instances'] if 'field' in instance['props']]
    assert len(ref_props) == 2 and all(prop['type'] == 'HTMLElement' for prop in ref_props)
    assert len(manifest['events']) == 4
    assert 'HTMLElement_call_blur' in (OUT / 'client.goose').read_text()
    fixture = OUT / 'native.goose'
    fixture.write_text('import std; import os; import ref_blur_model; fn main(){ '
        'let a=args(); let s=ref_blur_model::initial(); assert(ref_blur_model::valid(s)); '
        'let frame:ref_blur_model::State[1]=[s]; var html:u8[>..]=[]; '
        'ref_blur_model::html(html,s); assert(write_file(a[1],to_bytes(frame))); '
        'assert(write_file(a[2],html)); print("PASS inert ref blur SSR"); }\n')
    run([ROOT / 'scripts/goose', 'build', '--debug', '-o', OUT / 'native', fixture])
    run([OUT / 'native', OUT / 'initial.bin', OUT / 'initial.html'])
    wasm = ROOT / '.tools/goose-to-wasm-v2026.6-10-linux-x64'
    run([wasm / 'bin/goosew', OUT / 'client.goose', '--stdlib', wasm / 'stdlib-web', '--target', 'wasm-direct', '-O2',
         '--debug', '-o', OUT / 'client.wasm'])
    snapshot = {p.relative_to(OUT): p.read_bytes() for p in OUT.rglob('*') if p.is_file()}
    for name, source, message, extra in [
        ('multiple', SOURCE.read_text().replace('field.blur(); blurRequested = true;', 'field.blur(); field.focus();'), 'exactly one blur() operation', []),
        ('blur-not-first', SOURCE.read_text().replace('field.blur(); blurRequested = true;', 'blurRequested = true; field.blur();'), 'blur() to be the first event operation', []),
        ('nonref', SOURCE.read_text().replace('field.blur()', 'focused.blur()'), 'blur() requires a declared HTMLElement ref slot', []),
        ('ref-prop-literal', SOURCE.read_text().replace('<ForwardedInput field={field} />', '<ForwardedInput field={1} />'), 'HTMLElement ref props require a direct named ref slot', []),
        ('duplicate-attachment', SOURCE.read_text().replace('<button onClick={() => field.focus()}>Focus input</button>', '<button ref={field} onClick={() => field.focus()}>Focus input</button>'), 'a ref declaration may be attached only once', []),
        ('async-view-ref', 'fn App() { ref field: HTMLElement; return <button ref={field}>Focus</button>; }', 'refs are supported only in the static default profile', ['--async-view']),
    ]:
        path = OUT.parent / ('ref-blur-' + name + '.gsx')
        path.write_text(source)
        result = subprocess.run([str(ROOT / 'build/gsxc'), str(path), '--out', str(OUT), '--namespace',
            'ref_blur_model', *extra, '--diagnostics', 'json'], cwd=ROOT, env={**os.environ, 'GANDR_PROJECT_ROOT': str(ROOT)},
            capture_output=True, text=True)
        assert result.returncode != 0, name
        diagnostic = json.loads(result.stdout)
        assert message in diagnostic['message'], diagnostic
        assert diagnostic['location'] and diagnostic['excerpt'], diagnostic
        if name == 'async-view-ref':
            expected_column = source.index('{field}') + 2
            assert diagnostic['location']['file'] == str(path)
            assert diagnostic['location']['line'] == 1
            assert diagnostic['location']['column'] == expected_column, diagnostic
            assert diagnostic['excerpt']['caretColumn'] == expected_column, diagnostic
        assert snapshot == {p.relative_to(OUT): p.read_bytes() for p in OUT.rglob('*') if p.is_file()}, name
    run(['node', ROOT / 'tests/ref_blur.mjs'], env={**os.environ, 'GANDR_REF_BLUR_OUT': str(OUT)})
    print('PASS ref blur native/O2, browser dispatch and rejection guards')


if __name__ == '__main__':
    main()

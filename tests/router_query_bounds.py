"""B017 query codec boundary proof; native and actual O2 Wasm."""

from pathlib import Path
import hashlib
import json
import os
import subprocess

ROOT = Path(__file__).resolve().parents[1]
OUT = Path(os.environ.get('GANDR_ROUTER_QUERY_BOUNDS_OUT', ROOT / 'build' / 'router-query-bounds'))
SOURCE = ROOT / 'tests' / 'fixtures' / 'router_query_bounds.goose'
NATIVE = OUT / 'native'
WASM = OUT / 'query.wasm'


def main():
    OUT.mkdir(parents=True, exist_ok=True)
    build = subprocess.run([str(ROOT / 'scripts/goose'), 'build', '--debug', '-o', str(NATIVE), str(SOURCE)], cwd=ROOT, capture_output=True, text=True)
    (OUT / 'native-build.stdout').write_text(build.stdout)
    (OUT / 'native-build.stderr').write_text(build.stderr)
    assert build.returncode == 0, build.stderr
    native = subprocess.run([str(NATIVE)], cwd=ROOT, capture_output=True, text=True)
    expected = 'PASS B017 query boundary and transactional failure proof\n'
    (OUT / 'native.stdout').write_text(native.stdout)
    (OUT / 'native.stderr').write_text(native.stderr)
    assert native.returncode == 0 and native.stdout == expected and native.stderr == '', repr((native.stdout, native.stderr))
    tool = ROOT / '.tools' / 'goose-to-wasm-v2026.6-10-linux-x64'
    wasm_build = subprocess.run([str(tool / 'bin/goosew'), str(SOURCE), '--stdlib', str(tool / 'stdlib-web'), '-O2', '--wasm-max-pages', '256', '-o', str(WASM)], cwd=ROOT, capture_output=True, text=True)
    (OUT / 'wasm-build.stdout').write_text(wasm_build.stdout)
    (OUT / 'wasm-build.stderr').write_text(wasm_build.stderr)
    assert wasm_build.returncode == 0, wasm_build.stderr
    env = dict(os.environ, GANDR_ROUTER_QUERY_BOUNDS_WASM=str(WASM))
    wasm = subprocess.run(['node', str(ROOT / 'tests/router_query_bounds_wasm.mjs')], cwd=ROOT, env=env, capture_output=True, text=True)
    (OUT / 'wasm.stdout').write_text(wasm.stdout)
    (OUT / 'wasm.stderr').write_text(wasm.stderr)
    assert wasm.returncode == 0 and wasm.stderr == '' and wasm.stdout == native.stdout, repr((wasm.stdout, wasm.stderr))
    report = {'status': 'passed', 'native': native.stdout, 'wasm': wasm.stdout, 'stderr': {'native': native.stderr, 'wasm': wasm.stderr}, 'sourceSha256': hashlib.sha256(SOURCE.read_bytes()).hexdigest(), 'wasmSha256': hashlib.sha256(WASM.read_bytes()).hexdigest(), 'checks': ['malformed percent rejection after valid prefix', 'invalid UTF-8 raw/typed distinction', '1024/1025 parameter cap', '65536/65537 raw byte cap', '256/257 UTF-8 text cap', 'transactional setter failure preservation', 'constructed encoded-size setter failure and full pair preservation']}
    (OUT / 'report.json').write_text(json.dumps(report, indent=2) + '\n')
    print('PASS B017 native/Wasm query boundary proof')


if __name__ == '__main__':
    main()

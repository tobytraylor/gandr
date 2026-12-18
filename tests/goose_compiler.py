"""Native Goose compiler CLI checks; Python supplies independent hash oracles only."""
import hashlib
import json
import os
from pathlib import Path
import subprocess
import tempfile

ROOT = Path(__file__).resolve().parents[1]
COMPILER = ROOT / 'scripts/gsxc'
checks = []


def check(name, condition):
    assert condition, name
    checks.append(name)
    print('PASS', name)


with tempfile.TemporaryDirectory(prefix='gsxc-') as temp:
    directory = Path(temp)
    source = directory / 'source.gsx'
    output = directory / 'nested/output'

    def run(data, *args):
        source.write_bytes(data)
        return subprocess.run([str(COMPILER), str(source), '--out', str(output), *args],
                              capture_output=True, text=True)

    text = 'fn Entry() { signal n = 2; return (<button onClick={() => n++}>café 😀 {n}</button>); }\n'
    result = run(text.encode(), '--root', 'Entry', '--namespace', 'custom_model')
    check('native CLI supports custom root, namespace and nested output',
          result.returncode == 0 and (output / 'custom_model.goose').exists())
    manifest = json.loads((output / 'manifest.json').read_text())
    # Compare the entire digest values without relying on manifest key spelling.
    serialized = json.dumps(manifest)
    check('Goose SHA-256 matches independent source and schema hashes',
          hashlib.sha256(text.encode()).hexdigest() in serialized and
          hashlib.sha256(('solid-prototype-v4\n' + text + '\nEntry').encode()).hexdigest()[:16] in serialized)
    original = {p.name: p.read_bytes() for p in output.iterdir()}
    result = run(text.replace('\n', '\r\n').encode(), '--root', 'Entry', '--namespace', 'custom_model')
    normalized = {p.name: p.read_bytes() for p in output.iterdir()}
    check('CRLF normalization preserves deterministic generated code', result.returncode == 0 and
          {name: data for name, data in original.items() if name != 'manifest.json'} ==
          {name: data for name, data in normalized.items() if name != 'manifest.json'})
    lf_manifest = json.loads(original['manifest.json'])
    crlf_manifest = json.loads(normalized['manifest.json'])
    lf_dependencies = lf_manifest.pop('dependencies')
    crlf_dependencies = crlf_manifest.pop('dependencies')
    check('normalized manifests retain exact raw-source dependency provenance',
          lf_manifest == crlf_manifest and
          lf_dependencies == [{'path': str(source), 'sha256': hashlib.sha256(text.encode()).hexdigest()}] and
          crlf_dependencies == [{'path': str(source), 'sha256': hashlib.sha256(text.replace('\n', '\r\n').encode()).hexdigest()}])

    result = run(text.replace('signal n', 'signal\u00a0n').encode(), '--root', 'Entry')
    check('Unicode whitespace and literal text compile', result.returncode == 0)
    good = {p.name: p.read_bytes() for p in output.iterdir()}
    result = run(b'fn App() { return (<p>\xff</p>); }')
    check('invalid UTF-8 reports a diagnostic without a native crash',
          result.returncode == 1 and 'UTF-8' in result.stderr)
    result = run(b'fn App() { signal n = 1; return (<p>{missing}</p>); }')
    check('failed compilation preserves previous output files', result.returncode == 1 and
          good == {p.name: p.read_bytes() for p in output.iterdir()})
    result = run(b'fn App() { signal n = ' + b'(' * 300 + b'1' + b')' * 300 + b'; return (<p>{n}</p>); }')
    check('deep expressions fail with a bounded parser diagnostic', result.returncode == 1 and
          'nesting limit' in result.stderr)
    result = run(b'fn App() { return (<p title="unterminated); }')
    check('unterminated literals report a source location', result.returncode == 1 and
          str(source) + ':1:' in result.stderr)

    result = run(b'fn App() { return (<iframe src="/solid" title="Live example" loading="lazy"></iframe>); }')
    check('same-origin static preview frames compile with lazy loading', result.returncode == 0)
    invalid_frames = [
        '<iframe src="https://example.com" />', '<iframe src="//example.com" />',
        '<iframe src="javascript:alert(1)" />', '<iframe src="/\\\\example.com" />',
        '<iframe src={1} />', '<div src="/solid" />', '<iframe src="/solid" loading="invalid" />',
    ]
    for frame in invalid_frames:
        result = run(('fn App() { return (' + frame + '); }').encode())
        assert result.returncode == 1 and ('src requires' in result.stderr or 'loading requires' in result.stderr), result.stderr
    check('preview frames reject foreign/executable/dynamic URLs and invalid attribute placement', True)

    shared = directory/'shared.gsx'
    shared.write_text('fn Shared() { return (<p>shared one</p>); }\n')
    page = b'fn App() { return (<main><Shared /></main>); }\n'
    result = run(page, '--include', str(shared))
    first = json.loads((output/'manifest.json').read_text())
    check('shared GSX definitions compose with a separately authored page',
          result.returncode == 0 and 'shared one' in (output/'solid_model.goose').read_text())
    shared.write_text('fn Shared() { return (<p>shared two</p>); }\n')
    result = run(page, '--include', str(shared))
    second = json.loads((output/'manifest.json').read_text())
    check('shared source changes invalidate source and binary-state schema fingerprints',
          result.returncode == 0 and first['schema'] != second['schema'] and
          first['sourceSha256'] != second['sourceSha256'] and
          'shared two' in (output/'solid_model.goose').read_text())
    shared.write_text('fn Shared() { return (<p>broken</div>); }\n')
    result = run(page, '--include', str(shared))
    check('included syntax errors report the actual shared filename and line',
          result.returncode == 1 and str(shared)+':1:' in result.stderr)

report_directory = ROOT / os.environ.get('GANDR_TEST_RESULTS_DIR', 'build/compiler-checks')
report_directory.mkdir(parents=True, exist_ok=True)
(report_directory / 'goose-compiler-checks.json').write_text(json.dumps({
    'compiler': 'packages/compiler/gsxc.goose', 'passed': len(checks), 'checks': checks,
}, indent=2) + '\n')
print(f'{len(checks)} Goose compiler CLI checks passed.')

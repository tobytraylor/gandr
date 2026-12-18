#!/usr/bin/env python3
"""Focused working-flow checks, not a comprehensive localization conformance suite."""
from pathlib import Path
import hashlib
import json
import subprocess
import sys
import tempfile

ROOT = Path(__file__).resolve().parents[2]
PACKAGE = ROOT / 'extensions/i18n'
OUTPUT = ROOT / 'build/packages/i18n'
checks = []


def observe(command, **kwargs):
    return subprocess.run([str(x) for x in command], cwd=ROOT, text=True,
                          capture_output=True, **kwargs)


def passed(name):
    checks.append(name)
    print('PASS:', name)


subprocess.run([sys.executable, str(PACKAGE / 'build.py'), '--wasm'], cwd=ROOT, check=True)
expected = (PACKAGE / 'tests/expected.txt').read_bytes()
assert (OUTPUT / 'example.stdout').read_bytes() == expected
passed('native: canonical source executes with two locales and reordered typed inputs')
subprocess.run(['node', str(PACKAGE / 'tests/wasm.mjs')], cwd=ROOT, check=True)
passed('Wasm: actual execution and output agree with native')
subprocess.run(['node', str(PACKAGE / 'tests/variants-wasm.mjs')], cwd=ROOT, check=True)
passed('Wasm: ICU select/plural execution agrees with native')
rejections = []
for name, marker in [('WrongType', 'cannot pass bool'), ('MissingArgument', 'argument'),
                     ('UnknownMessage', 'welcom'), ('UnknownLocale', 'fr')]:
    result = observe([ROOT / 'scripts/goose', 'check', PACKAGE / f'tests/{name}.goose'])
    diagnostic = result.stdout + result.stderr
    assert result.returncode != 0 and marker in diagnostic, (name, diagnostic)
    assert 'expected expression' not in diagnostic, diagnostic
    rejections.append({'fixture': name, 'diagnostic': diagnostic, 'exitCode': result.returncode})
    passed('compile rejection: ' + name)

with tempfile.TemporaryDirectory(prefix='gandr-i18n-', dir=ROOT / 'build') as directory:
    directory = Path(directory)
    (directory / 'messages').mkdir()
    config = {'baseLocale': 'de', 'locales': ['de'], 'messages': {'status': {'enabled': 'bool'}}}
    (directory / 'catalog.json').write_text(json.dumps(config))
    translation = directory / 'messages/de.json'
    translation.write_text(json.dumps({'status': 'Aktiv: {enabled}'}))
    generated = directory / 'messages.goose'
    result = observe([OUTPUT / 'generate', directory / 'catalog.json', generated])
    assert result.returncode == 0, result.stderr
    (directory / 'example.goose').write_text('import std; import messages;\nfn main() { print(messages::status(messages::Locale.de, true)); }\n')
    built = observe([ROOT / 'scripts/goose', 'build', '--debug', '-o', directory / 'example', directory / 'example.goose'])
    assert built.returncode == 0, built.stdout + built.stderr
    actual = observe([directory / 'example'])
    assert actual.returncode == 0 and actual.stdout == 'Aktiv: true\n', actual
    passed('generation: different locale/message and boolean input compile and execute')
    good = generated.read_bytes()
    for catalog, marker in [({}, 'missing translation: status'), ({'status': 'Aktiv: {unknown}'}, 'unknown placeholder')]:
        translation.write_text(json.dumps(catalog))
        rejected = observe([OUTPUT / 'generate', directory / 'catalog.json', generated])
        assert rejected.returncode != 0 and marker in rejected.stderr, rejected
        assert generated.read_bytes() == good, 'invalid catalogs must preserve previously generated output'
        passed('catalog rejection: ' + marker)
    (directory / 'catalog.json').write_text(json.dumps({'baseLocale': 'de', 'locales': ['de'], 'messages': {'status': {'enabled': 'i64'}}}))
    translation.write_text(json.dumps({'status': '{enabled, plural, zero {none} other {many}}'}))
    rejected = observe([OUTPUT / 'generate', directory / 'catalog.json', generated])
    assert rejected.returncode != 0 and 'supported only' in rejected.stderr, rejected
    assert generated.read_bytes() == good, 'unsupported plural variants must preserve previous output'
    passed('catalog rejection: unsupported plural category')
    (directory / 'catalog.json').write_text(json.dumps({'baseLocale': 'en', 'locales': ['en'], 'messages': {'status': {'enabled': 'i64'}}}))
    (directory / 'messages/en.json').write_text(json.dumps({'status': '{enabled, plural, many {many} other {other}}'}))
    rejected = observe([OUTPUT / 'generate', directory / 'catalog.json', generated])
    assert rejected.returncode != 0 and 'English integer plurals do not support many' in rejected.stderr, rejected
    assert generated.read_bytes() == good, 'unsupported English plural categories must preserve previous output'
    passed('catalog rejection: English many plural category')

report = {'profile': 'typed-messages-v1-icu-bounded', 'checks': checks, 'rejections': rejections,
          'sourceSha256': hashlib.sha256((PACKAGE / 'examples/Messages.goose').read_bytes()).hexdigest(),
          'generatedSha256': hashlib.sha256((OUTPUT / 'messages.goose').read_bytes()).hexdigest(),
          'wasmSha256': hashlib.sha256((OUTPUT / 'example.wasm').read_bytes()).hexdigest(),
          'fullSuiteRun': False, 'benchmarksRun': False}
(OUTPUT / 'checks.json').write_text(json.dumps(report, indent=2) + '\n')
print(len(checks), 'focused i18n checks passed')

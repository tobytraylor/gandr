#!/usr/bin/env python3
"""Execute the shipped native reference runners and the same probes as O2 Wasm."""
import hashlib
import json
import os
from pathlib import Path
import shutil
import subprocess
import tempfile

ROOT = Path(__file__).resolve().parents[1]
SDK = Path(os.environ.get('GANDR_RELEASE_SDK', ROOT / 'build/tool-dist')).resolve()
OUT = Path(os.environ.get('GANDR_RELEASE_EXAMPLES_OUT', ROOT / 'build/release-examples')).resolve()
assert OUT.is_relative_to(ROOT / 'build') and OUT != ROOT / 'build'
assert not SDK.is_relative_to(OUT) and not OUT.is_relative_to(SDK)
base_out = OUT
attempt = 1
while OUT.exists():
    OUT = base_out.with_name(base_out.name + f'-attempt-{attempt}')
    attempt += 1
OUT.mkdir(parents=True)
subprocess.run(['python3', str(ROOT / 'scripts/check-tool-dist.py'), str(SDK)], check=True)
examples = SDK / 'examples'
assert (examples / 'run.sh').is_file(), 'Package the release examples in the selected SDK first'
manifest = json.loads((SDK / 'manifest.json').read_text())
source_manifest = json.loads((examples / 'SOURCE-MANIFEST.json').read_text())
assert source_manifest['format'] == 1
assert {p.relative_to(examples).as_posix() for p in examples.rglob('*') if p.is_file()} == set(source_manifest['files']) | {'SOURCE-MANIFEST.json'}
for name, record in source_manifest['files'].items():
    data = (examples / name).read_bytes()
    assert len(data) == record['bytes'] and hashlib.sha256(data).hexdigest() == record['sha256'], name
    assert (ROOT / 'examples/release' / name).read_bytes() == data, ('stale example', name)
expected_fields = {
    'sync-signals': ['count', 'doubled', 'positive'],
    'async-loading': ['input', 'result'],
    'server-call': ['id', 'result'],
    'action': ['draft', 'proposal', 'confirmed', '__pending_2'],
}
checks = []
with tempfile.TemporaryDirectory(prefix='gandr-reference-tools-') as temporary:
    system = Path(temporary)
    for name in ['bash', 'dirname', 'realpath', 'mkdir', 'cp', 'cat', 'tee', 'gcc', 'cc', 'as', 'ld', 'ar', 'pkg-config', 'uname', 'readlink']:
        path = shutil.which(name); assert path, name
        (system / name).symlink_to(path)
    env = os.environ | {'PATH': str(system), 'GANDR_RELEASE_SDK': str(SDK)}
    assert shutil.which('python3', path=env['PATH']) is None
    assert shutil.which('node', path=env['PATH']) is None
    for project, fields in expected_fields.items():
        output = OUT / project
        command = ['/bin/bash', str(examples / 'run.sh'), project, str(output)]
        with (OUT / (project + '.log')).open('wb') as log:
            result = subprocess.run(command, cwd=system, env=env, stdout=log, stderr=subprocess.STDOUT, timeout=180)
        result.check_returncode()
        generated = json.loads((output / 'generated/manifest.json').read_text())
        assert [field['name'] for field in generated['fields']] == fields, project
        assert [field['field'] for field in generated['fields']] == ['v' + str(i) for i in range(len(fields))]
        events = generated['events']
        if project == 'async-loading':
            assert events[0]['instructions'][0]['kind'] == 'reset-error'
            assert events[1]['instructions'][0]['code'] == '(-(1))'
            assert events[2]['instructions'][0]['code'] == '3'
        elif project == 'action':
            assert generated['actions'][0]['event'] == 1
            assert events[0]['instructions'][0]['field'] == 'v0'
        else:
            assert len(events) == 1 and events[0]['instructions'][0]['field'] == 'v0'
        for source in (output / 'generated').glob('*.goose'):
            for line in source.read_text().splitlines():
                if line.strip().startswith('import ') and str(ROOT) in line:
                    assert str(SDK / 'framework') in line, line
        node = shutil.which('node'); assert node
        with (OUT / (project + '-wasm.log')).open('wb') as log:
            subprocess.run([node, str(ROOT / 'tests/release_examples.mjs'), str(SDK), str(output)],
                           cwd=ROOT, stdout=log, stderr=subprocess.STDOUT, check=True, timeout=60)
        checks.append({'project': project, 'native': True, 'o2WasmExecuted': True,
                       'deliveryClientBuilt': True,
                       'nativeStdout': (output / 'native-output.txt').read_text(),
                       'probeWasmSha256': hashlib.sha256((output / 'probe.wasm').read_bytes()).hexdigest()})
report = {'status': 'passed', 'sdkVersion': manifest['components']['gandr']['version'],
          'sdkManifestSha256': hashlib.sha256((SDK / 'manifest.json').read_bytes()).hexdigest(),
          'checks': checks, 'consumerPythonNode': False, 'repositoryRuntimeFallback': False,
          'sourceOfInputs': 'selected SDK/examples', 'browserEngineExecuted': False,
          'httpRpcServerExecuted': False, 'fullConformance': False}
(OUT / 'report.json').write_text(json.dumps(report, indent=2) + '\n')
print('PASS four shipped reference projects: native assertions and exact executed O2 Wasm parity:', OUT)

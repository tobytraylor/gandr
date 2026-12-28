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
from sdk_reference_cases import prepare, CASES
inputs = OUT/'canonical-inputs'
origins = prepare(inputs)
manifest = json.loads((SDK/'manifest.json').read_text())
checks = []
with tempfile.TemporaryDirectory(prefix='gandr-reference-tools-') as temporary:
    system = Path(temporary)
    for name in ['bash', 'dirname', 'realpath', 'mkdir', 'cp', 'cat', 'tee', 'gcc', 'cc', 'as', 'ld', 'ar', 'pkg-config', 'uname', 'readlink']:
        path = shutil.which(name); assert path, name
        (system / name).symlink_to(path)
    env = os.environ | {'PATH': str(system), 'GANDR_RELEASE_SDK': str(SDK)}
    assert shutil.which('python3', path=env['PATH']) is None
    assert shutil.which('node', path=env['PATH']) is None
    for project in CASES:
        output = OUT / project
        command = ['/bin/bash', str(inputs/'run.sh'), str(SDK), str(inputs), project, str(output)]
        with (OUT / (project + '.log')).open('wb') as log:
            result = subprocess.run(command, cwd=system, env=env, stdout=log, stderr=subprocess.STDOUT, timeout=180)
        result.check_returncode()
        generated = json.loads((output / 'generated/manifest.json').read_text())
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
          'sourceOfInputs': 'canonical Learning sources', 'canonicalSources': origins, 'browserEngineExecuted': False,
          'httpRpcServerExecuted': False, 'fullConformance': False}
(OUT / 'report.json').write_text(json.dumps(report, indent=2) + '\n')
print('PASS four canonical Learning sources with installed SDK: native assertions and exact executed O2 Wasm parity:', OUT)

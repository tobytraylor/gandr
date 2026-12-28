#!/usr/bin/env python3
"""Opt-in disposable Ubuntu install-to-running-app proof; no source checkout mount."""
import argparse
import hashlib
import json
import os
from pathlib import Path
import subprocess
import tarfile
import time

ROOT = Path(__file__).resolve().parents[1]


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument('--downloads', type=Path, required=True)
    parser.add_argument('--sdk', type=Path, required=True, help='Exact expected SDK candidate, not a version label')
    parser.add_argument('--output', type=Path, required=True)
    args = parser.parse_args()
    downloads, out = args.downloads.resolve(), args.output.resolve()
    if not out.is_relative_to(ROOT / 'build') or out == ROOT / 'build':
        parser.error('output must be below build/')
    if out.exists() and any(out.iterdir()):
        parser.error('output must be empty; choose a new attempt directory to retain logs')
    out.mkdir(parents=True, exist_ok=True)
    report_path = out / 'report.json'
    report_path.unlink(missing_ok=True)
    version = (downloads / 'latest').read_text().strip()
    sdk = args.sdk.resolve()
    expected_manifest = (sdk / 'manifest.json').read_bytes()
    expected_manifest_sha = hashlib.sha256(expected_manifest).hexdigest()
    assert (sdk / 'VERSION').read_text().strip() == version
    archive = downloads / version / 'gandr-linux-x86_64.tar.gz'
    digest = hashlib.sha256(archive.read_bytes()).hexdigest()
    assert (downloads / version / 'SHA256SUMS').read_text().split()[0] == digest
    with tarfile.open(archive, 'r:gz') as packed:
        assert packed.extractfile('sdk/manifest.json').read() == expected_manifest
    from sdk_reference_cases import prepare
    canonical = out/'canonical-inputs'
    prepare(canonical)
    tag = 'gandr-sdk-clean-proof:ubuntu24.04'
    started = time.time()
    commands = []

    def run(label, command):
        with (out / (label + '.log')).open('wb') as log:
            result = subprocess.run(command, cwd=ROOT, stdout=log, stderr=subprocess.STDOUT, timeout=900)
        commands.append({'label': label, 'command': command, 'exitCode': result.returncode})
        if result.returncode:
            report_path.write_text(json.dumps({'status': 'failed', 'commands': commands}, indent=2) + '\n')
        result.check_returncode()

    run('image-build', ['docker', 'build', '--tag', tag, str(ROOT / 'tests/fixtures/sdk-clean')])
    image = json.loads(subprocess.check_output(['docker', 'image', 'inspect', tag], text=True))[0]
    run('clean-install', ['docker', 'run', '--rm', '--network=none', '--cap-drop=ALL',
        '--memory=2g', '--pids-limit=256',
        '--security-opt=no-new-privileges', '--user', f'{os.getuid()}:{os.getgid()}',
        '--mount', f'type=bind,source={downloads},target=/input,readonly',
        '--mount', f'type=bind,source={out},target=/proof',
        '--mount', f'type=bind,source={canonical},target=/references,readonly', image['Id']])
    installed = out / 'installed-manifest.json'
    manifest = json.loads(installed.read_text())
    assert hashlib.sha256(installed.read_bytes()).hexdigest() == expected_manifest_sha
    assert manifest['components']['gandr']['version'] == version
    assert (out / 'project-version').read_text().strip() == version
    text = (out / 'clean-install.log').read_text()
    assert 'PASS clean Ubuntu installation' in text
    for reference in ['sync-signals', 'async-loading', 'server-call', 'action']:
        assert (out / f'reference-{reference}.txt').read_text().startswith('PASS release ')
    report = {
        'status': 'passed', 'sdkVersion': version, 'archiveSha256': digest,
        'sdkManifestSha256': hashlib.sha256(installed.read_bytes()).hexdigest(),
        'expectedSdkManifestSha256': expected_manifest_sha,
        'imageId': image['Id'], 'imageBase': 'ubuntu:24.04',
        'baseDigest': 'sha256:541f4bc68ba6724c7bbf055e3f8e9fd1be134f690a5521a22e7904249ed82f09',
        'elapsedSeconds': round(time.time() - started, 2), 'commands': commands,
        'repositoryMounted': False, 'freshDistroPrerequisitesInstalled': True,
        'consumerPythonNode': False, 'runtimeNetwork': 'isolated; loopback only',
        'port': 5590, 'nativeHttpAndExactWasmDelivery': True,
        'canonicalReferencesNativeAndO2Builds': 4,
        'browserEngineExecutedInContainer': False, 'fullSuiteRun': False,
        'hostInstalledSdkChanged': False,
    }
    report_path.write_text(json.dumps(report, indent=2) + '\n')
    print('PASS clean-environment SDK installation and application workflow:', version)


if __name__ == '__main__':
    main()

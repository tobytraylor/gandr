#!/usr/bin/env python3
"""B333 isolated Linux two-route proof builder; contributor tooling, not SDK CLI.

Uses the ordinary GSX/Goose/Wasm compilers. Candidate publication is an atomic
pointer update after all outputs exist. The running Goose host validates again.
"""
import argparse
import hashlib
import json
import os
from pathlib import Path
import shutil
import subprocess
import time

ROOT = Path(__file__).resolve().parents[2]
TEMPLATE = ROOT / 'packages/server/development/modules/module.goose.in'
HOST = ROOT / 'packages/server/development/modules/host.goose'
GOOSE = ROOT / 'scripts/goose'
WASM = ROOT / '.tools/goose-to-wasm-v2026.6-10-linux-x64'


def digest(path):
    return hashlib.sha256(path.read_bytes()).hexdigest()


def run(args, log):
    start = time.perf_counter()
    process = subprocess.run([str(x) for x in args], cwd=ROOT, text=True,
                             stdout=subprocess.PIPE, stderr=subprocess.STDOUT)
    log.write_text(process.stdout)
    if process.returncode:
        raise RuntimeError(f'command failed ({process.returncode}); see {log}\n{process.stdout}')
    return time.perf_counter() - start


def atomic(path, data):
    if path.is_file() and path.read_text() == data:
        return
    temp = path.with_name(path.name + '.pending')
    temp.write_text(data)
    os.replace(temp, path)


def build_route(output, source_root, route):
    source = source_root / f'{route}.gsx'
    inputs = [source, TEMPLATE, ROOT / 'packages/runtime/tasks/async_tasks.goose',
              ROOT / '.tools/goose-v2026.6-linux-x64/goose', WASM / 'bin/goosew', Path(__file__)]
    inputs += sorted((ROOT / 'packages/compiler').glob('*.goose'))
    inputs += sorted((ROOT / 'packages/lib').glob('*.goose'))
    hashes = {str(p.relative_to(ROOT)) if p.is_relative_to(ROOT) else str(p): digest(p) for p in inputs}
    key = hashlib.sha256(json.dumps(hashes, sort_keys=True).encode()).hexdigest()
    directory = output / 'modules' / f'{route}-{key}'
    pointer = output / f'{route}.current'
    publication = directory / 'publication'
    start = time.perf_counter()
    if publication.exists():
        metadata = json.loads((directory / 'metadata.json').read_text())
        for name, expected in metadata['artifacts'].items():
            if digest(directory / name) != expected:
                raise RuntimeError(f'cached artifact changed: {directory / name}')
        atomic(pointer, directory.name)
        return {'route': route, 'built': False, 'seconds': time.perf_counter() - start, 'directory': str(directory)}
    directory.mkdir(parents=True, exist_ok=True)
    logs = directory / 'logs'; logs.mkdir(exist_ok=True)
    phases = {}
    phases['gsx'] = run([ROOT / 'scripts/gsxc', source, '--out', directory / 'model',
                         '--root', 'Page', '--namespace', 'model'], logs / 'gsx.log')
    manifest = json.loads((directory / 'model/manifest.json').read_text())
    dependencies = [Path(item['path']).resolve() for item in manifest.get('dependencies', [])]
    if dependencies != [source.resolve()]:
        raise RuntimeError('isolated proof supports one source file per route; shared closure tracking is a follow-up')
    # This adapter intentionally supports one scalar input field, not general
    # props/RPC. Reject another model rather than silently guessing its layout.
    field = manifest['fields'][0]
    if (field['name'], field['field'], field['type']) != ('count', 'v0', 'i64'):
        raise RuntimeError('proof requires first scalar signal count: i64')
    phases['wasm'] = run([WASM / 'bin/goosew', directory / 'model/client.goose', '--stdlib',
                          WASM / 'stdlib-web', '-O2', '--wasm-max-pages', '256', '-o',
                          directory / 'client.wasm'], logs / 'wasm.log')
    assert (directory / 'client.wasm').read_bytes().startswith(b'\0asm')
    schema = int(manifest['schema'], 16)
    signed_schema = schema if schema < 2**63 else schema - 2**64
    identity = hashlib.sha256(json.dumps({'source': hashes, 'schema': manifest['schema'],
                                          'model': digest(directory / 'model/model.goose'),
                                          'wasm': digest(directory / 'client.wasm')}, sort_keys=True).encode()).hexdigest()
    adapter = TEMPLATE.read_text().replace('@IDENTITY@', identity).replace('@SCHEMA@', str(signed_schema))
    adapter = adapter.replace('@TASKS@', str(ROOT / 'packages/runtime/tasks'))
    (directory / 'module.goose').write_text(adapter)
    phases['native'] = run([GOOSE, 'build', '--debug', '--shared', '--header', directory / 'module.h',
                            '-o', directory / 'module.so', directory / 'module.goose'], logs / 'native.log')
    artifacts = {name: digest(directory / name) for name in ['module.so', 'client.wasm', 'model/model.goose', 'model/manifest.json', 'module.goose']}
    metadata = {'format': 1, 'route': route, 'identity': identity, 'schema': manifest['schema'],
                'inputs': hashes, 'artifacts': artifacts, 'phases': phases}
    (directory / 'metadata.json').write_text(json.dumps(metadata, indent=2) + '\n')
    publication.write_text('\n'.join([identity, str(signed_schema), artifacts['client.wasm'], artifacts['module.so']]))
    # Final input freshness check, before replacing the accepted candidate pointer.
    for path, expected in hashes.items():
        actual_path = Path(path) if Path(path).is_absolute() else ROOT / path
        if digest(actual_path) != expected:
            raise RuntimeError(f'input changed during build: {path}')
    atomic(pointer, directory.name)
    return {'route': route, 'built': True, 'seconds': time.perf_counter() - start,
            'phases': phases, 'directory': str(directory), 'identity': identity,
            'nativeBytes': (directory / 'module.so').stat().st_size,
            'wasmBytes': (directory / 'client.wasm').stat().st_size}


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--output', type=Path, default=ROOT / 'build/native-route-modules')
    parser.add_argument('--source-root', type=Path)
    parser.add_argument('--route', choices=['a', 'b', 'all'], default='all')
    parser.add_argument('--build-host', action='store_true')
    args = parser.parse_args()
    output = args.output.resolve(); output.mkdir(parents=True, exist_ok=True)
    sources = args.source_root.resolve() if args.source_root else output / 'sources'
    if not args.source_root:
        sources.mkdir(exist_ok=True)
        for name in ['a', 'b']:
            if not (sources / f'{name}.gsx').exists():
                shutil.copyfile(ROOT / f'tests/fixtures/development-modules/{name}.gsx', sources / f'{name}.gsx')
    report = {'format': 1, 'scope': 'isolated Linux B333 prototype', 'resultsWrites': False, 'routes': []}
    if args.build_host:
        report['hostSeconds'] = run([GOOSE, 'build', '--debug', '-o', output / 'host', HOST], output / 'host-build.log')
    for route in ['a', 'b'] if args.route == 'all' else [args.route]:
        report['routes'].append(build_route(output, sources, route))
    (output / 'last-build.json').write_text(json.dumps(report, indent=2) + '\n')
    print(json.dumps(report, indent=2))


if __name__ == '__main__':
    main()

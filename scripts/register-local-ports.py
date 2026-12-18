#!/usr/bin/env python3
"""Review/apply Gandr's port reservation in Toby's shared inventory.

Default is a dry run. --apply is intended for an authorized writable workspace
or Toby's terminal; it does not bypass filesystem permissions.
"""
import argparse
import datetime
import difflib
import json
import os
from pathlib import Path
import tempfile

ROOT = Path(__file__).resolve().parents[1]

def reservation(config):
    purposes = {
        'reactor': 'Native reactor integration/load tests',
        'reactorOverload': 'Native reactor overload tests',
        'reactorShutdown': 'Native reactor shutdown tests',
        'browser': 'Browser concurrency integration tests',
        'resumption': 'Binary resumption integration tests',
        'reactive': 'Reactive async integration tests',
        'graph': 'Dependency graph integration tests',
        'solid': 'Generated GSX component tests',
        'examples': 'Solid-to-GSX example tests',
        'streams': 'Event-stream integration tests',
        'tasks': 'Typed-task integration tests',
        'regions': 'Component output-stream integration tests',
        'site': 'Landing/docs site integration tests',
    }
    ports = [
        {'port': config['development']['reactor'], 'purpose': 'Gandr native reactor, landing site and documentation', 'status': 'configured'},
        {'port': config['development']['prototype'], 'purpose': 'Original Goose/Wasm prototype server', 'status': 'configured'},
        {'port': config['development']['alternate'], 'purpose': 'Documented alternate prototype preview', 'status': 'documented'},
    ]
    ports += [{'port': port, 'purpose': purposes[key], 'status': 'configured'} for key, port in config['tests'].items()]
    ports += [{'port': port, 'purpose': 'js-framework-benchmark '+key, 'status': 'configured'} for key, port in config.get('benchmarks',{}).items()]
    ports.sort(key=lambda item: item['port'])
    return {
        'project': config['project'], 'path': '~/dev/gandr', 'scope': 'dev',
        'reservedRange': config['reservedRange'], 'ports': ports,
        'sources': ['AGENTS.md', 'Makefile', 'config/ports.json', 'build/config/ports.goose', 'package.json', 'tests/ports.mjs', 'website/README.md'],
        'note': 'Gandr reserves 5575–5599. Native development servers use strict configured ports; integration/load tests stay within the block instead of arbitrary ephemeral listeners. Replaces 8877/8765 development defaults and 18765–18775 test defaults. Historical listeners are not automatically stopped.',
        'serverLaunch': {'status': 'configured', 'commands': [
            {'file': 'Makefile', 'target': 'run', 'command': 'make run'},
            {'file': 'Makefile', 'target': 'run-interop', 'command': 'make run-interop'},
        ]},
    }

def update(inventory, entry):
    assert inventory['schemaVersion'] == 2, 'Unexpected inventory schema'
    first, last = entry['reservedRange']['start'], entry['reservedRange']['end']
    assert 1 <= first <= last <= 65535
    assigned = [p['port'] for p in entry['ports']]
    assert len(set(assigned)) == len(assigned) and all(first <= p <= last for p in assigned)
    existing = None
    for i, project in enumerate(inventory['projects']):
        # Migrate exactly the original reservation, without claiming another project.
        legacy = project['project']=='goose' and project['path']=='~/dev/goose' and project.get('reservedRange')==entry['reservedRange']
        if project['project'] == entry['project'] or legacy:
            assert legacy or project['path'] == entry['path'], 'Project name belongs to another path'
            assert existing is None, 'Duplicate project entries'
            existing = i
            continue
        block = project.get('reservedRange')
        assert not block or last < block['start'] or first > block['end'], f"Range conflicts with {project['project']}"
        assert not any(first <= p['port'] <= last for p in project['ports']), f"Port conflicts with {project['project']}"
    if existing is not None and inventory['projects'][existing] == entry:
        return False
    if existing is None:
        inventory['projects'].append(entry)
    else:
        inventory['projects'][existing] = entry
    inventory['reviewedAt'] = datetime.date.today().isoformat()
    return True

def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--inventory', type=Path, default=Path.home()/'dev/toby/data/local-port-inventory.json')
    parser.add_argument('--apply', action='store_true', help='Write the reviewed additive update')
    args = parser.parse_args()
    config = json.loads((ROOT/'config/ports.json').read_text())
    old = args.inventory.read_text()
    inventory = json.loads(old)
    if not update(inventory, reservation(config)):
        print('Gandr reservation already matches; no changes.'); return
    new = json.dumps(inventory, indent=2, ensure_ascii=True) + '\n'
    print(''.join(difflib.unified_diff(old.splitlines(True), new.splitlines(True),
          fromfile=str(args.inventory), tofile=str(args.inventory))), end='')
    if args.apply:
        with tempfile.NamedTemporaryFile(mode='w', dir=args.inventory.parent, prefix='.gandr-port-', delete=False) as stream:
            pending = Path(stream.name)
            stream.write(new)
            os.fchmod(stream.fileno(), args.inventory.stat().st_mode & 0o777)
        try:
            assert args.inventory.read_text() == old, 'Inventory changed while preparing update; retry review'
            os.replace(pending, args.inventory)
        finally:
            pending.unlink(missing_ok=True)
        print('Reserved Gandr ports 5575–5599.')

if __name__ == '__main__':
    main()

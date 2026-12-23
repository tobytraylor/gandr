#!/usr/bin/env python3
"""Produce website source inputs; Gandr owns compilation and development reload."""
from pathlib import Path
import argparse
import json
import os
import signal
import subprocess
import sys
import time
from buildtools.source_project import ROOT, DEFAULT, export, inputs, write_changed
from buildtools.notifications import Changes


def environment():
    result = dict(os.environ)
    dependency = ROOT / 'build/packages/db/dependencies.json'
    if dependency.is_file():
        result.update(json.loads(dependency.read_text())['environment'])
    result['GANDR_TEST_RESULTS_DIR'] = 'build'
    return result


def run(arguments):
    subprocess.run([str(a) for a in arguments], cwd=ROOT, env=environment(), check=True)


def extract_documentation():
    # Extraction emits source and a command plan, without executing that plan.
    # It must never overwrite a verification receipt with a fabricated success.
    out = ROOT / 'build/website-source-plan/documentation'
    out.mkdir(parents=True, exist_ok=True)
    run([ROOT/'scripts/gsdoc', 'extract', ROOT/'docs/examples.json', out])
    plan = json.loads((out/'plan.json').read_text())
    target = ROOT/'build/doc-examples'
    write_changed(target/'snippets.gsx', (out/'snippets.gsx').read_bytes())
    retained = set()
    for case in plan['cases']:
        if case.get('preview'):
            name = case['id'] + '.gsx'
            retained.add(name)
            write_changed(target/'previews'/name, (Path(case['directory'])/'preview.gsx').read_bytes())
    for previous in (target/'previews').glob('*.gsx'):
        if previous.name not in retained:
            if not previous.read_bytes().startswith(b'// Generated from a verified Markdown fence.'):
                raise ValueError('Unknown generated preview: '+str(previous))
            previous.unlink()


def refresh(changed):
    # Specialized executable demos are prepared by the normal contributor
    # prerequisite build. Plain page edits never invoke that work.
    broad = [p for p in changed if p.startswith(('examples/', 'extensions/', 'packages/', 'bindings/'))]
    if broad:
        raise ValueError('Prepared demo/library inputs changed; run website/build.py --prepare-only before publishing: '+', '.join(broad[:4]))
    if any((p.startswith('docs/') and not p.startswith('docs/roadmap/')) or p.startswith('website/snippets/') for p in changed):
        extract_documentation()
    if any(p.startswith(('website/examples/', 'website/snippets/')) for p in changed):
        run([ROOT/'scripts/gsexamples', '--bootstrap'])
    if any(p.startswith(('docs/roadmap/', 'docs/design/')) or p in {'docs/design/burndown.md', 'website/features/catalog.goose', 'website/roadmap/roadmap_catalog.goose'} for p in changed):
        run([ROOT/'scripts/gscapabilities'])
    if 'website/components.gsx' in changed:
        run([sys.executable, ROOT/'website/buildtools/site_nav.py'])


def snapshot(cache, selected):
    result = {}
    # Includes prepared native packages/assets as well as authored sources;
    # excludes the compiler output, so publication cannot trigger a loop.
    for name, path in selected.items():
        if not path.is_file():
            result[name] = "missing"
            continue
        stat = path.stat()
        stamp = (stat.st_mtime_ns, stat.st_ctime_ns, stat.st_size, stat.st_ino)
        prior = cache.get(name)
        value = prior[1] if prior and prior[0] == stamp else __import__('hashlib').sha256(path.read_bytes()).hexdigest()
        cache[name] = (stamp, value)
        result[name] = value
    # Membership changes discover additions/removals without reparsing every
    # generated Goose import and rereading every asset on each polling tick.
    directories = set()
    for path in selected.values():
        parent = path.parent
        while parent not in {ROOT, ROOT/'build'} and parent.is_relative_to(ROOT):
            directories.add(parent)
            parent = parent.parent
    for directory in directories:
        try:
            stat = directory.stat()
            result['directory:'+str(directory.relative_to(ROOT))] = (stat.st_mtime_ns, stat.st_ctime_ns, stat.st_ino)
        except FileNotFoundError:
            result['directory:'+str(directory.relative_to(ROOT))] = 'missing'
    return result


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--watch', action='store_true')
    parser.add_argument('--output', type=Path, default=DEFAULT)
    args = parser.parse_args()
    out = ROOT/'build/website-source-plan'
    out.mkdir(parents=True, exist_ok=True)
    cache = {}
    def publish():
        result = export(args.output)
        write_changed(out/'last-export.json', (json.dumps(result, indent=2)+'\n').encode())
        print(json.dumps(result), flush=True)
    selected = inputs()
    before = snapshot(cache, selected)
    publish()
    if not args.watch:
        return
    signal.signal(signal.SIGTERM, lambda *_: sys.exit(0))
    print('Watching website inputs; compiler processes and listeners are managed by gandr dev --watch.', flush=True)
    notifications = Changes(ROOT, out)
    notifications.update(selected)
    scanned = time.monotonic()
    attempted = None
    try:
        while True:
            notified = notifications.wait(.25)
            if not notified and time.monotonic() - scanned < 2:
                continue
            notifications.settle()
            scanned = time.monotonic()
            now = snapshot(cache, selected)
            if now == before or now == attempted:
                continue
            selected = inputs()
            now = snapshot(cache, selected)
            changed = sorted(p for p in before.keys() | now.keys() if not p.startswith('directory:') and before.get(p) != now.get(p))
            attempted = now
            try:
                refresh(changed)
                after = snapshot(cache, selected)
                authored = lambda values: {k: v for k, v in values.items() if not k.startswith(('build/', 'directory:'))}
                if authored(after) != authored(now):
                    print('Website inputs changed during preparation; retrying before export.', flush=True)
                    continue
                publish()
                selected = inputs()
                # Retain pre-export bytes so an edit during export is not lost.
                before = after
                attempted = None
                notifications.update(selected)
            except (ValueError, OSError, subprocess.CalledProcessError) as error:
                print(str(error)+'; retaining last generated source project.', file=sys.stderr, flush=True)
    except KeyboardInterrupt:
        pass
    finally:
        notifications.close()

if __name__ == '__main__':
    main()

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
from buildtools.source_project import ROOT, DEFAULT, export, watch_inputs as inputs, write_changed
from buildtools.notifications import Changes
from buildtools.generation_tasks import documentation, examples, capabilities, navigation


def environment():
    result = dict(os.environ)
    dependency = ROOT / 'build/packages/db/dependencies.json'
    if dependency.is_file():
        result.update(json.loads(dependency.read_text())['environment'])
    result['GANDR_TEST_RESULTS_DIR'] = 'build'
    return result


def run(arguments):
    subprocess.run([str(a) for a in arguments], cwd=ROOT, env=environment(), check=True)


def extract_documentation(*, registry=None, out=None, target=None):
    # Extraction emits source and a command plan, without executing that plan.
    # It must never overwrite a verification receipt with a fabricated success.
    registry = registry or ROOT/'docs/examples.json'
    out = out or ROOT/'build/website-source-plan/documentation'
    out.mkdir(parents=True, exist_ok=True)
    run([ROOT/'scripts/gsdoc', 'extract', registry, out])
    plan = json.loads((out/'plan.json').read_text())
    target = target or ROOT/'build/doc-examples'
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
    return {
        'documentation': documentation(ROOT, extract_documentation),
        'examples': examples(ROOT, lambda: run([ROOT/'scripts/gsexamples', '--bootstrap'])),
        'capabilities': capabilities(ROOT, lambda: run([ROOT/'scripts/gscapabilities'])),
        'navigation': navigation(ROOT, lambda: run([sys.executable, ROOT/'website/buildtools/site_nav.py'])),
    }


_DIRECTORIES = object()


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
    directory_cache = cache.get(_DIRECTORIES)
    if directory_cache is None or directory_cache[0] is not selected:
        directories = {}
        for path in selected.values():
            parent = path.parent
            while parent not in {ROOT, ROOT/'build'} and parent.is_relative_to(ROOT):
                directories[parent] = None
                parent = parent.parent
        cache[_DIRECTORIES] = (selected, directories)
    else:
        directories = directory_cache[1]
    for directory in directories:
        try:
            stat = directory.stat()
            stamp = (stat.st_mtime_ns, stat.st_ctime_ns, stat.st_dev, stat.st_ino)
            prior = directories[directory]
            if prior is None or prior[0] != stamp:
                with os.scandir(directory) as entries:
                    members = tuple(sorted((entry.name, entry.is_dir(follow_symlinks=False), entry.is_symlink()) for entry in entries))
                directories[directory] = (stamp, members)
            # Atomic saves change directory timestamps, but not membership.
            result['directory:'+str(directory.relative_to(ROOT))] = (stat.st_dev, stat.st_ino, directories[directory][1])
        except FileNotFoundError:
            result['directory:'+str(directory.relative_to(ROOT))] = 'missing'
    return result


def observe(cache, selected, previous, *, rediscover=False):
    now = snapshot(cache, selected)
    directories = lambda values: {k: v for k, v in values.items() if k.startswith('directory:')}
    if rediscover or directories(now) != directories(previous) or any(now[name] == 'missing' for name in selected):
        selected = inputs()
        now = snapshot(cache, selected)
    return selected, now


def content_edit(changed):
    return bool(changed) and all(
        (p.startswith('website/') and p.endswith('.css')) or
        (p.startswith('website/routes/') and p.endswith('.gsx')) or
        (p.startswith(('docs/learn/', 'docs/reference/', 'docs/extensions/', 'docs/contributing/')) and p.endswith('.md'))
        for p in changed)


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--watch', action='store_true')
    parser.add_argument('--output', type=Path, default=DEFAULT)
    args = parser.parse_args()
    out = ROOT/'build/website-source-plan'
    out.mkdir(parents=True, exist_ok=True)
    cache = {}
    export_cache = {} if args.watch else None
    def publish(source_inputs=None):
        result = export(args.output, source_inputs=source_inputs, cache=export_cache, tasks=args.watch)
        write_changed(out/'last-export.json', (json.dumps(result, indent=2)+'\n').encode())
        print(json.dumps(result), flush=True)
    if args.watch:
        refresh([])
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
            selected, now = observe(cache, selected, before)
            if now == before or now == attempted:
                continue
            changed = sorted(p for p in before.keys() | now.keys() if not p.startswith('directory:') and before.get(p) != now.get(p))
            attempted = now
            try:
                refresh(changed)
                selected, after = observe(cache, selected, now, rediscover=not content_edit(changed))
                authored = lambda values: {k: v for k, v in values.items() if not k.startswith(('build/', 'directory:'))}
                if authored(after) != authored(now):
                    print('Website inputs changed during preparation; retrying before export.', flush=True)
                    continue
                publish(selected)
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

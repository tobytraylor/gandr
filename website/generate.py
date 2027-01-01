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
from buildtools.source_project import ROOT, DEFAULT, export, watch_inputs as inputs, write_changed, changed_outputs
from buildtools.notifications import Changes
from buildtools.generation_tasks import documentation, examples, capabilities, navigation, WatchTasks
from buildtools.landing_graphics import prepare_landing_graphics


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


def generate_example_subset(selected):
    request=ROOT/'build/website-source-plan/example-selection.txt'
    write_changed(request,(''.join(name+'\n' for name in selected)).encode())
    run([ROOT/'scripts/gsexamples','--bootstrap','--only',request])


def refresh(changed, graph=None):
    # Specialized executable demos are prepared by the normal contributor
    # prerequisite build. Plain page edits never invoke that work.
    broad = [p for p in changed if p.startswith(('examples/', 'extensions/', 'packages/', 'bindings/'))]
    if broad:
        raise ValueError('Prepared demo/library inputs changed; run website/build.py --prepare-only before publishing: '+', '.join(broad[:4]))
    actions = {
        'documentation': lambda: documentation(ROOT, extract_documentation),
        'examples': lambda: examples(ROOT, lambda: run([ROOT/'scripts/gsexamples', '--bootstrap']),batch=generate_example_subset),
        'capabilities': lambda: capabilities(ROOT, lambda: run([ROOT/'scripts/gscapabilities'])),
        'navigation': lambda: navigation(ROOT, lambda: run([sys.executable, ROOT/'website/buildtools/site_nav.py'])),
        'landing-graphics': lambda: prepare_landing_graphics(ROOT, graph),
    }
    return {name: graph.call(name, action) if graph else action() for name,action in actions.items()}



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


def observe(cache, selected, previous, *, rediscover=False, discover=None):
    now = snapshot(cache, selected)
    directories = lambda values: {k: v for k, v in values.items() if k.startswith('directory:')}
    if rediscover or directories(now) != directories(previous) or any(now[name] == 'missing' for name in selected):
        selected = (discover or inputs)()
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
    parser.add_argument('--ready-fd', type=int, help=argparse.SUPPRESS)
    args = parser.parse_args()
    if args.ready_fd is not None and not args.watch:
        parser.error('--ready-fd requires --watch')
    out = ROOT/'build/website-source-plan'
    out.mkdir(parents=True, exist_ok=True)
    cache = {}
    export_cache = {} if args.watch else None
    graph = WatchTasks() if args.watch else None
    source_selected = {}
    prepared = {}
    def discover():
        nonlocal source_selected
        source_selected = inputs()
        observed = dict(source_selected)
        if graph:
            observed.update({path.relative_to(ROOT).as_posix():path for path in graph.files()
                             if path.is_relative_to(ROOT)})
        return observed
    def publish(changed=None):
        result = export(args.output, source_inputs=source_selected, cache=export_cache,
                        tasks=args.watch, changes=changed, graph=graph)
        result['generators'] = prepared
        if graph and hasattr(graph,'example_displays'):result['exampleDisplays']=graph.example_displays
        write_changed(out/'last-export.json', (json.dumps(result, indent=2)+'\n').encode())
        print(json.dumps(result), flush=True)
    if args.watch:
        graph.begin([])
        prepared = refresh([], graph)
    else:
        prepare_landing_graphics(ROOT)
    selected = discover()
    before = snapshot(cache, selected)
    publish()
    if not args.watch:
        return
    # Startup establishes all graph edges before normal changed-file batches.
    selected = discover()
    initial = snapshot(cache, selected)
    before = {name:before.get(name,value) if not name.startswith(('build/','directory:')) else value
              for name,value in initial.items()}
    signal.signal(signal.SIGTERM, lambda *_: sys.exit(0))
    print('Watching website inputs; compiler processes and listeners are managed by gandr dev --watch.', flush=True)
    notifications = Changes(ROOT, out)
    notifications.update(selected)
    scanned = time.monotonic()
    attempted = None
    try:
        if args.ready_fd is not None:
            with os.fdopen(args.ready_fd, 'wb') as ready:
                ready.write(b'\x01')
        while True:
            notified = notifications.wait(.25)
            safety = time.monotonic() - scanned >= 2
            if not notified and not safety:
                continue
            notifications.settle()
            scanned = time.monotonic()
            previous_selected = selected
            selected, now = observe(cache, selected, before, discover=discover)
            repairs = changed_outputs(args.output, export_cache) if safety else set()
            if (now == before or now == attempted) and not repairs:
                continue
            changed = sorted(p for p in before.keys() | now.keys() if not p.startswith('directory:') and before.get(p) != now.get(p))
            changed = sorted(set(changed)|repairs)
            attempted = now
            try:
                graph.begin((ROOT/name for name in changed), structural=selected is not previous_selected)
                prepared = refresh(changed, graph)
                graph_files={p.relative_to(ROOT).as_posix() for p in graph.files() if p.is_relative_to(ROOT)}
                selected, after = observe(cache, selected, now,
                    rediscover=not content_edit(changed) or not graph_files.issubset(selected), discover=discover)
                authored = lambda values: {k: v for k, v in values.items() if not k.startswith(('build/', 'directory:'))}
                if authored(after) != authored(now):
                    print('Website inputs changed during preparation; retrying before export.', flush=True)
                    continue
                dirty = sorted({p for p in before.keys()|after.keys() if not p.startswith('directory:')
                                and before.get(p)!=after.get(p)} | repairs)
                publish(dirty)
                # Retain pre-export authored bytes so concurrent edits are not
                # lost; acknowledge only the generator's own observed writes.
                before = dict(after)
                before.update({p.relative_to(ROOT).as_posix():sha for p,sha in graph.generated.items()
                               if p.is_relative_to(ROOT) and p.relative_to(ROOT).as_posix() in selected})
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

#!/usr/bin/env python3
"""Build the website application and its native Goose/libuv host."""
from pathlib import Path
import argparse
import atexit
from datetime import datetime, timezone
import time
import json
import os
import shlex
import shutil
import subprocess
import sys
import uuid

# The root compatibility launcher uses runpy, which does not add this directory.
sys.path.insert(0, str(Path(__file__).resolve().parent))
from buildtools.session import BuildSession

parser = argparse.ArgumentParser()
parser.add_argument('--sanitize', action='store_true', help='Instrument C, generated Goose C, and runtime with ASan/UBSan')
parser.add_argument('--prepare-only', action='store_true', help='Prepare executable demos and source generators without compiling website routes')
parser.add_argument('--bootstrap-examples', action='store_true',
                    help='Prepare a local preview without claiming per-example browser receipts')
parser.add_argument('--sync-docs', action='store_true',
                    help='Synchronize source-linked website Markdown before building')
parser.add_argument('--jobs', type=int, default=min(4, os.cpu_count() or 1),
                    help='Compatibility prerequisite setting (1–16); native route builds currently run sequentially')
parser.add_argument('--rebuild-prerequisites', action='store_true',
                    help='Execute shared example prerequisites afresh instead of reusing persistent results')
args = parser.parse_args()
if not 1 <= args.jobs <= 16:
    parser.error('--jobs must be between 1 and 16')
root = Path(__file__).resolve().parent.parent
started = time.perf_counter()
timing = {'startedAt': datetime.now(timezone.utc).isoformat(), 'completed': False, 'commands': []}
def save_timing():
    timing['elapsedSeconds'] = time.perf_counter() - started
    timing['prerequisiteSession'] = str(session_path.relative_to(root))
    (root/'build').mkdir(exist_ok=True)
    (root/'build/website-build-timing.json').write_text(json.dumps(timing, indent=2)+'\n')
atexit.register(save_timing)
def timed_run(command, **kwargs):
    before = time.perf_counter()
    try:
        return subprocess.run(command, **kwargs)
    finally:
        elapsed = time.perf_counter() - before
        timing['commands'].append({'argv': [str(v) for v in command], 'elapsedSeconds': elapsed})
        print('Website stage:', command[0], ' '.join(str(v) for v in command[1:3]), f'{elapsed:.2f}s', flush=True)

session_path = root / 'build' / f'.website-session-{uuid.uuid4().hex}.json'
os.environ['GANDR_WEBSITE_BUILD_SESSION'] = str(session_path)
shared_session = BuildSession(root, force=args.rebuild_prerequisites)

timed_run([sys.executable, str(root/'scripts/stage-browser-assets.py')], cwd=root, check=True)
timed_run([sys.executable, str(root/'scripts/sync-ports.py')], check=True)
shared_session.producer('solid-demos')
shared_session.producer('streams-demo')
shared_session.producer('tasks-demo')
shared_session.producer('compiled-async-demo')
shared_session.producer('async-signals-demo')
# The inner site's async_checkbox proof prepares this client once.
shared_session.shared('async-choice')
shared_session.shared('async-constants')
shared_session.shared('async-focus')
shared_session.shared('async-helpers')
shared_session.shared('async-keyboard')
shared_session.shared('async-submit')
shared_session.shared('async-diagnostics')
shared_session.shared('streaming-http')
shared_session.shared('stream-loading-http')
shared_session.shared('async-string-args')
shared_session.producer('static-async-demo')
shared_session.producer('independent-children-demo')
shared_session.producer('conditional-children-demo')
shared_session.shared('nested-children')
shared_session.producer('loading-demo')
shared_session.producer('reveal-demo')
shared_session.producer('nested-reveal-demo')
for profile in ['children','loading-error','reveal-error']:
    shared_session.producer('boundary-'+profile)
for profile in ['loading','errored','reveal']:
    shared_session.producer('server-'+profile+'-demo')
shared_session.producer('dashboard-demo')
shared_session.producer('errored-demo')
shared_session.producer('nested-errors-demo')
shared_session.producer('refresh-demo')
shared_session.producer('server-functions-demo')
shared_session.producer('record-functions-demo')
shared_session.producer('regions-demo')
shared_session.producer('todo-demo')
for profile in ['owned-text','text-inputs']:
    shared_session.producer(profile+'-demo')
shared_session.producer('forms-demo')
shared_session.producer('focus-demo')
shared_session.shared('nested-draft')
shared_session.shared('nested-record-effect')
shared_session.shared('nested-record-callback')
shared_session.shared('imported-record-text')
shared_session.producer('actions-demo')
shared_session.shared('auth')
shared_session.shared('auth-reads')
shared_session.shared('database-reads')
shared_session.shared('branch-dependencies')
# The inner independent_branches proof owns preparation and runtime checks.
shared_session.producer('core-demos')
shared_session.shared('ui-extension')
timed_run([sys.executable, str(root / 'scripts/build-site.py'), '--jobs', str(args.jobs),
                '--prepare-only',
                *(['--bootstrap-examples'] if args.bootstrap_examples else []),
                *(['--sync-docs'] if args.sync_docs else []),
                *(['--rebuild-prerequisites'] if args.rebuild_prerequisites else [])],
               cwd=root, check=True)
timed_run([sys.executable, str(root/'website/buildtools/sdk_downloads.py'),
                *(['--rebuild'] if args.rebuild_prerequisites else [])], cwd=root, check=True)
timed_run([sys.executable, str(root/'scripts/build-isolated-previews.py'), '--sdk', str(root/'build/tool-dist'),
                *(['--rebuild'] if args.rebuild_prerequisites else [])], cwd=root, check=True)
timed_run([sys.executable, str(root/'website/buildtools/learn_projects.py'), '--sdk', str(root/'build/tool-dist')], cwd=root, check=True)
timed_run(['pkg-config', '--exists', 'libuv'], check=True)
(root / 'build').mkdir(parents=True, exist_ok=True)
tool = root / '.tools/goose-to-wasm-v2026.6-10-linux-x64'
public = root / 'build/public'
(public / 'vendor').mkdir(parents=True, exist_ok=True)
for name in ['runtime.js', 'memory.js', 'float.js', 'math.js']:
    shutil.copyfile(tool / 'host/web' / name, public / 'vendor' / name)
shutil.copyfile(tool / 'LICENSE', public / 'vendor/LICENSE')
if args.prepare_only:
    timing['completed'] = True
    print('Website prerequisites ready; run website/generate.py to export source.')
    raise SystemExit(0)
extra_environment = {}
target = 'reactor'
if args.sanitize:
    cc = shutil.which('gcc')
    if not cc:
        raise SystemExit('GCC is required for this sanitizer configuration')
    wrapper = root / 'build/cc-reactor-sanitize'
    wrapper.write_text('#!/bin/sh\nexec ' + shlex.quote(cc) + ' -fsanitize=address,undefined -fno-omit-frame-pointer "$@"\n')
    wrapper.chmod(0o755)
    extra_environment['GOOSE_CC'] = str(wrapper)
    target = 'reactor-asan'
from buildtools.source_project import DEFAULT, export, publish_host
project = root/'build/website-source-asan' if args.sanitize else DEFAULT
report = export(project)
timed_run([str(root/'scripts/gandr'), 'build', str(project)], cwd=root,
               env={**os.environ, **json.loads((root/'build/packages/db/dependencies.json').read_text())['environment'], **extra_environment}, check=True)
publish_host(report,target,'bootstrap-preview' if args.bootstrap_examples else 'strict-prerequisites')

timing['completed'] = True
print(f'Website build complete: {time.perf_counter()-started:.2f}s', flush=True)

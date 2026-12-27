#!/usr/bin/env python3
"""Build the website application and its native Goose/libuv host."""
from pathlib import Path
import argparse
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
session_path = root / 'build' / f'.website-session-{uuid.uuid4().hex}.json'
os.environ['GANDR_WEBSITE_BUILD_SESSION'] = str(session_path)
shared_session = BuildSession(root, force=args.rebuild_prerequisites)

subprocess.run([sys.executable, str(root/'scripts/stage-browser-assets.py')], cwd=root, check=True)
subprocess.run([sys.executable, str(root/'scripts/sync-ports.py')], check=True)
subprocess.run([sys.executable, str(root / 'scripts/build-solid.py')], cwd=root, check=True)
subprocess.run([sys.executable, str(root / 'scripts/build-streams.py')], cwd=root, check=True)
subprocess.run([sys.executable, str(root / 'scripts/build-tasks.py')], cwd=root, check=True)
subprocess.run([sys.executable, str(root / 'scripts/build-async.py')], cwd=root, check=True)
subprocess.run([sys.executable, str(root / 'scripts/build-async-signals.py')], cwd=root, check=True)
subprocess.run([sys.executable, str(root / 'scripts/build-async-checkbox.py')], cwd=root, check=True)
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
subprocess.run([sys.executable, str(root / 'scripts/build-static-async.py')], cwd=root, check=True)
subprocess.run([sys.executable, str(root / 'scripts/build-independent-children.py')], cwd=root, check=True)
subprocess.run([sys.executable, str(root / 'scripts/build-conditional-children.py')], cwd=root, check=True)
shared_session.shared('nested-children')
subprocess.run([sys.executable, str(root / 'scripts/build-loading.py')], cwd=root, check=True)
subprocess.run([sys.executable, str(root / 'scripts/build-reveal.py')], cwd=root, check=True)
subprocess.run([sys.executable, str(root / 'scripts/build-nested-reveal.py')], cwd=root, check=True)
for profile in ['children','loading-error','reveal-error']:
    subprocess.run([sys.executable,str(root/'scripts/build-boundaries.py'),'--profile',profile],cwd=root,check=True)
for profile in ['loading','errored','reveal']:
    subprocess.run([sys.executable,str(root/'scripts/build-server-boundaries.py'),'--profile',profile],cwd=root,check=True)
subprocess.run([sys.executable,str(root/'examples/apps/dashboard/build.py')],cwd=root,check=True)
subprocess.run([sys.executable, str(root / 'scripts/build-errored.py')], cwd=root, check=True)
subprocess.run([sys.executable, str(root / 'scripts/build-nested-errors.py')], cwd=root, check=True)
subprocess.run([sys.executable, str(root / 'scripts/build-refresh-async.py')], cwd=root, check=True)
subprocess.run([sys.executable, str(root / 'scripts/build-server-functions.py')], cwd=root, check=True)
subprocess.run([sys.executable, str(root / 'scripts/build-record-functions.py')], cwd=root, check=True)
subprocess.run([sys.executable, str(root / 'scripts/build-regions.py')], cwd=root, check=True)
subprocess.run([sys.executable, str(root / 'examples/apps/todo/build.py')], cwd=root, check=True)
for profile in ['owned-text','text-inputs']:
    subprocess.run([sys.executable,str(root/'scripts/build-text.py'),'--profile',profile],cwd=root,check=True)
subprocess.run([sys.executable, str(root / 'scripts/build-forms.py')], cwd=root, check=True)
subprocess.run([sys.executable, str(root / 'scripts/build-focus.py')], cwd=root, check=True)
shared_session.shared('nested-draft')
shared_session.shared('nested-record-effect')
shared_session.shared('nested-record-callback')
shared_session.shared('imported-record-text')
subprocess.run([sys.executable, str(root / 'scripts/build-actions.py')], cwd=root, check=True)
shared_session.shared('auth')
shared_session.shared('auth-reads')
shared_session.shared('database-reads')
shared_session.shared('branch-dependencies')
subprocess.run([sys.executable, str(root / 'examples/branch_dependencies/build_independent.py')], cwd=root, check=True)
subprocess.run([sys.executable, str(root / 'scripts/build-core-examples.py')], cwd=root, check=True)
shared_session.shared('ui-extension')
subprocess.run([sys.executable, str(root / 'scripts/build-site.py'), '--jobs', str(args.jobs),
                '--prepare-only',
                *(['--bootstrap-examples'] if args.bootstrap_examples else []),
                *(['--sync-docs'] if args.sync_docs else []),
                *(['--rebuild-prerequisites'] if args.rebuild_prerequisites else [])],
               cwd=root, check=True)
subprocess.run([sys.executable, str(root/'website/buildtools/sdk_downloads.py')], cwd=root, check=True)
subprocess.run([sys.executable, str(root/'scripts/build-isolated-previews.py'), '--sdk', str(root/'build/tool-dist')], cwd=root, check=True)
subprocess.run([sys.executable, str(root/'website/buildtools/learn_projects.py'), '--sdk', str(root/'build/tool-dist')], cwd=root, check=True)
subprocess.run(['pkg-config', '--exists', 'libuv'], check=True)
(root / 'build').mkdir(parents=True, exist_ok=True)
tool = root / '.tools/goose-to-wasm-v2026.6-10-linux-x64'
public = root / 'build/public'
(public / 'vendor').mkdir(parents=True, exist_ok=True)
for name in ['runtime.js', 'memory.js', 'float.js', 'math.js']:
    shutil.copyfile(tool / 'host/web' / name, public / 'vendor' / name)
shutil.copyfile(tool / 'LICENSE', public / 'vendor/LICENSE')
subprocess.run([str(tool / 'bin/goosew'), 'examples/legacy/reactive/client.goose', '--stdlib', str(tool / 'stdlib-web'),
                '-O2', '--wasm-max-pages', '256', '-o', 'build/public/customer.wasm'], cwd=root, check=True)
subprocess.run([str(tool / 'bin/goosew'), 'examples/legacy/reactive/graph_client.goose', '--stdlib', str(tool / 'stdlib-web'),
                '-O2', '--wasm-max-pages', '256', '-o', 'build/public/graph.wasm'], cwd=root, check=True)
if args.prepare_only:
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
subprocess.run([str(root/'scripts/gandr'), 'build', str(project)], cwd=root,
               env={**os.environ, **json.loads((root/'build/packages/db/dependencies.json').read_text())['environment'], **extra_environment}, check=True)
publish_host(report,target,'bootstrap-preview' if args.bootstrap_examples else 'strict-prerequisites')

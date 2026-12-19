#!/usr/bin/env python3
"""Compile an independent collection schema/markup fixture through the same compiler."""
from pathlib import Path
import shutil
import subprocess
import argparse

root=Path(__file__).resolve().parents[1]
parser=argparse.ArgumentParser(description=__doc__)
parser.add_argument('--removal',action='store_true')
parser.add_argument('--invalidation',action='store_true')
parser.add_argument('--dirty',action='store_true')
parser.add_argument('--table',action='store_true')
args=parser.parse_args()
if sum([args.removal,args.invalidation,args.dirty,args.table])>1: parser.error('Select one fixture')
name='table' if args.table else 'dirty' if args.dirty else 'invalidation' if args.invalidation else 'removal' if args.removal else 'collection'
out=root/('build/'+name+'_checks')
tool=root/'.tools/goose-to-wasm-v2026.6-10-linux-x64'
subprocess.run([str(root/'scripts/gsxc'),
               'tests/fixtures/collections/table/App.gsx' if args.table else 'packages/runtime/collections/DirtyChecks.gsx' if args.dirty else 'packages/runtime/collections/InvalidationChecks.gsx' if args.invalidation else 'packages/runtime/collections/RemovalChecks.gsx' if args.removal else 'packages/runtime/collections/Checks.gsx',
               '--collections','--support',
               'tests/fixtures/collections/table/data.goose' if args.table else 'packages/runtime/collections/dirty-data.goose' if args.dirty else 'packages/runtime/collections/invalidation-data.goose' if args.invalidation else 'packages/runtime/collections/removal-data.goose' if args.removal else 'packages/runtime/collections/checks-data.goose',
               '--out',str(out)],cwd=root,check=True)
shutil.copy2(root/'packages/runtime/collections/collections_runtime.goose',out/'collections_runtime.goose')
if args.dirty:
    # Test-only instrumentation proves refresh work, not just unchanged DOM writes.
    source=(out/'client.goose').read_text()
    anchor='let slot = plan.order[position];'
    assert source.count(anchor)==1
    source=source.replace(anchor,anchor+' test_visits++;')
    source=source.replace('export fn flush() {','export fn flush() { test_visits=0;')
    source+='\nvar test_visits:i64=0;\nexport fn test_refresh_visits()->i64 { test_visits }\n'
    (out/'client.goose').write_text(source)
subprocess.run([str(tool/'bin/goosew'),str(out/'client.goose'),'--stdlib',str(tool/'stdlib-web'),
                '-O2','--wasm-max-pages','2048','-o',str(out/'app.wasm')],cwd=root,check=True)

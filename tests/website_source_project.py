#!/usr/bin/env python3
"""Actual source-only website export: stable inputs and intact compiler outputs."""
from pathlib import Path
import hashlib
import json
import sys
sys.path.insert(0,str(Path(__file__).resolve().parents[1]/'website'))
from buildtools.source_project import ROOT, DEFAULT, export

first = export()
inventory = json.loads((DEFAULT/'.producer-files.json').read_text())['files']
assert first['pagesCompiled'] == first['nativeRenderersRun'] == 0
assert first['routes'] > 0
assert not any(p.startswith('build/gandr/') for p in inventory)
assert 'website/routes/index.gsx' in inventory
assert 'docs/reference/signal.md' in inventory
assert 'build/site-examples/source-map/example_sources.goose' in inventory
for relative, expected in inventory.items():
    assert hashlib.sha256((DEFAULT/relative).read_bytes()).hexdigest() == expected, relative
paths = [DEFAULT/p for p in inventory]
paths += [DEFAULT/'compiler-inputs.json', DEFAULT/'source-generation', DEFAULT/'build.goose']
# The source producer must not touch native compiler outputs, even on a no-op.
native = DEFAULT/'build/gandr/native'
if native.exists(): paths.append(native)
before = {p:(p.stat().st_mtime_ns, p.stat().st_size) for p in paths}
second = export()
assert second['changed'] == []
assert second['generation'] == first['generation']
assert all((p.stat().st_mtime_ns,p.stat().st_size)==value for p,value in before.items())
plan = json.loads((DEFAULT/'compiler-inputs.json').read_text())
assert (DEFAULT/plan['generationFile']).read_text() == plan['generation']+'\n'
assert any(m['prefix']=='/learn' for m in plan['mounts'])
assert any(m['prefix']=='/reference' for m in plan['mounts'])
report = {'checks':['exact exported bytes','no page compilation','unchanged files retain mtimes','compiler output untouched','completed generation marker','Learn/Reference mounts'], 'routes':first['routes'], 'sourceFiles':len(inventory)}
(ROOT/'build/native-build-optimization/source-project-proof.json').write_text(json.dumps(report,indent=2)+'\n')
print('PASS',len(report['checks']),'source-project checks')

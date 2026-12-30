#!/usr/bin/env python3
"""Actual source-only website export: stable inputs and intact compiler outputs."""
from pathlib import Path
import hashlib
import json
import os
import sys
import tempfile
from unittest.mock import patch
sys.path.insert(0,str(Path(__file__).resolve().parents[1]/'website'))
from buildtools.source_project import ROOT, DEFAULT, export, inputs, watch_inputs, write_changed
import buildtools.source_project as producer
from generate import snapshot, observe, content_edit

source_files=inputs(); export_cache={}
first = export(source_inputs=source_files, cache=export_cache, tasks=True)
inventory = json.loads((DEFAULT/'.producer-files.json').read_text())['files']
assert first['pagesCompiled'] == first['nativeRenderersRun'] == 0
assert first['routes'] > 0
assert not any(p.startswith('build/gandr/') for p in inventory)
assert 'website/routes/index.gsx' in inventory
assert 'website/routes/demos/keyed-checkbox.gsx' in inventory
assert 'website/routes/demos/modules.gsx' not in inventory
assert not any(p.startswith(('build/isolated-previews/enum-callback/', 'build/isolated-previews/record-text-arguments/')) for p in inventory)
assert 'website/visualizations/async-execution.gsx' in inventory
assert 'docs/reference/signal.md' in inventory
assert not any(name.startswith(('docs/design/','docs/roadmap/','build/site-capabilities/roadmap-pages/')) for name in inventory)
assert 'docs/design/burndown.md' in watch_inputs()
assert not any(m['prefix']=='/roadmap' for m in json.loads((DEFAULT/'compiler-inputs.json').read_text())['mounts'])
assert 'build/site-examples/source-map/example_sources.goose' in inventory
for relative, expected in inventory.items():
    assert hashlib.sha256((DEFAULT/relative).read_bytes()).hexdigest() == expected, relative
paths = [DEFAULT/p for p in inventory]
paths += [DEFAULT/'compiler-inputs.json', DEFAULT/'source-generation', DEFAULT/'build.goose']
# The source producer must not touch native compiler outputs, even on a no-op.
native = DEFAULT/'build/gandr/native'
if native.exists(): paths.append(native)
before = {p:(p.stat().st_mtime_ns, p.stat().st_size) for p in paths}
read_bytes=Path.read_bytes
observed={source_files['docs/reference/signal.md'], DEFAULT/'docs/reference/signal.md'}
reads=[]
def counted(path):
    if path in observed:reads.append(str(path))
    return read_bytes(path)
with patch.object(Path, 'read_bytes', counted):
    second = export(source_inputs=source_files, cache=export_cache, tasks=True)
assert not reads and second['reusedFiles']>3000
assert second['preparation']=={'routes':False, 'sitemap':False, 'includeSelection':False}
assert second['changed'] == []
assert second['generation'] == first['generation']
assert all((p.stat().st_mtime_ns,p.stat().st_size)==value for p,value in before.items())
plan = json.loads((DEFAULT/'compiler-inputs.json').read_text())
assert (DEFAULT/plan['generationFile']).read_text() == plan['generation']+'\n'
assert any(m['prefix']=='/learn' for m in plan['mounts'])
assert any(m['prefix']=='/reference' for m in plan['mounts'])
report = {'checks':['exact exported bytes','no page compilation','unchanged files retain mtimes','compiler output untouched','completed generation marker','Learn/Reference mounts'], 'routes':first['routes'], 'sourceFiles':len(inventory)}
report['checks'].append('warm export reuses verified files without rereading unchanged Markdown or its copy')
with tempfile.TemporaryDirectory(dir=ROOT/'build') as temporary:
    folder=Path(temporary); output=folder/'output'; cache={}
    doc=folder/'signal.md'; doc.write_text('first')
    css=folder/'site.css'; css.write_text('first CSS')
    asset=folder/'asset.txt'; asset.write_text('remove me')
    selected={'docs/reference/signal.md':doc, 'website/site.css':css, 'website/public/asset.txt':asset}
    initial=export(output,source_inputs=selected,cache=cache)
    write_changed(doc,b'second')
    del selected['website/public/asset.txt']
    added=folder/'preview.gsx'; added.write_text('new generated preview')
    selected['build/doc-examples/previews/probe.gsx']=added
    # Changed or missing output copies must not reuse a prior receipt.
    write_changed(output/'website/site.css',b'corrupt CSS')
    changed=export(output,source_inputs=selected,cache=cache)
    assert set(changed['changed'])==set(selected)|{'website/public/asset.txt'}
    assert not (output/'website/public/asset.txt').exists()
    assert (output/'docs/reference/signal.md').read_bytes()==b'second'
    assert (output/'website/site.css').read_bytes()==b'first CSS'
    assert changed['generation']!=initial['generation']
    write_changed(css,b'second CSS')
    css_only=export(output,source_inputs=selected,cache=cache)
    assert css_only['changed']==['website/site.css'] and css_only['reusedFiles']==2
    assert css_only['generation']==changed['generation']
    assert 'website/public/asset.txt' not in cache['files']
    prior=dict(cache); write_changed(doc,b'third')
    original=producer._export_source
    def concurrent(relative,*args):
        result=original(relative,*args)
        if relative=='website/site.css':write_changed(doc,b'changed during export')
        return result
    with patch.object(producer,'_export_source',concurrent):
        try:export(output,source_inputs=selected,cache=cache)
        except ValueError as error:assert 'changed before generation completed' in str(error)
        else:raise AssertionError('concurrent source mutation was published')
    assert cache==prior and (output/'source-generation').read_text()=='pending\n'
report['checks'].append('incremental edits/additions/deletions, copy repair, CSS generation and concurrent-mutation fence')
# A declared dirty batch processes only the changed copy. Route discovery and
# include selection stay untouched when prose has the same example references.
from buildtools.generation_tasks import WatchTasks
from buildtools.page_dependencies import request_for
with tempfile.TemporaryDirectory(dir=ROOT/'build') as temporary:
    folder=Path(temporary);doc=folder/'signal.md';css=folder/'site.css'
    doc.write_text('one');css.write_text('body{}')
    files={'docs/reference/signal.md':doc,'website/site.css':css}
    output=folder/'output'; cache={}; graph=WatchTasks();graph.begin([])
    baseline=export(output,source_inputs=files,cache=cache,tasks=True,graph=graph)
    doc.write_text('two');graph.begin([doc])
    with patch.object(producer.subprocess,'run',side_effect=AssertionError('unchanged route topology invoked a process')):
        changed=export(output,source_inputs=files,cache=cache,tasks=True,changes=['docs/reference/signal.md'],graph=graph)
    assert changed['processedFiles']==1 and changed['changed']==['docs/reference/signal.md']
    assert changed['preparation']=={'routes':False,'sitemap':False,'includeSelection':False}
    assert (output/'docs/reference/signal.md').read_text()=='two'
    (output/'website/site.css').write_text('damaged')
    repairs=producer.changed_outputs(output,cache);assert repairs=={'website/site.css'}
    graph.begin(ROOT/name for name in repairs)
    fixed=export(output,source_inputs=files,cache=cache,tasks=True,changes=repairs,graph=graph)
    assert fixed['processedFiles']==1 and (output/'website/site.css').read_text()=='body{}'
    # A removed file changes topology; the existing full discovery task runs.
    removed=files.pop('docs/reference/signal.md'); graph.begin([removed],structural=True)
    topology=export(output,source_inputs=files,cache=cache,tasks=True,changes=['docs/reference/signal.md'],graph=graph)
    assert topology['preparation']['routes'] and not (output/'docs/reference/signal.md').exists()
    # Only explicit Markdown reference changes alter selection declarations.
    page=folder/'page.md';page.write_text('# Heading\n:::example ExampleCounterPlayer\n')
    rows=[{'path':'/private','file':str(page)}];references={}
    first=request_for(ROOT,rows,cache=references)
    page.write_text('# New prose\n:::example ExampleCounterPlayer\n')
    assert request_for(ROOT,rows,cache=references,changed=[str(page)])==first
    page.write_text('# New prose\n:::example ExampleEffectCleanupPlayer\n')
    assert request_for(ROOT,rows,cache=references,changed=[str(page)])!=first
report['checks'].append('dirty graph: one-copy export, no prose-triggered route/include tasks, structural deletion and changed Markdown refs')
with tempfile.TemporaryDirectory(dir=ROOT/'build') as temporary:
    folder=Path(temporary)
    for name in ('page.gsx', 'signal.md', 'site.css'):
        (folder/name).write_text('first')
    def discover():
        return {p.name:p for p in folder.rglob('*') if p.is_file()}
    selected=discover(); cache={}
    before=snapshot(cache,selected)
    assert snapshot(cache,selected)==before
    with patch('generate.inputs', side_effect=discover) as discovery:
        for name in ('page.gsx', 'signal.md', 'site.css'):
            source=folder/name
            # Editors commonly replace a file through an atomic rename.
            replacement=folder/'save.tmp'; replacement.write_text('second')
            stamp=folder.stat(); replacement.replace(source)
            os.utime(folder, ns=(stamp.st_atime_ns, stamp.st_mtime_ns+1_000_000_000))
            prior=selected
            selected,now=observe(cache,selected,before)
            assert selected is prior and now[name]!=before[name]
            assert not discovery.called, 'content/atomic saves must reuse inventory'
            before=now
        # A generator can create previews after the original edit observation.
        previews=folder/'previews'; previews.mkdir()
        added=previews/'added.gsx'; added.write_text('new preview')
        selected,before=observe(cache,selected,before)
        assert discovery.call_count==1 and 'added.gsx' in before
        added.rename(previews/'renamed.gsx')
        selected,before=observe(cache,selected,before)
        assert discovery.call_count==2 and 'renamed.gsx' in before and 'added.gsx' not in before
        (previews/'renamed.gsx').unlink()
        selected,before=observe(cache,selected,before)
        assert discovery.call_count==3 and 'renamed.gsx' not in before
        # Import/generator edits can change closure without adding a file.
        selected,before=observe(cache,selected,before,rediscover=True)
        assert discovery.call_count==4
assert content_edit(['docs/reference/signal.md', 'website/site.css', 'website/visualizations/async-execution.css', 'website/routes/index.gsx'])
assert not content_edit(['website/host/reactor.goose'])
assert not content_edit(['website/examples/catalog.goose'])
report['checks'].append('Markdown/CSS/atomic saves reuse inventory; generated additions, renames, removals and structural edits rediscover')
(ROOT/'build/native-build-optimization/source-project-proof.json').write_text(json.dumps(report,indent=2)+'\n')
print('PASS',len(report['checks']),'source-project checks')

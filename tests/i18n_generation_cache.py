#!/usr/bin/env python3
"""Reuse unchanged message output; invalidate copied inputs and changed output."""
from pathlib import Path
import importlib.util
import json
import shutil
import tempfile

ROOT=Path(__file__).resolve().parents[1]
OUT=ROOT/'build/i18n-generation-cache';OUT.mkdir(parents=True,exist_ok=True)
spec=importlib.util.spec_from_file_location('i18n_build',ROOT/'extensions/i18n/build.py')
module=importlib.util.module_from_spec(spec);spec.loader.exec_module(module)
with tempfile.TemporaryDirectory(prefix='case-',dir=OUT) as temporary:
    root=Path(temporary);package=root/'extensions/i18n'
    for name in ('src','messages'):shutil.copytree(ROOT/'extensions/i18n'/name,package/name)
    shutil.copyfile(ROOT/'extensions/i18n/catalog.json',package/'catalog.json')
    module.PACKAGE=package;module.OUTPUT=root/'build/packages/i18n'
    original=module.run;calls=[]
    def run(command):
        if command[0]==module.OUTPUT/'generate':calls.append('generate')
        original(command)
    module.run=run
    module.build(generate_only=True);assert calls==['generate']
    generated=module.OUTPUT/'messages.goose';manifest=module.OUTPUT/'manifest.json'
    expected=generated.read_bytes();stamps=(generated.stat().st_mtime_ns,manifest.stat().st_mtime_ns)
    module.build(generate_only=True);assert calls==['generate']
    assert stamps==(generated.stat().st_mtime_ns,manifest.stat().st_mtime_ns)
    source=next((package/'messages').glob('*.json'));source.write_bytes(source.read_bytes()+b'\n')
    module.build(generate_only=True);assert calls==['generate']*2 and generated.read_bytes()==expected
    generated.write_text('corrupt generated output')
    module.build(generate_only=True);assert calls==['generate']*3 and generated.read_bytes()==expected
    (OUT/'proof.json').write_text(json.dumps({'passed':True,'coldGeneratorRuns':1,'warmGeneratorRuns':0,'inputChangeRegenerates':True,'corruptOutputRegenerates':True,'unchangedMtimes':True},indent=2)+'\n')
print('PASS i18n generation reuse, stable output times, input invalidation and corrupt-output recovery')

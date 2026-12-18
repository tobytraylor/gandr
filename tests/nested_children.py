#!/usr/bin/env python3
"""Focused native lifecycle check for nested Show ownership."""
from pathlib import Path
import json, subprocess
ROOT=Path(__file__).resolve().parents[1]
OUT=ROOT/'build/async-core-batch/children'
subprocess.run(['python3',str(ROOT/'scripts/build-nested-children.py')],cwd=ROOT,check=True)
native=subprocess.check_output([str(OUT/'nested_conformance')],cwd=ROOT,text=True)
for marker in ('PASS nested parent is inactive without child work','PASS nested child dispatches after parent mount','PASS nested child retires with its own selector','PASS hiding parent retires nested work'):
    assert marker in native, marker
(OUT/'nested-checks.json').write_text(json.dumps({'checks':native.strip().splitlines(),'fullSuiteRun':False},indent=2)+'\n')
subprocess.run(['node',str(ROOT/'tests/nested_children.mjs')],cwd=ROOT,check=True)
print('nested async-child lifecycle checks passed')

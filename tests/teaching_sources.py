#!/usr/bin/env python3
"""Teaching-source readability and complete-sample separation, not a GSX parser."""
from pathlib import Path
import re,json
ROOT=Path(__file__).resolve().parents[1]
folders=['examples/reactivity','examples/async','examples/async_records','examples/server_functions','website/snippets']
files=sorted({p for folder in folders for p in (ROOT/folder).rglob('*.gsx') if re.search(r'return\s*\(\s*<',p.read_text())})
# No current teaching GSX lesson is about CSS; add a documented exception when
# a future styling lesson explicitly teaches presentation attributes.
for file in files:
    assert not re.search(r'<[A-Za-z][^<>]*?\s(?:class|id)\s*=(?!=)',file.read_text(),re.S),str(file.relative_to(ROOT))
sample=ROOT/'examples/apps/todo/App.gsx';assert 'class=' in sample.read_text()
manifest=json.loads((ROOT/'build/sample-downloads/manifest.json').read_text())
assert any(f['path']=='examples/apps/todo/style.css' for f in manifest['files'])
report={'scope':'Current authored teaching GSX omits incidental presentation attributes; complete ToDo source/style remains intact. No stylesheet-performance claim.','teachingFiles':len(files),'samplesRetainStyles':True,'fullSuiteRun':False}
(ROOT/'build/teaching-source-checks.json').write_text(json.dumps(report,indent=2)+'\n');print(len(files),'teaching GSX sources checked; full sample styles preserved')

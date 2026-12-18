#!/usr/bin/env python3
"""Check public reader copy on the running reserved site; source/code bytes stay exact."""
from pathlib import Path
from html.parser import HTMLParser
import json
import re
import urllib.request

root=Path(__file__).resolve().parents[1]
class Reader(HTMLParser):
    def __init__(self):
        super().__init__(convert_charrefs=True)
        self.skip=0
        self.text=[]
        self.links=[]
    def handle_starttag(self,tag,attrs):
        if tag in ('pre','code','script','style'): self.skip+=1
        if not self.skip and tag=='a': self.links.extend(v for k,v in attrs if k=='href')
    def handle_endtag(self,tag):
        if tag in ('pre','code','script','style'): self.skip-=1
    def handle_data(self,data):
        if not self.skip:self.text.append(data)

origin='http://127.0.0.1:5575'
plan=json.loads((root/'build/website-source/build/gandr/manifest.json').read_text())
checks=[]
for route in plan['routes']:
    path=route['path']
    if not any(path==prefix or path.startswith(prefix+'/') for prefix in ('/features','/learn','/reference','/extensions')):continue
    reader=Reader();reader.feed(urllib.request.urlopen(origin+path).read().decode())
    assert not re.search(r'\b(?:B\d{3}|R\d{2})\b',' '.join(reader.text)),path+' contains a reader-facing work ID'
    assert not any(re.search(r'/roadmap#(?:B\d{3}|R\d{2})\b',href) for href in reader.links),path+' exposes a work-ID reference'
    checks.append(path)
reader=Reader();reader.feed(urllib.request.urlopen(origin+'/roadmap').read().decode())
assert re.search(r'\bB\d{3}\b',' '.join(reader.text))
assert re.search(r'\bR\d{2}\b',' '.join(reader.text))
report={'routesChecked':checks,'roadmapKeepsStableIds':True,'excludes':'Exact authored Source/code and machine-readable provenance','fullSuiteRun':False,'benchmarksRun':False}
out=root/'build/reader-copy-review';out.mkdir(parents=True,exist_ok=True)
(out/'checks.json').write_text(json.dumps(report,indent=2)+'\n')
print(len(checks),'public reader-copy routes pass; roadmap IDs retained')

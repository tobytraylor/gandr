#!/usr/bin/env python3
"""Render the real README with the website's pinned Goose Markdown package."""
from pathlib import Path
from html.parser import HTMLParser
import hashlib
import json
import subprocess

ROOT = Path(__file__).resolve().parents[1]
OUT = ROOT / 'build/readme-render'
OUT.mkdir(parents=True, exist_ok=True)
vendor = ROOT / 'website/host/third_party/goose-markdown'
pin = json.loads((vendor / 'UPSTREAM.json').read_text())
for name, sha in pin['files'].items():
    assert hashlib.sha256((vendor / name).read_bytes()).hexdigest() == sha, name

source = '''import std;
import os;
import project_readme from "../../website/host/readme";
import markdown from "../../website/host/third_party/goose-markdown";
fn main() {
    var source: u8[>..] = []; assert(read_file("README.md", source));
    var html: u8[>..] = []; project_readme::render(html, source);
    assert(write_file("build/readme-render/readme.html", html));
    var sample: u8[>..] = [];
    project_readme::render(sample, "| Name | Value |\\n| --- | ---: |\\n| **count** | `2` |\\n\\n<script>alert(1)</script>\\n\\n[Signals](docs/reference/signal.md#signals) [Source](examples/app.gsx) [Site](https://example.com) [Top](#top)");
    assert(write_file("build/readme-render/sample.html", sample));
}
'''
(OUT / 'main.goose').write_text(source)
with (OUT / 'native.log').open('w') as log:
    subprocess.run([str(ROOT / 'scripts/goose'), 'build', '--debug', '-o',
                    str(OUT / 'native'), str(OUT / 'main.goose')], cwd=ROOT,
                   stdout=log, stderr=subprocess.STDOUT, check=True)
    subprocess.run([str(OUT / 'native')], cwd=ROOT, stdout=log,
                   stderr=subprocess.STDOUT, check=True)


class Document(HTMLParser):
    def __init__(self, html):
        super().__init__()
        self.tags = []
        self.links = []
        self.feed(html)

    def handle_starttag(self, tag, attrs):
        self.tags.append(tag)
        if tag == 'a':
            self.links.append(dict(attrs)['href'])


html = (OUT / 'readme.html').read_text()
doc = Document(html)
assert doc.tags.count('table') == 5
assert doc.tags.count('th') == 11
assert doc.tags.count('tr') == 92
assert not any(link.startswith(('docs/', 'examples/', 'packages/')) for link in doc.links)
assert 'https://github.com/tobytraylor/gandr/blob/main/docs/design/task-api.md' in doc.links
assert '/learn/installation' in doc.links
sample = (OUT / 'sample.html').read_text()
parsed = Document(sample)
assert parsed.tags.count('table') == 1 and 'strong' in parsed.tags and 'code' in parsed.tags
assert 'script' not in parsed.tags and '&lt;script&gt;' in sample
assert parsed.links == ['/reference/signal#signals',
                        'https://github.com/tobytraylor/gandr/blob/main/examples/app.gsx',
                        'https://example.com', '#top']
report = {'sourceSha256': hashlib.sha256((ROOT / 'README.md').read_bytes()).hexdigest(),
          'tables': 5, 'headers': 11, 'rows': 92, 'pinnedVendorFiles': len(pin['files']),
          'escapedRawHtml': True, 'relativeLinksResolved': True, 'fullSuiteRun': False}
(OUT / 'proof.json').write_text(json.dumps(report, indent=2) + '\n')
print('PASS real README tables, inline markup, links, escaped HTML and pinned vendor hashes')

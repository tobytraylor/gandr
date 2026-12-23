#!/usr/bin/env python3
"""Execute the website's Goose sitemap generator against canonical route input."""
from pathlib import Path
import hashlib
import json
import subprocess
import sys
import xml.etree.ElementTree as ET

ROOT = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(ROOT))
from website.buildtools.sitemap import generate

OUT = ROOT / 'build/website-sitemap-proof'
OUT.mkdir(parents=True, exist_ok=True)
PLAN = OUT / 'routes.json'
PLAN.write_text(json.dumps({'routes': [{'path': p} for p in [
    '/', '/community', '/learn', '/reference/signal', '/learn/café',
    '/community', '/new-page', '/samples', '/samples/todo', '/demos/counter',
    '/_docs/previews/counter', '/source/components', '/docs', '/performance',
]]}))
generate(PLAN, OUT)
namespace = {'s': 'http://www.sitemaps.org/schemas/sitemap/0.9'}
def locations():
    tree = ET.parse(OUT / 'sitemap.xml')
    assert tree.getroot().tag == '{'+namespace['s']+'}urlset'
    return [node.text for node in tree.findall('s:url/s:loc', namespace)]
urls = locations()
assert urls == [
    'https://gandr.dev/', 'https://gandr.dev/community',
    'https://gandr.dev/learn', 'https://gandr.dev/learn/caf%C3%A9',
    'https://gandr.dev/new-page',
    'https://gandr.dev/readme', 'https://gandr.dev/reference/signal',
    'https://gandr.dev/samples/todo',
], urls
assert 'lastmod' not in (OUT / 'sitemap.xml').read_text()
assert 'Sitemap: https://gandr.dev/sitemap.xml\n' in (OUT / 'robots.txt').read_text()
before = {name: ((OUT/name).stat().st_mtime_ns, (OUT/name).read_bytes())
          for name in ['sitemap.xml', 'robots.txt']}
generate(PLAN, OUT)
assert all((OUT/name).stat().st_mtime_ns == stamp and (OUT/name).read_bytes() == data
           for name, (stamp, data) in before.items())
PLAN.write_text(json.dumps({'routes': [{'path': '/learn/new-page'}]}))
generate(PLAN, OUT)
assert 'https://gandr.dev/learn/new-page' in locations()
assert 'https://gandr.dev/community' not in locations()

report = {'passed': True, 'fixtureUrls': len(urls), 'unicodePathEncoded': True,
          'canonicalOnly': True, 'unchangedMtimesPreserved': True,
          'addRemoveReflected': True, 'robotsSitemapDeclared': True,
          'generatorSha256': hashlib.sha256((ROOT/'website/buildtools/sitemap.goose').read_bytes()).hexdigest()}
(OUT/'report.json').write_text(json.dumps(report, indent=2)+'\n')
print('PASS website sitemap: XML/absolute URLs, Unicode, canonical filtering, route changes and stable outputs')

#!/usr/bin/env python3
"""Prerender a built website and its linked assets through its native renderer.

This is website contributor tooling, not a second application compiler. It uses
the actual completed HTML/resumption images and records the captured generation.
"""
from pathlib import Path, PurePosixPath
from html.parser import HTMLParser
from urllib.parse import urljoin, urlsplit, unquote
from urllib.request import Request, urlopen
from concurrent.futures import ThreadPoolExecutor
import argparse
import hashlib
import json
import re
import shutil
import mimetypes
from html import escape
from policy import CODE_ONLY, notice, code_only_controls

ROOT = Path(__file__).resolve().parents[2]
DYNAMIC = {'/demos/compiler-streaming', '/demos/loading-streaming', '/server-actions/state'}
# The shared collection bridge lazily imports these helpers beside itself.
ASSET_ALIASES = {'/apps/todo/task-bridge.js': '/task-bridge.js',
                 '/apps/todo/stream-clock.js': '/stream-clock.js'}
NOTICES = {'/LICENSE': 'LICENSE', '/NOTICE': 'NOTICE',
           '/graphics/NOTICE': 'website/public/graphics/NOTICE',
           '/graphics/shared/vendor/THREE-LICENSE': 'website/public/graphics/shared/vendor/THREE-LICENSE',
           '/vendor/LICENSE': 'packages/browser/vendor/LICENSE',
           '/vendor/lucide/LICENSE': 'packages/browser/vendor/lucide/LICENSE',
           '/OCTICONS-LICENSE': 'website/public/OCTICONS-LICENSE',
           '/TABLER-LICENSE': 'website/public/TABLER-LICENSE'}
DEV_SCRIPT = re.compile(rb'<script\b[^>]*\bsrc=["\']/(?:__gandr[^"\']*|dev-watch\.js|dev-css\.js)["\'][^>]*>\s*</script>', re.I)


class Links(HTMLParser):
    def __init__(self):
        super().__init__(); self.links = []; self.scripts = []; self.in_script = False

    def handle_starttag(self, tag, attrs):
        if tag == 'script':
            attributes = dict(attrs)
            self.in_script = not attributes.get('src') and attributes.get('type', 'module') in {'module', 'text/javascript'}
        for name, value in attrs:
            if value and name in {'src', 'href', 'data-wasm', 'data-fragment-url', 'data-illustration-source'}:
                self.links.append(value)

    def handle_data(self, data):
        if self.in_script: self.scripts.append(data)

    def handle_endtag(self, tag):
        if tag == 'script': self.in_script = False


def script_links(text):
    modules = re.findall(r'''(?:\bfrom\s*|\bimport\s*(?:\(\s*)?)["']([^"']+)["']''', text)
    assets = re.findall(r'''["']((?:\.{1,2}/|/)[^"'\s{}$]+\.(?:wasm|json|css|js))["']''', text)
    return [value for value in modules+assets if value.startswith(('.', '/'))]


def registered_files(destination, entries):
    """Include the native host's exact published-data allowlist and notices."""
    files = {path: (source, 'text/plain') for path, source in NOTICES.items()}
    catalog = json.loads((ROOT/'build/benchmark-site/index.json').read_text())
    for path, source in catalog['assets'].items():
        if not path.startswith('/benchmarks/') or '..' in PurePosixPath(path).parts:
            raise ValueError('Invalid published benchmark URL')
        files[path] = (source, mimetypes.guess_type(path)[0] or 'text/plain')
    by_path = {entry['path']: entry for entry in entries}
    for path, (source, mime) in files.items():
        original = (ROOT/source).resolve()
        if not original.is_relative_to(ROOT): raise ValueError('Published asset outside project')
        data = original.read_bytes(); relative = path.lstrip('/')
        target = destination/relative; target.parent.mkdir(parents=True, exist_ok=True); target.write_bytes(data)
        by_path[path] = {'path': path, 'file': relative, 'mime': mime, 'bytes': len(data),
                         'sha256': hashlib.sha256(data).hexdigest(), 'source': source}
    return list(by_path.values())


def legacy_example_redirects(project):
    legacy_redirects = {}
    examples_manifest = project / 'build/site-examples/manifest.json'
    if examples_manifest.is_file():
        for entry in json.loads(examples_manifest.read_text()).get('examples', []):
            if not entry.get('chapter') or not entry.get('path'):
                continue
            old = entry['path']
            owner = '/learn/examples/' + entry['chapter']
            legacy_redirects[old] = owner + '#' + old.rsplit('/', 1)[-1]
            legacy_redirects['/source/page' + old] = '/source/page' + owner.split('#', 1)[0]
    return legacy_redirects

def legacy_redirect_document(destination):
    target = escape(destination, quote=True)
    return ('<!doctype html><meta charset="utf-8"><title>Moved example</title>'
            '<link rel="canonical" href="' + target + '">'
            '<meta http-equiv="refresh" content="0;url=' + target + '">'
            '<p>This example is now part of a fuller walkthrough. '
            '<a href="' + target + '">Continue to the walkthrough</a>.</p>').encode()


def export(project, origin, destination, resume=False):
    project = project.resolve(); destination = destination.resolve()
    if urlsplit(origin).hostname not in {'localhost', '127.0.0.1'}:
        raise ValueError('Prerender origin must be the local Gandr build')
    port = urlsplit(origin).port
    if port not in range(5575, 5600):
        raise ValueError('Prerender requires a reserved Gandr port')
    manifest = project / 'build/gandr/manifest.json'
    before = manifest.read_bytes()
    generation_file = project / 'source-generation'
    generation = generation_file.read_bytes()
    routes = json.loads(before)['routes']
    legacy_redirects = legacy_example_redirects(project)
    staging = destination.with_name(destination.name + '.staging')
    cached = {}
    if resume:
        previous = json.loads((staging.parent/'export-report.json').read_text())
        if previous['generation'] != generation.decode().strip() or previous['routeManifestSha256'] != hashlib.sha256(before).hexdigest():
            raise ValueError('Cannot resume a different compiler generation')
        if previous.get('policySha256') != hashlib.sha256((ROOT/'website/cloudflare/policy.py').read_bytes()).hexdigest():
            raise ValueError('Cannot resume a different capability policy')
        for entry in previous['files']:
            candidate = (staging/entry['file']).resolve()
            if not candidate.is_relative_to(staging) or not candidate.is_file(): raise ValueError('Invalid cached asset')
            if hashlib.sha256(candidate.read_bytes()).hexdigest() != entry['sha256']: raise ValueError('Cached asset changed')
            cached[entry['path']] = entry
    elif staging.exists():
        raise ValueError('Prior staging directory exists; inspect before removing: ' + str(staging))
    staging.mkdir(parents=True, exist_ok=resume)
    queue = {'/', '/readme', '/source/components', '/_gandr/route-assets.json',
             '/site.css', '/preview-layout.css', '/gandr-stream.js', '/solid-bridge.js',
             '/compiler-streaming.wasm', '/loading-streaming.wasm',
             '/sitemap.xml', '/robots.txt'}
    queue.update(r['path'] for r in routes)
    queue.update('/source/page' + r['path'] for r in routes)
    # Supporting Learn cases are no longer compiled as individual route
    # wrappers.  Keep their historical URLs in the static export: the native
    # server canonicalizes them, while the exporter emits tiny compatibility
    # redirects, preserving old links without restoring 25 page compiles.
    queue.update(legacy_redirects)
    seen = set(); entries = []; failures = []

    def link(base, target):
        if not target or target.startswith(('#', 'mailto:', 'javascript:', 'data:')):
            return
        url = urlsplit(urljoin(origin + base, target))
        if url.netloc != urlsplit(origin).netloc or url.scheme not in {'http', 'https'}:
            return
        path = url.path
        if path.startswith(('/__gandr', '/_gsx/', '/_gandr/auth/')) or path in {'/stats', '/health'}:
            return
        if path not in seen:
            queue.add(path)

    def capture(path):
        if path in CODE_ONLY:
            return path, 'text/html', notice(path), None
        if path in legacy_redirects:
            return path, 'text/html', legacy_redirect_document(legacy_redirects[path]), None
        if path in cached:
            entry = cached[path]
            return path, entry['mime'], (staging/entry['file']).read_bytes(), None
        try:
            with urlopen(Request(origin + ASSET_ALIASES.get(path, path), headers={'Accept': '*/*'}), timeout=30) as response:
                data = response.read(25 * 1024 * 1024 + 1)
                if len(data) > 25 * 1024 * 1024:
                    raise ValueError('Exceeds Cloudflare per-asset limit')
                return path, response.headers.get_content_type(), data, None
        except Exception as error:
            return path, '', b'', str(error)

    with ThreadPoolExecutor(max_workers=4) as pool:
        while queue:
            batch = sorted(queue - seen); queue.clear()
            if not batch:
                break
            seen.update(batch)
            for path, mime, data, error in pool.map(capture, batch):
                if error:
                    failures.append({'path': path, 'error': error}); continue
                if mime == 'text/html':
                    data = DEV_SCRIPT.sub(b'', data)
                    if path not in cached and re.search(rb'<iframe\b[^>]*\bsrc="/(?:auth-app|auth-reads|database-reads)"', data):
                        data = code_only_controls(data)
                    # Highlighted code has many span tags but only its real
                    # source-navigation anchors contribute dependencies. Keep
                    # those anchors; skip lexical decoration in the parser.
                    markup = re.sub(r'<pre\b[^>]*>.*?</pre>',
                        lambda match: re.match(r'<pre\b[^>]*>', match[0])[0] +
                            ''.join(re.findall(r'<a\b[^>]*>', match[0])) + '</pre>',
                        data.decode('utf-8'), flags=re.S)
                    parser = Links(); parser.feed(markup)
                    for value in parser.links: link(path, value)
                    for script in parser.scripts:
                        for value in script_links(script): link(path, value)
                elif mime in {'text/javascript', 'application/javascript'}:
                    text = data.decode('utf-8')
                    for value in script_links(text): link(path, value)
                elif mime == 'text/css':
                    for value in re.findall(r'''url\(\s*["']?([^\s"')]+)''', data.decode('utf-8')):
                        link(path, value)
                # Streaming pages remain dynamic; their assets are still captured.
                if path in DYNAMIC:
                    continue
                decoded = unquote(path)
                parts = PurePosixPath(decoded).parts
                if '..' in parts or '\\' in decoded or '\0' in decoded:
                    raise ValueError('Unsafe exported path: ' + path)
                relative = path.lstrip('/')
                if mime == 'text/html': relative = relative.rstrip('/') + '/index.html'
                relative = relative.lstrip('/')
                target = staging / relative
                target.parent.mkdir(parents=True, exist_ok=True)
                target.write_bytes(data)
                entries.append({'path': path, 'file': relative, 'mime': mime,
                                'bytes': len(data), 'sha256': hashlib.sha256(data).hexdigest()})
            print('Captured', len(entries), 'static files;', len(queue - seen), 'dependencies remaining', flush=True)
    entries = registered_files(staging, entries)
    report = {'format': 1, 'generation': generation.decode().strip(),
              'routeManifestSha256': hashlib.sha256(before).hexdigest(),
              'files': entries, 'dynamic': sorted(DYNAMIC), 'codeOnly': CODE_ONLY, 'assetAliases': ASSET_ALIASES,
              'policySha256': hashlib.sha256((ROOT/'website/cloudflare/policy.py').read_bytes()).hexdigest(),
              'failures': failures}
    (staging.parent / 'export-report.json').write_text(json.dumps(report, indent=2) + '\n')
    if failures:
        raise ValueError('Export incomplete; failed URLs retained in export-report.json')
    if manifest.read_bytes() != before or generation_file.read_bytes() != generation:
        raise ValueError('Compiler generation changed during prerender; staging not published')
    backup = destination.with_name(destination.name + '.previous')
    if backup.exists(): raise ValueError('Prior export backup exists')
    if destination.exists(): destination.rename(backup)
    try: staging.rename(destination)
    except Exception:
        if backup.exists(): backup.rename(destination)
        raise
    if backup.exists(): shutil.rmtree(backup)
    return report


if __name__ == '__main__':
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--project', type=Path, required=True)
    parser.add_argument('--origin', default='http://127.0.0.1:5575')
    parser.add_argument('--output', type=Path, default=ROOT / 'build/cloudflare/assets')
    parser.add_argument('--resume', action='store_true', help='Reuse byte-verified staging from this exact generation/policy')
    args = parser.parse_args()
    report = export(args.project, args.origin, args.output, args.resume)
    print('Exported', len(report['files']), 'files;', sum(f['bytes'] for f in report['files']), 'bytes')

"""Website-only deployment capabilities; never rewrite example source code."""
from html import escape
from html.parser import HTMLParser
import re

CODE_ONLY = {
    '/auth-app': 'The email/password provider currently uses native password-hashing workers.',
    '/auth-reads': 'This example requires the native email/password provider and session host.',
    '/database-reads': 'This example currently uses the native SQLite adapter.',
}


def notice(path):
    reason = CODE_ONLY[path]
    return ('<!doctype html><html lang="en"><head><meta charset="utf-8">'
            '<meta name="viewport" content="width=device-width,initial-scale=1">'
            '<title>Code-only example / Gandr</title><link rel="stylesheet" href="/site.css"></head>'
            '<body class="gandr-teaching-preview"><main><h1>Code-only on Cloudflare</h1><p>' +
            escape(reason) + '</p><p>Use the Code tab to inspect the example. '
            'Its native implementation remains available when running Gandr locally. '
            'Cloudflare storage and authentication adapters are not enabled for this deployment.</p></main></body></html>').encode()


class CapabilityMarkup(HTMLParser):
    def __init__(self, text):
        super().__init__(convert_charrefs=False)
        self.text = text; self.lines = [0]
        self.lines.extend(m.end() for m in re.finditer('\n', text))
        self.stack = []; self.tabs = None; self.edits = []; self.patched = set()

    def source_offset(self):
        line, column = self.getpos(); return self.lines[line - 1] + column

    def handle_starttag(self, tag, attrs):
        attributes = dict(attrs)
        if tag == 'div':
            self.stack.append((self.source_offset(), 'example-tabs' in attributes.get('class', '').split()))
        if tag == 'iframe' and attributes.get('src') in CODE_ONLY and self.tabs and self.tabs not in self.patched:
            start, end = self.tabs; self.patched.add(self.tabs)
            block = self.text[start:end]
            block, count = re.subn(r'(<button\b[^>]*)(>Preview</button>)',
                r'\1 disabled title="Native host required">Code only</button>', block)
            if count != 1: raise ValueError('Unrecognized preview controls for ' + attributes['src'])
            block = block.replace('>Open demo ↗</a>', '>Native host required</a>')
            block += '<p class="example-verification">Code-only on this deployment. ' + escape(CODE_ONLY[attributes['src']]) + '</p>'
            self.edits.append((start, end, block))

    def handle_endtag(self, tag):
        if tag == 'div' and self.stack:
            start, tabs = self.stack.pop()
            if tabs: self.tabs = (start, self.source_offset() + len('</div>'))


def code_only_controls(data):
    text = data.decode('utf-8'); parser = CapabilityMarkup(text); parser.feed(text)
    for start, end, replacement in reversed(parser.edits): text = text[:start] + replacement + text[end:]
    return text.encode()

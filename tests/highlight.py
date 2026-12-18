"""Exercise the Goose lexer with source-preservation and markup-boundary cases."""
from html.parser import HTMLParser
import json
from pathlib import Path
import subprocess
import tempfile

ROOT = Path(__file__).resolve().parents[1]
BIN = ROOT/'build/highlight'
subprocess.run([str(ROOT/'scripts/goose'), 'build', '--debug', '-o', str(BIN),
                str(ROOT/'tools/highlight.goose')], cwd=ROOT, check=True)

class Fragment(HTMLParser):
    def __init__(self, html):
        super().__init__(convert_charrefs=True)
        self.text = ''
        self.tokens = []
        self.kind = []
        self.feed(html)
        assert not self.kind

    def handle_starttag(self, tag, attrs):
        assert tag == 'span', tag
        assert len(attrs) == 1 and attrs[0][0] == 'class'
        assert attrs[0][1].startswith('syntax-')
        self.kind.append(attrs[0][1])

    def handle_endtag(self, tag):
        assert tag == 'span' and self.kind
        self.kind.pop()

    def handle_data(self, value):
        self.text += value
        if self.kind:
            self.tokens.append((self.kind[-1], value))

checks = []
def check(name, source, lang='gsx', expected=(), absent=()):
    with tempfile.NamedTemporaryFile(dir=ROOT/'build', suffix='.txt') as f:
        f.write(source.encode()); f.flush()
        html = subprocess.check_output([str(BIN), lang, f.name], text=True)
    fragment = Fragment(html)
    assert fragment.text == source, (name, fragment.text, source)
    for item in expected:
        assert item in fragment.tokens, (name, item, fragment.tokens)
    for item in absent:
        assert item not in fragment.tokens, (name, item)
    checks.append({'name': name, 'passed': True})
    print('PASS highlight:', name)

check('canonical declarations, effects and numeric types',
      'fn Counter(n:i64) { signal count = 12; effect(count) { value => print(value); } }',
      expected=[('syntax-keyword','signal'),('syntax-keyword','effect'),('syntax-type','i64'),('syntax-number','12'),('syntax-function','print')])
check('comments and escaped/triple strings take precedence over code',
      '// signal 42 <Button>\nlet s = "signal \\"quoted\\" <script>"; /* outer /* signal */ end */ let t = """fn\n<main>""";',
      expected=[('syntax-comment','// signal 42 <Button>'),('syntax-comment','/* outer /* signal */ end */'),('syntax-string','"""fn\n<main>"""')],
      absent=[('syntax-keyword','signal'),('syntax-number','42'),('syntax-component','Button')])
check('GSX tags, attributes, expressions and plain child text stay distinct',
      'return (<main title="signal"><Card value={count + 1} /><b>return signal 42 🪿</b>{count}</main>);',
      expected=[('syntax-tag','main'),('syntax-component','Card'),('syntax-attribute','value'),('syntax-number','1')],
      absent=[('syntax-keyword','signal'),('syntax-number','42')])
check('Markdown fences use Goose/GSX lexing and preserve other languages',
      '# Heading\n```gsx\nsignal n = 2;\n```\n~~~goose\nfn main() {}\n~~~\n```js\nconst signal = 3;\n```\n',
      'markdown',expected=[('syntax-keyword','signal'),('syntax-keyword','fn'),('syntax-heading','# Heading\n')],
      absent=[('syntax-keyword','const'),('syntax-number','3')])
check('fences require matching delimiters and closing lines',
      '````gsx\nsignal x = 1;\n```\n```not-a-close\n```\n', 'markdown',
      expected=[('syntax-keyword','signal')])
check('HTML, entities, quotes and Unicode remain inert source',
      '<script>alert("x")</script> &lt;img src=x onerror=alert(1)&gt; café 🪿\n')
check('unknown languages remain escaped plain text', '<img src=x onerror=alert(1)> & signal', 'unknown')
check('unterminated input is displayed without dropping bytes', 'let x = "unfinished & <tag>')
check('nested GSX inside expression resumes the surrounding context',
      '<main>{ready ? <Card value={n} /> : <b>signal</b>}<p>effect</p></main>',
      expected=[('syntax-component','Card'),('syntax-tag','p')],
      absent=[('syntax-keyword','signal'),('syntax-keyword','effect')])
check('native Goose comparisons remain operators', 'let ok = a<b && c>d;', 'goose',
      expected=[('syntax-operator','<'),('syntax-operator','>')], absent=[('syntax-tag','b')])
check('GSX distinguishes compact comparisons from expression-start tags',
      'let ok = a<b; return <p>{count<limit ? count : 0}</p>;',
      expected=[('syntax-operator','<'),('syntax-tag','p')], absent=[('syntax-tag','b'),('syntax-tag','limit')])

(ROOT/'results/highlight-checks.json').write_text(json.dumps({'checks': checks}, indent=2)+'\n')
print(f'{len(checks)} highlight checks passed.')

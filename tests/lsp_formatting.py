#!/usr/bin/env python3
"""Real LSP formatting: the SDK peer formatter, unsaved text and UTF-16 edits."""
from pathlib import Path
import hashlib
import json
import os
import select
import subprocess

ROOT = Path(__file__).resolve().parents[1]
OUT = Path(os.environ.get('GANDR_LSP_TEST_OUTPUT', str(ROOT / 'build/lsp-formatting')))
OUT.mkdir(parents=True, exist_ok=True)
tool = Path(os.environ.get('GANDR_LSP_TEST_TOOL', str(ROOT / 'build/gsxc')))
if not os.environ.get('GANDR_LSP_TEST_TOOL'):
    subprocess.run([str(ROOT / 'scripts/gsxc'), '--lsp'], check=True,
                   stdin=subprocess.DEVNULL, stdout=subprocess.DEVNULL)
formatter = tool.parent / 'gsxfmt'
if not formatter.is_file() and (tool.parent / 'bin/gsxfmt').is_file():
    formatter = tool.parent / 'bin/gsxfmt'
command = [str(tool), 'lsp' if tool.name == 'gandr' else '--lsp']
checks, transcript = [], []
document = OUT / 'unsaved.gsx'
document.write_text('// disk sentinel: formatting must not write here\n')
uri = document.as_uri()
with (OUT / 'stderr.log').open('wb') as log:
    process = subprocess.Popen(command, cwd=OUT, stdin=subprocess.PIPE,
                               stdout=subprocess.PIPE, stderr=log, bufsize=0)
    def send(method, params=None, ident=None):
        message = {'jsonrpc': '2.0', 'method': method}
        if params is not None:
            message['params'] = params
        if ident is not None:
            message['id'] = ident
        body = json.dumps(message, ensure_ascii=False).encode()
        process.stdin.write(f'Content-Length: {len(body)}\r\n\r\n'.encode() + body)
        process.stdin.flush()

    def receive():
        assert select.select([process.stdout], [], [], 8)[0], 'LSP timeout'
        headers = {}
        while True:
            line = process.stdout.readline()
            assert line, 'LSP ended'
            if line in (b'\r\n', b'\n'):
                break
            key, value = line.decode().split(':', 1)
            headers[key.lower()] = value.strip()
        length = int(headers['content-length'])
        body = b''
        while len(body) < length:
            part = process.stdout.read(length - len(body))
            assert part
            body += part
        result = json.loads(body)
        transcript.append(result)
        return result

    def answer(ident):
        while True:
            result = receive()
            if result.get('id') == ident:
                return result

    version = 0
    def change(source):
        global version
        version += 1
        if version == 1:
            send('textDocument/didOpen', {'textDocument': {
                'uri': uri, 'languageId': 'gsx', 'version': version, 'text': source}})
        else:
            send('textDocument/didChange', {'textDocument': {'uri': uri, 'version': version},
                                          'contentChanges': [{'text': source}]})
        while True:
            result = receive()
            if result.get('method') == 'textDocument/publishDiagnostics':
                return result['params']['diagnostics']

    def request(ident, **options):
        send('textDocument/formatting', {'textDocument': {'uri': uri}, 'options': {
            'tabSize': 4, 'insertSpaces': True, **options}}, ident)
        return answer(ident)

    def cli(source, width=4, tabs=False, print_width=80):
        args = [str(formatter), '-', '--stdin-filepath', str(document),
                '--indent-width', str(width), '--print-width', str(print_width)]
        if tabs:
            args.append('--tabs')
        return subprocess.run(args, input=source.encode(), capture_output=True, check=True).stdout.decode()

    try:
        send('initialize', {}, 1)
        assert answer(1)['result']['capabilities']['documentFormattingProvider'] is True
        send('initialized', {})
        checks.append('standard formatting capability')
        source = '// 🦢\r\nfn App(){return <><p>Hello</p><p>World</p></>;} // 😀'
        assert change(source) == []
        edit, = request(2)['result']
        assert edit['newText'] == cli(source)
        assert edit['range'] == {'start': {'line': 0, 'character': 0}, 'end': {
            'line': 1, 'character': len(source.split('\r\n')[1].encode('utf-16-le')) // 2}}
        checks.append('unsaved whole-document edit matches CLI bytes and CRLF/non-BMP UTF-16 end')
        assert change(edit['newText']) == []
        assert request(3)['result'] == []
        checks.append('formatted input returns no edit')
        change(source)
        assert request(4, tabSize=2, insertSpaces=False, printWidth=40)['result'][0]['newText'] == cli(source, 2, True, 40)
        checks.append('standard indent options and bounded printWidth use CLI rules')
        invalid = 'fn App(){return <Missing/>;}\r// 😀'
        assert change(invalid)
        edit, = request(5)['result']
        assert edit['newText'] == cli(invalid)
        assert edit['range']['end'] == {'line': 1, 'character': 5}
        checks.append('structural formatting remains usable despite a semantic error and lone CR')
        change('fn App(){return <p>unterminated')
        assert request(6)['result'] == []
        change(source)
        assert request(7)['result'][0]['newText'] == cli(source)
        checks.append('lexical failure produces no edit; repaired buffer formats')
        assert request(8, tabSize=0)['error']['code'] == -32602
        assert request(9, printWidth=1)['error']['code'] == -32602
        checks.append('unsupported options diagnosed without changing the document')
        send('textDocument/didClose', {'textDocument': {'uri': uri}})
        assert request(10)['result'] == []
        send('shutdown', {}, 11)
        assert answer(11)['result'] is None
        send('exit')
        process.wait(timeout=5)
        assert process.returncode == 0
    finally:
        if process.poll() is None:
            process.kill()
            process.wait()
assert document.read_text() == '// disk sentinel: formatting must not write here\n'
assert not list(OUT.glob('*.wasm')) and not (OUT / 'client.goose').exists()
checks.append('closed document has no edit; disk source and compiler outputs untouched')
(OUT / 'transcript.json').write_text(json.dumps(transcript, indent=2, ensure_ascii=False) + '\n')
(OUT / 'report.json').write_text(json.dumps({'passed': True, 'checks': checks,
    'tool': str(tool), 'toolSha256': hashlib.sha256(tool.read_bytes()).hexdigest(),
    'formatterSha256': hashlib.sha256(formatter.read_bytes()).hexdigest(),
    'fullSuiteRun': False}, indent=2) + '\n')
print('PASS', len(checks), 'native LSP formatting checks')

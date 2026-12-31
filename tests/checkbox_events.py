#!/usr/bin/env python3
"""Focused compile-time rejection checks for the bounded B012 checkbox profile."""
from pathlib import Path
import json
import subprocess
import tempfile

ROOT = Path(__file__).resolve().parents[1]
GSXC = ROOT / 'scripts/gsxc'

def rejected(name, source, message, *extra):
    with tempfile.TemporaryDirectory() as d:
        d = Path(d); src = d / 'case.gsx'
        src.write_text(source)
        result = subprocess.run([str(GSXC), str(src), '--out', str(d / 'out'), *extra], capture_output=True, text=True)
        assert result.returncode == 1, (name, result.returncode, result.stderr)
        assert message in result.stderr, (name, result.stderr)
        print('PASS', name)

def rejected_json(name, source, message, token, *extra):
    with tempfile.TemporaryDirectory() as d:
        d = Path(d); src = d / 'case.gsx'; out = d / 'out'; src.write_text(source)
        out.mkdir(); sentinel = out / 'sentinel'; sentinel.write_text('preserve this output')
        result = subprocess.run([str(GSXC), str(src), '--out', str(out), '--diagnostics', 'json', *extra],
                                capture_output=True, text=True)
        assert result.returncode == 1, (name, result.returncode, result.stdout, result.stderr)
        assert not result.stderr, (name, result.stderr)
        record = json.loads(result.stdout); line = source.splitlines()[0]; column = line.index(token) + 1
        assert record['message'] == message, (name, record)
        assert record['location'] == {'file': str(src), 'line': 1, 'column': column,
                                      'columnUnit': 'unicode-codepoint'}, (name, record)
        assert record['excerpt'] == {'text': line, 'caretColumn': column,
                                     'columnUnit': 'unicode-codepoint'}, (name, record)
        assert {p.relative_to(out): p.read_bytes() for p in out.rglob('*') if p.is_file()} == {Path('sentinel'): b'preserve this output'}, name
        print('PASS', name)

base = 'signal agreed = false;'
rejected('non-checkbox onChange', f'fn App() {{ {base} return (<input type="text" onChange={{(event) => agreed = event.currentTarget.checked}}/>); }}', 'onChange requires a checkbox, radio or single select')
rejected('missing event parameter', f'fn App() {{ {base} return (<input type="checkbox" onChange={{() => agreed = false}}/>); }}', 'expected name')
rejected_json('unknown event member', f'fn App() {{ {base} return (<input type="checkbox" onChange={{(event) => agreed = event.target.checked}}/>); }}', 'event values only expose currentTarget.checked in checkbox handlers', 'target')
rejected_json('unsupported checkbox currentTarget member', f'fn App() {{ {base} return (<input type="checkbox" onChange={{(event) => agreed = event.currentTarget.value}}/>); }}', 'checkbox event targets only expose checked', 'value')
rejected_json('shadowed event parameter', f'fn App() {{ {base} return (<input type="checkbox" onChange={{(agreed) => agreed = agreed.currentTarget.checked}}/>); }}', 'event parameter agreed shadows an existing binding; use a different parameter name', 'agreed) =>')
rejected('event escape', f'fn App() {{ {base} return (<input type="checkbox" onChange={{(event) => agreed = event.currentTarget}}/>); }}', 'requires a bool')
collection = 'struct Entry { key: i64, title: string, ready: bool } fn App() { signal items: Entry[>..] = []; signal agreed = false; return (<input type="checkbox" onChange={(event) => agreed = event.currentTarget.checked}/>); }'
rejected('valid collection profile rejects checkbox', collection, 'unsupported attribute onChange', '--collections', '--support', str(ROOT / 'packages/runtime/collections/checks-data.goose'))

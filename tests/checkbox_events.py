#!/usr/bin/env python3
"""Focused compile-time rejection checks for the bounded B012 checkbox profile."""
from pathlib import Path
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

base = 'signal agreed = false;'
rejected('non-checkbox onChange', f'fn App() {{ {base} return (<input type="text" onChange={{(event) => agreed = event.currentTarget.checked}}/>); }}', 'only on input type="checkbox"')
rejected('missing event parameter', f'fn App() {{ {base} return (<input type="checkbox" onChange={{() => agreed = false}}/>); }}', 'expected name')
rejected('unknown event member', f'fn App() {{ {base} return (<input type="checkbox" onChange={{(event) => agreed = event.target.checked}}/>); }}', 'only expose currentTarget.checked')
rejected('event escape', f'fn App() {{ {base} return (<input type="checkbox" onChange={{(event) => agreed = event.currentTarget}}/>); }}', 'requires a bool')
rejected('async-view checkbox', f'fn App() {{ {base} return (<input type="checkbox" onChange={{(event) => agreed = event.currentTarget.checked}}/>); }}', 'not supported in the async-view profile', '--async-view', '--functions', str(ROOT / 'examples/async/Parallel.gsx'), '--support', str(ROOT / 'examples/async/capabilities.goose'))
collection = 'struct Entry { key: i64, title: string, ready: bool } fn App() { signal items: Entry[>..] = []; signal agreed = false; return (<input type="checkbox" onChange={(event) => agreed = event.currentTarget.checked}/>); }'
rejected('valid collection profile rejects checkbox', collection, 'unsupported attribute onChange', '--collections', '--support', str(ROOT / 'packages/runtime/collections/checks-data.goose'))

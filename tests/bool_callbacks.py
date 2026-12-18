#!/usr/bin/env python3
"""Compile-time contract checks for bool props and typed bool callbacks."""
from pathlib import Path
import subprocess, tempfile

ROOT = Path(__file__).resolve().parents[1]
GSXC = ROOT / 'scripts/gsxc'
GOOD = '''fn Toggle<onChange: fn(bool)>(active: bool) { return (<input type="checkbox" checked={active} onChange={(event) => onChange(event.currentTarget.checked)}/>); }
fn App() { signal active = false; fn setActive(value: bool) { active = value; } return (<Toggle active={active} onChange={setActive}/>); }
'''
def compile_case(name, source, expected=0, fragment=None):
    with tempfile.TemporaryDirectory() as d:
        d = Path(d); p = d / 'case.gsx'; p.write_text(source)
        result = subprocess.run([str(GSXC), str(p), '--out', str(d / 'out'), '--namespace', 'bool_callback_case'], capture_output=True, text=True)
        assert result.returncode == expected, (name, result.returncode, result.stderr)
        if fragment:
            assert fragment in result.stderr, (name, result.stderr)
        if expected: print('PASS', name, result.stderr.strip())
        else: print('PASS', name)
compile_case('bool prop and fn(bool) callback', GOOD)
compile_case('i64 value rejected for bool prop', GOOD.replace('signal active = false;', 'signal active = 1;').replace('active = value;', 'active = false;'), 1)
compile_case('bool value rejected for i64 prop', GOOD.replace('fn Toggle<onChange: fn(bool)>(active: bool)', 'fn Toggle<onChange: fn(bool)>(active: i64)').replace('signal active = false;', 'signal active = false;'), 1)
compile_case('bool callback rejects i64 owner handler', GOOD.replace('fn setActive(value: bool)', 'fn setActive(value: i64)').replace('active = value;', 'active = false;'), 1)
compile_case('i64 callback rejects bool owner handler', GOOD.replace('fn Toggle<onChange: fn(bool)>', 'fn Toggle<onChange: fn(i64)>'), 1)
compile_case('bool prop remains read-only', GOOD.replace('return (<input type="checkbox" checked={active} onChange={(event) => onChange(event.currentTarget.checked)}/>);', 'return (<button onClick={() => active = true}/>);'), 1)
FORWARD = '''fn Toggle<onChange: fn(bool)>(active: bool) { return (<input type="checkbox" checked={active} onChange={(event) => onChange(event.currentTarget.checked)}/>); }
fn Forward<onChange: fn(bool)>(active: bool) { return (<Toggle active={active} onChange={onChange}/>); }
fn App() { signal active = false; fn setActive(value: bool) { active = value; } return (<Forward active={active} onChange={setActive}/>); }
'''
compile_case('bool callback forwarding', FORWARD)
compile_case('forwarding signature mismatch rejected', FORWARD.replace('fn Forward<onChange: fn(bool)>', 'fn Forward<onChange: fn(i64)>'), 1)
compile_case('callback argument type mismatch rejected', GOOD.replace('onChange(event.currentTarget.checked)', 'onChange(1)'), 1, 'callback argument type')
compile_case('bool callback integer-only operation rejected', GOOD.replace('active = value;', 'active = value + 1;'), 1)
for parent_type, child_type, initial, argument in [
    ('bool', 'i64', 'false', '1'), ('i64', 'bool', '0', 'true'),
]:
    source = f'''fn Child<callback: fn({child_type})>() {{ return (<button onClick={{() => callback({argument})}}>Go</button>); }}
fn Forward<callback: fn({parent_type})>() {{ return (<Child callback={{callback}} />); }}
fn App() {{ signal value = {initial}; fn assign(next: {parent_type}) {{ value = next; }} return (<Forward callback={{assign}} />); }}'''
    compile_case(f'{parent_type} forwarded callback rejects {child_type} declaration', source, 1,
                 'callback signature does not match')

#!/usr/bin/env python3
"""An ordinary website build notices imported GSX edits before skipping pages."""
from pathlib import Path
import json
import subprocess
import tempfile

ROOT = Path(__file__).resolve().parents[1]
with tempfile.TemporaryDirectory(prefix='gandr-module-site-', dir=ROOT/'build') as raw:
    project = Path(raw)
    routes = project/'routes'
    routes.mkdir()
    (project/'lib').mkdir()
    package = project/'lib/arithmetic'
    package.mkdir()
    (package/'arithmetic.goose').write_text('namespace arithmetic;\nfn next(value:i64)->i64 { return value+1; }\n')
    shared = project/'components.gsx'
    shared.write_text('import .lib.card;\nfn Shared() { return (<span>shared</span>); }\n')
    leaf = project/'lib/card.gsx'
    leaf.write_text('fn Card() { return (<strong>first</strong>); }\n')
    (routes/'about.gsx').write_text('import arithmetic from "../lib/arithmetic";\nfn Page() { return (<main><Card /><p>{arithmetic::next(41)}</p></main>); }\n')
    (routes/'index.gsx').write_text('fn Page() { return (<p>independent</p>); }\n')
    out = project/'generated'
    command = ['python3', 'scripts/build-site.py', '--routes', str(routes),
               '--shared', str(shared), '--out', str(out), '--public', str(project/'public')]
    def build():
        result = subprocess.run(command, cwd=ROOT, capture_output=True, text=True)
        assert result.returncode == 0, result.stdout + result.stderr
        return json.loads((out/'build-report.json').read_text())
    cold = build()
    assert sorted(cold['built']) == ['/', '/about'], cold
    warm = build()
    assert warm['built'] == [] and len(warm['reused']) == 2, warm
    (project/'lib/unrelated.gsx').write_text('fn Unused() { return (<p>unimported</p>); }\n')
    assert build()['built'] == []
    # The dispatcher reaches models through forwarding modules. Moving a model
    # would change the meaning of its output-relative Goose package imports.
    harness = out/'native.goose'
    harness.write_text(f'''import std;
import arithmetic from "{package}";
import routes;
fn main() {{ var html:u8[>..]=[];var image:u8[>..]=[];page_routes::html(page_routes::find("/about"),html,image);print(html); }}
''')
    executable = out/'native'
    subprocess.run([str(ROOT/'scripts/goose'),'build','--debug','-o',str(executable),str(harness)],
                   cwd=ROOT,check=True,capture_output=True,text=True)
    rendered = subprocess.run([str(executable)],check=True,capture_output=True,text=True).stdout
    assert '>42<' in rendered and '>first<' in rendered, rendered
    leaf.write_text('fn Card() { return (<strong>changed</strong>); }\n')
    changed = build()
    # Both pages include components.gsx, so both have this transitive input.
    assert sorted(changed['built']) == ['/', '/about'] and changed['reused'] == [], changed
    plan = json.loads((out/'plan.json').read_text())
    page = next(route for route in plan['routes'] if route['path'] == '/about')
    assert 'changed' in (out/page['module']/(page['module']+'.goose')).read_text()
    assert f"import .{page['module']}.{page['module']};" in (out/(page['module']+'.goose')).read_text()
    assert build()['built'] == []
    (package/'arithmetic.goose').write_text('namespace arithmetic;\nfn next(value:i64)->i64 { return value+2; }\n')
    helper_edit = build()
    assert helper_edit['built'] == ['/about'] and helper_edit['reused'] == ['/'], helper_edit
    assert build()['built'] == []
    print('PASS module site cache: unchanged reuse, unimported-file exclusion and transitive shared-input rebuild')

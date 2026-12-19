"""Focused B283 page-Wasm cache reuse/invalidation proof."""
import os, shutil, subprocess, tempfile
from pathlib import Path
ROOT=Path(__file__).resolve().parents[1]
TOOL=ROOT/'.tools/goose-v2026.6-linux-x64'; WASM=ROOT/'.tools/goose-to-wasm-v2026.6-10-linux-x64'
def run(project,out,stdlib=None):
    env=os.environ|{'GANDR_GSXC':str(ROOT/'scripts/gsxc'),'GANDR_GSROUTES':str(ROOT/'scripts/gsroutes'),'GANDR_GOOSE':str(TOOL/'goose'),'GANDR_NATIVE_STDLIB':str(TOOL/'stdlib'),'GANDR_WASM':str(WASM/'bin/goosew'),'GANDR_WASM_STDLIB':str(stdlib or WASM/'stdlib-web')}
    return subprocess.run([str(ROOT/'build/site-build'),str(project),'routes','components.gsx',str(out),str(out/'public/pages')],cwd=ROOT,env=env,text=True,capture_output=True,check=True).stdout
with tempfile.TemporaryDirectory(prefix='gandr-wasm-cache-') as temp:
    project=Path(temp);routes=project/'routes';routes.mkdir();(project/'components.gsx').write_text('fn Shared(){return <span>shared</span>;}' )
    (routes/'one.gsx').write_text('fn Page(){return <main><button onClick={()=>{}}>one</button></main>;}' )
    (routes/'two.gsx').write_text('fn Page(){return <main><button onClick={()=>{}}>two</button></main>;}' )
    out=project/'build'; first=run(project,out); assert 'built:' in first
    assets={p:p.stat().st_mtime_ns for p in (out/'public/pages').glob('*.wasm')}; assert len(assets)==2
    second=run(project,out); assert 'reused:' in second and all(p.stat().st_mtime_ns==t for p,t in assets.items())
    (routes/'one.gsx').write_text('fn Page(){return <main><button onClick={()=>{}}>one changed</button></main>;}' ); third=run(project,out); assert 'built:' in third and 'reused:' in third
    (project/'components.gsx').write_text('fn Shared(){return <span>shared changed</span>;}' ); fourth=run(project,out); assert fourth.count('built:')==2
    removed=next(iter(assets)); removed.unlink(); fifth=run(project,out); assert 'built:' in fifth and 'reused:' in fifth
    # Fingerprint actual stdlib members, not just the configured directory.
    # A private copy keeps this proof isolated from the shared toolchain.
    private_stdlib=project/'stdlib-web'; shutil.copytree(WASM/'stdlib-web',private_stdlib)
    run(project,out,private_stdlib)
    stdlib_file=private_stdlib/'std.goose'; stdlib_file.write_text(stdlib_file.read_text()+'\n// cache input mutation\n')
    stdlib_changed=run(project,out,private_stdlib); assert stdlib_changed.count('built:')==2
print('PASS per-page Wasm cache reuses warm pages and invalidates route/shared edits')

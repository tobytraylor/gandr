#!/usr/bin/env python3
"""Build the core language examples from canonical Goose source plans."""
from pathlib import Path
import shutil
import argparse,json,subprocess
from example_profile import capture,finish,output_path, build_test_fixtures
ROOT=Path(__file__).resolve().parents[1]
TOOL=ROOT/'.tools/goose-to-wasm-v2026.6-10-linux-x64'
TITLES={'effect-cleanup':'Effect calls and cleanup','conditional-memo':'Conditional memo dependencies','string-store':'Owned strings in record stores','fragments':'Fragment groups','children-slots':'Children and forwarding','conditional-classes':'Conditional classes','string-effects':'String effect triggers','custom-attributes':'ARIA and data attributes','hidden-panel':'Hidden panels retain state','string-callbacks':'Typed string callbacks','named-users':'Keyed records with UTF-8 fields','textarea':'Controlled textarea values'}
TITLES['keyboard']='Keyboard events'

def build(slug):
    before,plan=capture(ROOT,slug)
    out=output_path(ROOT,plan,'out');out.mkdir(parents=True,exist_ok=True)
    namespace=plan['namespace'];wasm=output_path(ROOT,plan,'publicWasm')
    args=[str(ROOT/'scripts/gsxc'),plan['entry'],'--root',plan['root'],'--namespace',namespace,'--out',str(out)]
    if plan.get('capabilityTemplate'):args += ['--support',plan['capabilityTemplate'],'--support-namespace',plan['supportNamespace']]
    subprocess.run(args,cwd=ROOT,check=True)
    subprocess.run([str(TOOL/'bin/goosew'),str(out/'client.goose'),'--stdlib',str(TOOL/'stdlib-web'),'-O2','--wasm-max-pages','256','-o',str(wasm)],cwd=ROOT,check=True)
    template=(ROOT/plan['serverTemplate']).read_text().replace('__MODEL__',namespace).replace('__SLUG__',slug).replace('__TITLE__',TITLES[slug])
    if slug=='conditional-classes':
        stylesheet=ROOT/'build/public/conditional-classes.css'
        shutil.copyfile(ROOT/'examples/reactivity/conditional-classes.css',stylesheet)
        template=template.replace('var wasm:u8[>..]=[];', 'var wasm:u8[>..]=[];\nvar css:u8[>..]=[];')
        template=template.replace('fn load_assets(){', 'fn load_assets(){assert(read_file("build/public/conditional-classes.css",css));')
        template=template.replace('    if path=="/conditional-classes.wasm"', '    if path=="/conditional-classes.css"{r_reply_type(id,200,4,css);return true;}\n    if path=="/conditional-classes.wasm"')
        template=template.replace('</head>', r'<link rel=\"stylesheet\" href=\"/conditional-classes.css\"></head>')
    (out/(namespace+'_page.goose')).write_text(template)
    # Native parity fixtures consume the exact same generated model as SSR.
    fixture=f'''import std;
import os;
import {namespace};
fn main() {{
    let argv=args();assert(argv.len>=3);
    var state:{namespace}::State[1]=[{namespace}::initial()];
    for i in argv.len {{if i<3 {{continue;}}let event,ok=parse_int(argv[i]);assert(ok);{namespace}::apply(state[0],event as i32);}}
    assert({namespace}::valid(state[0]));
    var html:u8[>..]=[];{namespace}::html(html,state[0]);
    assert(write_file(argv[1],to_bytes(state)));assert(write_file(argv[2],html));
}}
'''
    (out/'fixture.goose').write_text(fixture)
    if build_test_fixtures():
        subprocess.run([str(ROOT/'scripts/goose'),'build','--debug','-o',str(out/'fixture'),str(out/'fixture.goose')],cwd=ROOT,check=True)
    finish(ROOT,slug,before,plan)
if __name__=='__main__':
    p=argparse.ArgumentParser(description=__doc__);p.add_argument('--profile',choices=TITLES);args=p.parse_args()
    for slug in [args.profile] if args.profile else TITLES:build(slug)

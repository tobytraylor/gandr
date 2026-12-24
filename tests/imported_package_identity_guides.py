#!/usr/bin/env python3
"""M020/M022 offline guidance over existing package-role guard semantics."""
from pathlib import Path
import json,re,shutil,subprocess,tempfile
from imported_helper_import_guides import ROOT,WASM,run,snapshot

def compile_app(app,out,code='',namespace='package_identity'):
 r=subprocess.run([str(ROOT/'scripts/gsxc'),str(app),'--namespace',namespace,'--out',str(out),'--diagnostics','json'],cwd=ROOT,text=True,capture_output=True)
 if not code:assert r.returncode==0,r.stdout+r.stderr;return
 assert r.returncode!=0 and not r.stderr,r.stdout+r.stderr
 d=json.loads(r.stdout);assert d['code']==code,d;assert d['help']=={'path':f'docs/diagnostics/{code}.md'},d
 # Package-role conflicts may arise in a transitive helper, but must still
 # retain a source-backed location and excerpt.
 assert d['location'] is not None and d['excerpt'] is not None,d
 assert d['location']['line'] >= 1 and d['location']['column'] >= 1,d
 assert d['location']['columnUnit'] == 'unicode-codepoint',d
 assert d['hint'],d

def main():
 with tempfile.TemporaryDirectory(prefix='package-identity-guides-',dir=ROOT/'build') as raw:
  work=Path(raw);tree=work/'identity';shutil.copytree(ROOT/'examples/tooling/package-identity',tree);out=work/'portable'
  compile_app(tree/'Portable.gsx',out)
  probe=out/'probe.goose';probe.write_text(f'''import std;
import helper from "{tree/'helper'}";
import package_identity;
fn main() {{let s=package_identity::initial();assert(package_identity::valid(s));var html:u8[>..]=[];package_identity::html(html,s);assert(find(html,">42<")>=0);print("PASS portable helper import correction");}}
''')
  run([ROOT/'scripts/goose','build','--debug','-o',out/'probe',probe]);assert 'PASS portable helper import correction' in run([out/'probe']).stdout
  run([WASM/'bin/goosew',probe,'--stdlib',WASM/'stdlib-web','-O2','-o',out/'probe.wasm']);print(run(['node',ROOT/'tests/imported_helper_import_guides.mjs',out/'probe.wasm']).stdout.strip())
  native=work/'native';compile_app(tree/'Native.gsx',native,namespace='native_identity')
  harness=native/'probe.goose';harness.write_text(f'''import std;
import http from "{tree}";
import helper from "{tree/'helper'}";
import native_identity;
fn main() {{var html:u8[>..]=[];assert(native_identity::render(html));assert(find(html,">42<")>=0);print("PASS separated native adapter render");}}
''')
  run([ROOT/'scripts/goose','build','--debug','-o',native/'probe',harness]);assert 'PASS separated native adapter render' in run([native/'probe']).stdout
  before=snapshot(out)
  for name,code in [('Mixed.gsx','GANDR-M022'),('Alias.gsx','GANDR-M020')]:compile_app(tree/name,out,code);assert snapshot(out)==before
  reversed_case=tree/'MixedReverse.gsx';reversed_case.write_text((tree/'Mixed.gsx').read_text().replace('import helper from "./helper";\nimport http from "./http";','import http from "./http";\nimport helper from "./helper";'));compile_app(reversed_case,out,'GANDR-M022');assert snapshot(out)==before
  alias_case=tree/'Aliases.gsx';alias_case.write_text('import helper from "./helper"; import other from "./helper/helper.goose"; fn App(){return <p/>;}');compile_app(alias_case,out,'GANDR-M020');assert snapshot(out)==before
  for folder in ('left','right'):
   package=tree/folder;package.mkdir();(package/'helper.goose').write_text('namespace helper; fn value()->i64 {return 42;}\n')
  alias_case.write_text('import helper from "./left"; import helper from "./right"; fn App(){return <p/>;}');compile_app(alias_case,out,'GANDR-M020');assert snapshot(out)==before
  for code,bad in [('GANDR-M020','Alias'),('GANDR-M022','Mixed')]:
   bodies=re.findall(r'```gsx[^\n]*\n(.*?)```',(ROOT/f'docs/diagnostics/{code}.md').read_text(),re.DOTALL);assert bodies==[(ROOT/f'examples/tooling/package-identity/{bad}.gsx').read_text(),(ROOT/'examples/tooling/package-identity/Native.gsx').read_text()]
   for index,body in enumerate(bodies):
    case=tree/f'{code}-{index}.gsx';case.write_text(body);compile_app(case,work/f'{code}-{index}',code if index==0 else '')
 print('PASS M020/M022 package identities, both role orders, portable native/Wasm, native adapter, output preservation and actual guide contexts')
if __name__=='__main__':main()

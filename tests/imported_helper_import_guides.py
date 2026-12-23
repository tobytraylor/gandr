#!/usr/bin/env python3
"""M007/M018 source repairs and exact transitive import provenance."""
from pathlib import Path
import json,re,shutil,subprocess,tempfile
ROOT=Path(__file__).resolve().parents[1]
WASM=ROOT/'.tools/goose-to-wasm-v2026.6-10-linux-x64'
def run(args):
 r=subprocess.run([str(x) for x in args],cwd=ROOT,text=True,capture_output=True);assert r.returncode==0,r.stdout+r.stderr;return r

def compile_app(app,out,code='',helper=None,token=''):
 r=subprocess.run([str(ROOT/'scripts/gsxc'),str(app),'--namespace','helper_import_guides','--out',str(out),'--diagnostics','json'],cwd=ROOT,text=True,capture_output=True)
 if not code:assert r.returncode==0,r.stdout+r.stderr;return
 assert r.returncode!=0 and not r.stderr,r.stdout+r.stderr
 d=json.loads(r.stdout);assert d['code']==code,d;assert d['help']=={'path':f'docs/diagnostics/{code}.md'},d
 assert Path(d['location']['file']).resolve()==helper.resolve(),d
 lines=helper.read_text().splitlines();index=next(i for i,s in enumerate(lines) if s.startswith('import '))
 assert d['location']['line']==index+1,d
 assert d['location']['column']==lines[index].index(token,lines[index].index('from')+4 if code=='GANDR-M018' else 0)+1,d
 assert d['location']['columnUnit']=='unicode-codepoint',d

def snapshot(out):return {str(p.relative_to(out)):p.read_bytes() for p in out.rglob('*') if p.is_file()}

def main():
 with tempfile.TemporaryDirectory(prefix='helper-import-guides-',dir=ROOT/'build') as raw:
  work=Path(raw);tree=work/'bad';shutil.copytree(ROOT/'examples/tooling/helper-imports',tree);out=work/'out'
  compile_app(ROOT/'examples/modules/transitive/App.gsx',out)
  helpers=ROOT/'examples/modules/transitive/helpers'
  probe=out/'probe.goose';probe.write_text(f'''import std;
import math from "{helpers}";
import detail from "{helpers/'detail'}";
import helper_import_guides;
fn main() {{ let s=helper_import_guides::initial(); assert(helper_import_guides::valid(s)); var html:u8[>..]=[];helper_import_guides::html(html,s);assert(find(html,">22<")>=0);print("PASS portable helper import correction"); }}
''')
  run([ROOT/'scripts/goose','build','--debug','-o',out/'probe',probe]);r=run([out/'probe']);assert 'PASS portable helper import correction' in r.stdout
  run([WASM/'bin/goosew',probe,'--stdlib',WASM/'stdlib-web','-O2','-o',out/'probe.wasm']);print(run(['node',ROOT/'tests/imported_helper_import_guides.mjs',out/'probe.wasm']).stdout.strip())
  before=snapshot(out)
  for name,path,code,token in [('Builtin.gsx','unsupported/unsupported.goose','GANDR-M007','math'),('Path.gsx','nonrelative/nonrelative.goose','GANDR-M018','"detail"'),('Missing.gsx','missing/helpers.goose','GANDR-M018','"./absent"')]:
   helper=tree/path;helper.write_bytes('// π 🪿\r\n'.encode()+helper.read_bytes().replace(b'\n',b'\r\n'))
   compile_app(tree/name,out,code,helper,token);assert snapshot(out)==before
  dependency=tree/'missing/absent';dependency.mkdir();(dependency/'detail.goose').write_text('namespace detail; fn addOne(base:i64)->i64 {return base+1;}\n')
  compile_app(tree/'Missing.gsx',work/'repaired-out')
  native=work/'native';shutil.copytree(ROOT/'examples/tooling/package-identity',native)
  adapter=native/'http.goose';adapter.write_bytes('// π 🪿\r\n'.encode()+adapter.read_bytes().replace(b'"./helper"',b'"./absent"').replace(b'\n',b'\r\n'))
  compile_app(native/'Native.gsx',out,'GANDR-M018',adapter,'"./absent"');assert snapshot(out)==before
  helper=tree/'nonrelative/nonrelative.goose';body=helper.read_text()
  for path,token in [('"/not-a-project-helper"','"/not-a-project-helper"'),('detail','detail')]:
   helper.write_text(body.replace('"detail"',path));compile_app(tree/'Path.gsx',out,'GANDR-M018',helper,token);assert snapshot(out)==before
  for code in ('GANDR-M007','GANDR-M018'):
   bodies=re.findall(r'```goose[^\n]*\n(.*?)```',(ROOT/f'docs/diagnostics/{code}.md').read_text(),re.DOTALL);assert len(bodies)==2
   for index,body in enumerate(bodies):
    case=work/f'{code}-{index}';case.mkdir();helper=case/'helpers.goose';helper.write_text(body);child=case/'detail';child.mkdir();(child/'detail.goose').write_text('namespace detail; fn addOne(base:i64)->i64 {return base+1;}\n');app=case/'App.gsx';app.write_text('import helpers from "./helpers"; fn App(){return <p>{helpers::value(41)}</p>;}\n')
    compile_app(app,case/'out',code if index==0 else '',helper,'math' if code=='GANDR-M007' else '"detail"')
 print('PASS M007/M018 native/Wasm closure, exact source paths, preserved output and actual guide fences')
if __name__=='__main__':main()

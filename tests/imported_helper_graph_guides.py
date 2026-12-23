#!/usr/bin/env python3
"""M015/M019 guide contexts and trusted helper import-edge locations."""
from pathlib import Path
import json,re,shutil,subprocess,tempfile
from imported_helper_import_guides import ROOT,WASM,run,snapshot

def compile_app(app,out,code='',helper=None,token=''):
 r=subprocess.run([str(ROOT/'scripts/gsxc'),str(app),'--namespace','helper_graph_guides','--out',str(out),'--diagnostics','json'],cwd=ROOT,text=True,capture_output=True)
 if not code:assert r.returncode==0,r.stdout+r.stderr;return
 assert r.returncode!=0 and not r.stderr,r.stdout+r.stderr
 d=json.loads(r.stdout);assert d['code']==code,d;assert d['help']=={'path':f'docs/diagnostics/{code}.md'},d
 assert Path(d['location']['file']).resolve()==helper.resolve(),d
 lines=helper.read_text().splitlines();index=next(i for i,line in enumerate(lines) if line.startswith('var ' if code=='GANDR-M015' else 'import '));start=0 if code=='GANDR-M015' else lines[index].index('from')+4
 assert d['location']['line']==index+1 and d['location']['column']==lines[index].index(token,start)+1,d
 assert d['location']['columnUnit']=='unicode-codepoint',d

def main():
 with tempfile.TemporaryDirectory(prefix='helper-graph-guides-',dir=ROOT/'build') as raw:
  work=Path(raw);tree=work/'bad';shutil.copytree(ROOT/'examples/tooling/import-graphs',tree);out=work/'out'
  compile_app(ROOT/'examples/modules/transitive/App.gsx',out)
  helpers=ROOT/'examples/modules/transitive/helpers';probe=out/'probe.goose';probe.write_text(f'''import std;
import math from "{helpers}";
import detail from "{helpers/'detail'}";
import helper_graph_guides;
fn main() {{ let s=helper_graph_guides::initial();assert(helper_graph_guides::valid(s));var html:u8[>..]=[];helper_graph_guides::html(html,s);assert(find(html,">22<")>=0);print("PASS portable helper import correction"); }}
''')
  run([ROOT/'scripts/goose','build','--debug','-o',out/'probe',probe]);assert 'PASS portable helper import correction' in run([out/'probe']).stdout
  run([WASM/'bin/goosew',probe,'--stdlib',WASM/'stdlib-web','-O2','-o',out/'probe.wasm']);print(run(['node',ROOT/'tests/imported_helper_import_guides.mjs',out/'probe.wasm']).stdout.strip())
  run([ROOT/'scripts/goose','check',tree/'globals/globals.goose'])
  before=snapshot(out)
  for name,path,code,token in [('Globals.gsx','globals/globals.goose','GANDR-M015','var'),('Cycle.gsx','cycle/detail/detail.goose','GANDR-M019','"../math"')]:
   helper=tree/path;helper.write_bytes('// π 🪿\r\n'.encode()+helper.read_bytes().replace(b'\n',b'\r\n'));compile_app(tree/name,out,code,helper,token);assert snapshot(out)==before
  for code in ('GANDR-M015','GANDR-M019'):
   bodies=re.findall(r'```goose[^\n]*\n(.*?)```',(ROOT/f'docs/diagnostics/{code}.md').read_text(),re.DOTALL);assert len(bodies)==2
   for index,body in enumerate(bodies):
    case=work/f'{code}-{index}';case.mkdir();app=case/'App.gsx'
    if code=='GANDR-M015':
     helper=case/'helpers.goose';helper.write_text(body);argument="" if index==0 else "41";app.write_text(f'import helpers from "./helpers"; fn App(){{return <p>{{helpers::value({argument})}}</p>;}}\n');token='var'
    else:
     child=case/'detail';child.mkdir();helper=child/'detail.goose';helper.write_text(body);(case/'helpers.goose').write_text('namespace helpers; import detail from "./detail"; fn value()->i64 {return detail::value();}\n');app.write_text('import helpers from "./helpers"; fn App(){return <p>{helpers::value()}</p>;}\n');token='"../helpers"'
    compile_app(app,case/'out',code if index==0 else '',helper,token)
 print('PASS M015/M019 native/Wasm closure, exact graph-edge/global locations, preserved output and actual guide fences')
if __name__=='__main__':main()

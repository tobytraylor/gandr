#!/usr/bin/env python3
"""Actual async argument/expression locations from the originating source file."""
from pathlib import Path
import hashlib
import json
import os
import subprocess

ROOT=Path(__file__).resolve().parents[1]
OUT=Path(os.environ.get('GANDR_ASYNC_DIAGNOSTIC_OUTPUT',str(ROOT/'build/async-diagnostic-locations')));OUT.mkdir(parents=True,exist_ok=True)
TOOL=Path(os.environ.get('GANDR_ASYNC_DIAGNOSTIC_TOOL',str(ROOT/'scripts/gsxc')))
SUPPORT=ROOT/'examples/async_constants/capabilities.goose'
checks=[]
def compile(source,out,*flags):
 result=subprocess.run([str(TOOL),str(source),*flags,'--support',str(SUPPORT),
  '--support-namespace','constant_model_support','--out',str(out),'--diagnostics','json'],
  cwd=ROOT,env=os.environ|{'GANDR_TEST_RESULTS_DIR':'build','GANDR_PROJECT_ROOT':str(ROOT),'GANDR_REPO_ROOT':str(ROOT)},capture_output=True,text=True)
 (OUT/(out.name+'.stdout')).write_text(result.stdout);(OUT/(out.name+'.stderr')).write_text(result.stderr)
 return result
def reject(source,fragment,needle,name,*flags,output=None):
 target=OUT/name if output is None else output
 before={p.relative_to(target):p.read_bytes() for p in target.rglob('*') if p.is_file()} if output is not None else None
 source_before=source.read_bytes()
 result=compile(source,target,*flags);assert result.returncode==1,(result.stdout,result.stderr)
 record=json.loads(result.stdout);assert fragment in record['message'],record
 body=source.read_text();offset=body.index(needle);prefix=body[:offset]
 line=prefix.count('\n')+1;column=len(prefix.rsplit('\n',1)[-1])+1
 assert record['location']=={'file':str(source),'line':line,'column':column,'columnUnit':'unicode-codepoint'},record
 assert record['excerpt']=={'text':body.splitlines()[line-1],'caretColumn':column,'columnUnit':'unicode-codepoint'},record
 if before is not None:
  after={p.relative_to(target):p.read_bytes() for p in target.rglob('*') if p.is_file()}
  assert after==before,(before,after)
 else:
  assert not (target/'client.goose').exists() and not list(target.glob('*.wasm'))
 assert source.read_bytes()==source_before
 checks.append(name);return record
invalid=ROOT/'examples/tooling/async-diagnostics/Invalid.gsx'
record=reject(invalid,'argument type does not match','id);','canonical-argument','--async')
if not os.environ.get('GANDR_ASYNC_DIAGNOSTIC_TOOL'): TOOL=ROOT/'build/gsxc'
assert 'enabled argument 1 expects bool, received i64' in record['message'],record
(OUT/'example-diagnostic.json').write_text(json.dumps(record,indent=2)+'\n')
assert compile(ROOT/'examples/tooling/async-diagnostics/Correct.gsx',OUT/'correct','--async').returncode==0
checks.append('canonical-repair')
unicode=OUT/'unicode.gsx';unicode.write_text('fn enabled(flag:bool)->i64 { return flag?1:0; }\nasync fn App(id:i64)->i64 {\n    let banner="🦢"; return enabled(id);\n}\n')
reject(unicode,'argument type does not match','id);','unicode-argument','--async')
literal=OUT/'literal.gsx';literal.write_text('fn helper(flag:bool)->i64 {\n    if flag { return "wrong"; } else { return 0; }\n}\nasync fn App(id:i64)->i64 { return helper(id>0); }\n')
record=reject(literal,'helper return type does not match','"wrong"','literal-return','--async')
assert 'helper expects i64, received string' in record['message'],record
compound=OUT/'compound.gsx';compound.write_text('async fn App(id:i64)->bool {\n    return id + 1;\n}\n')
reject(compound,'async return type does not match','id + 1','compound-return','--async')
unknown=OUT/'unknown.gsx';unknown.write_text('async fn App(id:i64)->i64 {\n    return missing;\n}\n')
reject(unknown,'unknown async binding','missing','unknown-binding','--async')
component=OUT/'Component.gsx';functions=OUT/'Functions.gsx'
component_body=('// π 🪿\r\nfn App() {\r\n'
                '    signal id = 1;\r\n'
                '    let note="π 🪿"; signal value = load(id);\r\n'
                '    signal visible = enabled(id > 0);\r\n'
                '    return <p>{value}{visible}</p>;\r\n}\r\n')
functions_body=('fn enabled(flag:bool)->i64 { return flag?1:0; }\r\n'
                'async fn load(id:i64)->i64 { return id; }\r\n')
component.write_bytes(component_body.encode());functions.write_bytes(functions_body.encode())
baseline=compile(component,OUT/'component-valid','--async-view','--functions',str(functions))
assert baseline.returncode==0,(baseline.stdout,baseline.stderr)
checks.append('component-valid-baseline')
bad_load=OUT/'ComponentBadLoad.gsx';bad_load.write_bytes(component_body.replace('load(id)','load(true)').encode())
record=reject(bad_load,'async function argument type does not match its declaration: load argument 1 expects i64, received bool',
              'true)','component-load-argument','--async-view','--functions',str(functions),output=OUT/'component-valid')
assert record['message']=='async function argument type does not match its declaration: load argument 1 expects i64, received bool',record
assert record['code']=='GANDR-M023' and record['help']['path']=='docs/diagnostics/GANDR-M023.md',record
bad_enabled=OUT/'ComponentBadEnabled.gsx';bad_enabled.write_bytes(component_body.replace('enabled(id > 0)','enabled(true,false)').encode())
record=reject(bad_enabled,'function argument count does not match its declaration: enabled expects 1, received 2',
              'enabled(true,false)','component-enabled-arity','--async-view','--functions',str(functions),output=OUT/'component-valid')
assert record['message']=='function argument count does not match its declaration: enabled expects 1, received 2',record
assert record['code']=='GANDR-M024' and record['help']['path']=='docs/diagnostics/GANDR-M024.md',record
functions.write_bytes(b'extern async fn fetchNumber(id:i64)->i64;\r\n'+functions_body.encode())
direct=OUT/'ComponentExternalCall.gsx';direct.write_bytes(component_body.replace('load(id)','fetchNumber(id)').encode())
record=reject(direct,'async signals require a defined async function; fetchNumber is an external capability',
              'fetchNumber(id)','component-external-capability','--async-view','--functions',str(functions),output=OUT/'component-valid')
assert record['code']=='GANDR-R004' and record['help']['path']=='docs/diagnostics/GANDR-R004.md',record
assert 'call a defined async wrapper from the signal' in record['hint'],record
functions.write_bytes(functions.read_bytes().replace(b'async fn load(id:i64)->i64 { return id; }', b'async fn load(id:i64)->i64 { return fetchNumber(id); }'))
repaired=compile(component,OUT/'component-repaired','--async-view','--functions',str(functions))
assert repaired.returncode==0,repaired.stdout+repaired.stderr
checks.append('component-external-wrapper-repair')
functions.write_bytes(functions_body.encode())
helper=OUT/'feedback.goose';helper.write_text('namespace feedback; fn value(id:i64)->i64 { return id; }\n')
wrong_import=OUT/'FunctionsWithViewImport.gsx'
wrong_import.write_bytes(b'import feedback from "./feedback.goose";\r\nimport .Display;\r\n'+functions_body.encode())
record=reject(wrong_import,'async function inputs only accept ordinary Goose imports',
              '.Display','functions-view-import','--async',output=OUT/'component-valid')
assert record['hint']=='move the dotted import to the GSX view or use a quoted Goose helper import here',record
server=OUT/'Server.gsx'
server.write_text('fn privateHelper(id:i64)->i64 { return id; }\nserver async fn published(id:i64)->i64 { return id; }\n')
unknown_helper=OUT/'ComponentUnknownHelper.gsx';unknown_helper.write_bytes(component_body.replace('enabled(id > 0)','enabeld(id > 0)').encode())
record=reject(unknown_helper,'unknown async-view function enabeld','enabeld(',
              'component-unknown-helper','--async-view','--functions',str(functions),'--server-functions',str(server),output=OUT/'component-valid')
assert record['hint']=='available function names: enabled, load, published',record
assert record['code'] is None and 'privateHelper' not in record['hint'],record
unknown_load=OUT/'ComponentUnknownLoad.gsx';unknown_load.write_bytes(component_body.replace('load(id)','laod(id)').encode())
record=reject(unknown_load,'unknown async-view function laod','laod(',
              'component-unknown-load','--async-view','--functions',str(functions),output=OUT/'component-valid')
assert record['hint']=='available function names: enabled, load',record
functions.write_text('fn enabled(flag:bool)->i64 { return flag?1:0; }\nasync fn load(id:i64)->i64 {\n    return enabled(id);\n}\n')
result=compile(component,OUT/'multi-file','--async-view','--functions',str(functions));assert result.returncode==1
record=json.loads(result.stdout);assert record['location']['file']==str(functions) and record['location']['line']==3 and record['location']['column']==20,record
assert record['excerpt']['text']=='    return enabled(id);',record
checks.append('originating-functions-file')
functions.write_bytes(functions_body.encode())
records=OUT/'records.gsx';records.write_text('struct User { id:i64 }\nstruct Product { id:i64 }\nasync fn takeUser(user:User)->i64 { return user.id; }\nasync fn App(id:i64)->i64 { return takeUser(Product { id: id }); }\n')
record=reject(records,'argument type does not match','Product { id: id }','authored-record-names','--async')
assert 'takeUser argument 1 expects User, received Product' in record['message'] and 'Record_' not in record['message'],record
arity=OUT/'arity.gsx';arity.write_text('fn enabled(flag:bool)->i64 { return flag?1:0; }\nasync fn App(id:i64)->i64 { return enabled(true,false); }\n')
record=reject(arity,'argument count does not match','enabled(true','named-arity','--async')
assert 'enabled expects 1, received 2' in record['message'] and 'RequestContext' not in record['message'],record
binary=TOOL if os.environ.get('GANDR_ASYNC_DIAGNOSTIC_TOOL') else ROOT/'build/gsxc'
(OUT/'report.json').write_text(json.dumps({'passed':True,'checks':checks,'compiler':str(binary),'compilerSha256':hashlib.sha256(binary.read_bytes()).hexdigest(),'applicationBuildsRun':False,'fullSuiteRun':False},indent=2)+'\n')
print('PASS',len(checks),'async diagnostic source-location/repair checks')

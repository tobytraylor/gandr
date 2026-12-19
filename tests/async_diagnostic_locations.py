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
  cwd=ROOT,env=os.environ|{'GANDR_TEST_RESULTS_DIR':'build'},capture_output=True,text=True)
 (OUT/(out.name+'.stdout')).write_text(result.stdout);(OUT/(out.name+'.stderr')).write_text(result.stderr)
 return result
def reject(source,fragment,needle,name,*flags):
 target=OUT/name;result=compile(source,target,*flags);assert result.returncode==1,(result.stdout,result.stderr)
 record=json.loads(result.stdout);assert fragment in record['message'],record
 body=source.read_text();offset=body.index(needle);prefix=body[:offset]
 line=prefix.count('\n')+1;column=len(prefix.rsplit('\n',1)[-1])+1
 assert record['location']=={'file':str(source),'line':line,'column':column,'columnUnit':'unicode-codepoint'},record
 assert record['excerpt']=={'text':body.splitlines()[line-1],'caretColumn':column,'columnUnit':'unicode-codepoint'},record
 assert not (target/'client.goose').exists() and not list(target.glob('*.wasm'))
 checks.append(name);return record
invalid=ROOT/'examples/tooling/async-diagnostics/Invalid.gsx'
record=reject(invalid,'argument type does not match','id);','canonical-argument','--async')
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
component=OUT/'Component.gsx';component.write_text('fn App() { signal id=1; signal value=load(id); return <p>{value}</p>; }\n')
functions=OUT/'Functions.gsx';functions.write_text('fn enabled(flag:bool)->i64 { return flag?1:0; }\nasync fn load(id:i64)->i64 {\n    return enabled(id);\n}\n')
result=compile(component,OUT/'multi-file','--async-view','--functions',str(functions));assert result.returncode==1
record=json.loads(result.stdout);assert record['location']['file']==str(functions) and record['location']['line']==3 and record['location']['column']==20,record
assert record['excerpt']['text']=='    return enabled(id);',record
checks.append('originating-functions-file')
records=OUT/'records.gsx';records.write_text('struct User { id:i64 }\nstruct Product { id:i64 }\nasync fn takeUser(user:User)->i64 { return user.id; }\nasync fn App(id:i64)->i64 { return takeUser(Product { id: id }); }\n')
record=reject(records,'argument type does not match','Product { id: id }','authored-record-names','--async')
assert 'takeUser argument 1 expects User, received Product' in record['message'] and 'Record_' not in record['message'],record
arity=OUT/'arity.gsx';arity.write_text('fn enabled(flag:bool)->i64 { return flag?1:0; }\nasync fn App(id:i64)->i64 { return enabled(true,false); }\n')
record=reject(arity,'argument count does not match','enabled(true','named-arity','--async')
assert 'enabled expects 1, received 2' in record['message'] and 'RequestContext' not in record['message'],record
binary=TOOL if os.environ.get('GANDR_ASYNC_DIAGNOSTIC_TOOL') else ROOT/'build/gsxc'
(OUT/'report.json').write_text(json.dumps({'passed':True,'checks':checks,'compiler':str(binary),'compilerSha256':hashlib.sha256(binary.read_bytes()).hexdigest(),'applicationBuildsRun':False,'fullSuiteRun':False},indent=2)+'\n')
print('PASS',len(checks),'async diagnostic source-location/repair checks')

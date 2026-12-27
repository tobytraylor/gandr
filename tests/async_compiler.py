"""Async profile diagnostics, preserved outputs and a bounded-admission probe."""
from pathlib import Path
import json
import os
import subprocess
import tempfile
ROOT=Path(__file__).resolve().parents[1]
COMPILER=ROOT/'scripts/gsxc'
ENV={**os.environ,'GANDR_PROJECT_ROOT':str(ROOT),'GANDR_REPO_ROOT':str(ROOT)}
checks=[]
def checked(name):
    checks.append(name); print('PASS',name,flush=True)
with tempfile.TemporaryDirectory(prefix='goose-async-') as directory:
    directory=Path(directory); source=directory/'source.gsx'; out=directory/'out'
    def compile(text,*args):
        source.write_text(text)
        return subprocess.run([str(COMPILER),str(source),'--async','--support','examples/async/capabilities.goose','--out',str(out),*args],cwd=ROOT,capture_output=True,text=True,env=ENV)
    valid='extern async fn anotherName(id:i64)->i64; async fn App(id:i64)->i64 { let x=anotherName(id); return x+1; }'
    result=compile(valid); assert result.returncode==0,result.stderr
    # scripts/gsxc performs compiler bootstrap on every invocation. Keep that
    # one preparation, then reuse the verified native compiler for the table.
    COMPILER=ROOT/'build/gsxc'
    assert json.loads((out/'manifest.json').read_text())['capabilities']==['anotherName']
    checked('async calls use declared capability names rather than compiler-special fetch identifiers')
    previous={p.name:p.read_bytes() for p in out.iterdir()}
    accepted=[
        ('boolean external adapter', 'extern async fn read(a:i64)->bool; async fn App(id:i64)->bool{return read(id); }'),
        ('five-parameter helper', 'async fn helper(a:i64,b:i64,c:i64,d:i64,e:i64)->i64{return a+b+c+d+e;} async fn App(id:i64)->i64{return helper(id,1,2,3,4); }'),
        ('mutable local readiness', 'async fn App(id:i64)->i64{var a=id; a=a+1; return a;}'),
    ]
    for name,text in accepted:
        result=compile(text); assert result.returncode==0,(name,result.stderr)
        checked(name+' is accepted by the current async profile contract')
    result=compile(valid); assert result.returncode==0,result.stderr
    previous={p.name:p.read_bytes() for p in out.iterdir()}
    cases=[
        ('boolean argument mismatch','async fn helper(a:bool)->bool{return a;} async fn App(id:i64)->bool{return helper(id);}','argument type does not match'),
        ('boolean return mismatch','async fn App(id:i64)->bool{return id;}','return type does not match'),
        ('boolean helper mismatch','fn helper(a:bool)->i64{return a;} async fn App(id:i64)->i64{return id;}','helper return type'),
        ('boolean standalone entry','async fn App(a:bool)->bool{return a;}','client entry still requires one i64'),
        ('duplicate parameter','async fn helper(a:i64,a:i64)->i64{return a;} async fn App(id:i64)->i64{return id;}','duplicate async local'),
        ('missing argument','async fn helper(a:i64,b:i64)->i64{return a+b;} async fn App(id:i64)->i64{return helper(id);}','argument count'),
        ('extra argument','async fn helper(a:i64,b:i64)->i64{return a+b;} async fn App(id:i64)->i64{return helper(id,2,3);}','argument count'),
        ('second argument type','async fn helper(a:i64,b:i64)->i64{return a+b;} async fn App(id:i64)->i64{return helper(id,true);}','argument type does not match'),
        ('external adapter arity','extern async fn read(a:i64,b:i64)->i64; async fn App(id:i64)->i64{return id;}','adapters require one i64'),
        ('standalone entry arity','async fn App(a:i64,b:i64)->i64{return a+b;}','client entry still requires one'),
        ('zero-argument extra argument','async fn helper()->i64{return 1;} async fn App(id:i64)->i64{return helper(id);}','argument count'),
        ('zero-argument external adapter','extern async fn read()->i64; async fn App(id:i64)->i64{return id;}','adapters require one i64'),
        ('zero-argument standalone entry remains explicit','async fn App()->i64{return 1;}','client entry still requires one'),
        ('unknown call','async fn App(id:i64)->i64 {return missing(id);}','unknown async-profile'),
        ('use before declaration','async fn App(id:i64)->i64 {let a=b; let b=id; return a;}','unknown async binding'),
        ('sync helper starts async','extern async fn read(id:i64)->i64; fn helper(id:i64)->i64{return read(id);} async fn App(id:i64)->i64{return helper(id);}','synchronous helpers'),
        ('recursive async call','async fn App(id:i64)->i64{return App(id);}','recursive/cyclic'),
        ('indirect helper cycle','fn a(id:i64)->i64{return b(id);} fn b(id:i64)->i64{return a(id);} async fn App(id:i64)->i64{return a(id);}','recursive/cyclic'),
        ('argument type','extern async fn read(id:i64)->i64; async fn App(id:i64)->i64{return read(true);}','argument type does not match'),
        ('missing return path','async fn App(id:i64)->i64{if id>0{return id;}}','every async function path'),
        ('if condition type','async fn App(id:i64)->i64{if id{return 1;} return 0;}','condition requires bool'),
        ('duplicate binding','async fn App(id:i64)->i64{let id=2;return id;}','duplicate async local'),
        ('branch-local escape','async fn App(id:i64)->i64{if id>0{let a=2;}return a;}','unknown async binding'),
        ('return type','async fn App(id:i64)->i64{return true;}','return type does not match'),
        ('unsupported exception handling','async fn App(id:i64)->i64{try id;return id;}','expected ='),
        ('literal zero division','async fn App(id:i64)->i64{return id/0;}','division or remainder by literal zero'),
        ('expression capacity','async fn App(id:i64)->i64{'+''.join(f'let v{i}=id+{i};' for i in range(33))+'return id;}','64 value slots'),
    ]
    for name,text,message in cases:
        result=compile(text); assert result.returncode==1 and message in result.stderr,(name,result.stderr)
        assert {p.name:p.read_bytes() for p in out.iterdir()}==previous
        checked(name+' has a diagnostic and preserves the last valid output')
    result=compile(valid,'--namespace','async_support'); assert result.returncode==1 and 'collides' in result.stderr
    checked('reserved output namespaces cannot overwrite capability/client files')
    result=compile(valid,'--collections'); assert result.returncode==1 and 'cannot combine' in result.stderr
    checked('async and collection profiles cannot silently mix semantics')
capacity=ROOT/'build/async_capacity'; capacity.mkdir(parents=True,exist_ok=True)
stress='extern async fn read(id:i64)->i64; async fn App(id:i64)->i64{'+''.join(f'let v{i}=read(id);' for i in range(32))+'return 0;}'
(capacity/'source.gsx').write_text(stress)
subprocess.run([str(COMPILER),str(capacity/'source.gsx'),'--async','--support','examples/async/capabilities.goose','--namespace','compiled_async','--out',str(capacity)],cwd=ROOT,check=True,env=ENV)
(capacity/'conformance.goose').write_text('import std; import async_tasks from "../../packages/runtime/tasks"; import compiled_async; fn main(){let m=compiled_async::begin(0); assert(m.outcome.status==async_tasks::FAILED && m.outcome.error.kind==async_tasks::CAPACITY && !m.scope.active); print("PASS task admission exhaustion fails and cancels the owned invocation");}\n')
subprocess.run([str(ROOT/'scripts/goose'),'build','--debug','-o',str(capacity/'conformance'),str(capacity/'conformance.goose')],cwd=ROOT,check=True)
tool=ROOT/'.tools/goose-to-wasm-v2026.6-10-linux-x64'
subprocess.run([str(tool/'bin/goosew'),str(capacity/'conformance.goose'),'--stdlib',str(tool/'stdlib-web'),'-O2','--wasm-max-pages','256','-o',str(capacity/'conformance.wasm')],cwd=ROOT,check=True)
checked('a generated program exercises runtime task admission exhaustion on both targets')
report_dir=Path(os.environ.get('GANDR_TEST_RESULTS_DIR',ROOT/'build'))
report_dir.mkdir(parents=True,exist_ok=True)
(report_dir/'async-compiler-cli-checks.json').write_text(json.dumps({'checks':checks,'count':len(checks)},indent=2)+'\n')
print(f'{len(checks)} async compiler CLI checks passed')

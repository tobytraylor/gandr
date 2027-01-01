"""Compiler boundaries and stable identities for the scalar server-function slice."""
from hashlib import sha256
from pathlib import Path
import json, os, subprocess, tempfile
root=Path(__file__).resolve().parents[1]; checks=[]
def check(name): checks.append(name); print('PASS',name,flush=True)
with tempfile.TemporaryDirectory(prefix='goose-server-functions-') as temp:
    base=Path(temp); out=base/'out'; shared=base/'shared.gsx'; server=base/'server.gsx'; view=base/'view.gsx'
    shared.write_text('async fn loadScore(id:i64)->i64 { return getScore(id); }')
    original='fn privateValue(id:i64)->i64 { return id+8675309; } server async fn getScore(id:i64)->i64 { return privateValue(id); } server async fn echo(id:i64)->i64 { return id; }'
    server.write_text(original); component='fn App(){signal id=17;signal score=getScore(id);return (<button onClick={() => id++}>{score}</button>);}'
    def compile(text=component,*extra):
        view.write_text(text)
        return subprocess.run([str(root/'scripts/gsxc'),str(view),'--async-view','--functions',str(shared),'--server-functions',str(server),'--support',str(root/'examples/server_functions/capabilities.goose'),'--namespace','server_function_model','--out',str(out),*extra],cwd=root,capture_output=True,text=True)
    result=compile(); assert result.returncode==0,result.stderr
    first=json.loads((out/'server-functions.json').read_text()); assert len(first['functions'])==2
    native=(out/'server_function_model_tasks.goose').read_text(); browser=(out/'server_function_model_browser_tasks.goose').read_text()
    assert '8675309' in native and '8675309' not in browser and '::request(2,packet)' in browser
    assert 'server_function_model_support' not in browser and 'server_function_model_browser' in (out/'client.goose').read_text()
    check('compiler emits separate native bodies, private helpers, browser POST references and an explicit public registry')
    first_schema=json.loads((out/'manifest.json').read_text())['schema']
    display = base/'Display.gsx'
    body = 'fn Display(value:i64){return <strong>{value}</strong>;}\n'
    display.write_text(body)
    modular = 'import .Display;\n' + component.replace('{score}', '<Display value={score}/>')
    result=compile(modular); assert result.returncode==0,result.stderr
    module_manifest=json.loads((out/'manifest.json').read_text())
    dependency=next(entry for entry in module_manifest['dependencies'] if Path(entry['path']).resolve()==display)
    assert dependency['sha256']==sha256(display.read_bytes()).hexdigest()
    assert module_manifest['schema']!=first_schema
    display.write_text(body.replace('strong', 'em'))
    updated=compile(modular); assert updated.returncode==0,updated.stderr
    assert json.loads((out/'manifest.json').read_text())['schema']!=module_manifest['schema']
    valid_module={p.name:p.read_bytes() for p in out.iterdir()}
    display.write_text('import privateLib from "./privateLib";\n' + body)
    rejected=compile(modular, '--diagnostics', 'json')
    assert rejected.returncode==1 and not rejected.stderr, rejected.stderr
    diagnostic=json.loads(rejected.stdout)
    assert diagnostic['message']=='imported server-function view components cannot declare Goose imports', diagnostic
    assert diagnostic['location']['file']==str(display) and diagnostic['location']['line']==1, diagnostic
    assert {p.name:p.read_bytes() for p in out.iterdir()}==valid_module
    check('imported GSX views fingerprint their source and cannot widen the native helper closure')
    server.write_text('server async fn echo(id:i64)->i64 { return id; } '+original[:original.index(' server async fn echo')])
    result=compile(); assert result.returncode==0,result.stderr
    second=json.loads((out/'server-functions.json').read_text())
    ids=lambda manifest:{f['name']:f['url'].split('/')[-1] for f in manifest['functions']}
    assert ids(first)==ids(second)
    check('public function identities survive declaration reordering')
    assert first_schema!=json.loads((out/'manifest.json').read_text())['schema']
    check('server source changes version the component state and endpoint schema')
    server.write_text('server async fn getScore(id:i64,scale:i64)->i64 {return id*scale;} server async fn echo(id:i64)->i64{return id;}')
    shared.write_text('async fn loadScore(id:i64)->i64 {return getScore(id,3);}')
    result=compile(component.replace('getScore(id)','getScore(id,3)')); assert result.returncode==0,result.stderr
    multi=json.loads((out/'server-functions.json').read_text()); assert multi['format']==4
    score=next(f for f in multi['functions'] if f['name']=='getScore'); assert score['arguments']==['i64','i64'] and score['url'].split('/')[-1]!=ids(first)['getScore']
    check('argument arity changes the typed public signature and function identity')
    server.write_text('server async fn getScore(id:i64,enabled:bool)->bool {return enabled && id>0;} server async fn echo(id:i64)->i64{return id;}')
    shared.write_text('async fn loadScore(id:i64)->bool {return getScore(id,true);}')
    result=compile(component.replace('getScore(id)','getScore(id,true)')); assert result.returncode==0,result.stderr
    typed=json.loads((out/'server-functions.json').read_text()); typed_score=next(f for f in typed['functions'] if f['name']=='getScore')
    assert typed_score['arguments']==['i64','bool'] and typed_score['result']=='bool' and typed_score['url'].split('/')[-1]!=score['url'].split('/')[-1]
    check('boolean signature types are represented in manifest identity and async signal inference')
    result=compile(component.replace('getScore(id)','getScore(id,1)')); assert result.returncode==1 and 'argument type' in result.stderr
    check('integer arguments cannot silently coerce into boolean signal parameters')
    result=compile(component.replace('signal score=getScore(id)','signal score:i64=getScore(id,true)')); assert result.returncode==1 and 'annotation does not match' in result.stderr
    check('explicit async signal annotations must agree with boolean results')

    # Flat record parameters use the same owned payload store as record
    # results.  The browser request carries a schema marker and ordered
    # fields; the native dispatcher rebuilds the request-owned handle before
    # starting the server task.
    server.write_text('server async fn getProfile(profile:Profile)->i64 { return profile.id; } server async fn echo(id:i64)->i64{return id;}')
    shared.write_text('struct Profile { id:i64, enabled:bool, label:string } async fn loadProfile(id:i64)->i64 { let profile=Profile { id:id, enabled:true, label:"ok" }; return getProfile(profile); }')
    record_component='fn App(){signal id=17;signal profile=loadProfile(id);return (<p>{profile}</p>);}'
    result=compile(record_component); assert result.returncode==0,result.stderr
    record_manifest=json.loads((out/'server-functions.json').read_text())
    record_function=next(f for f in record_manifest['functions'] if f['name']=='getProfile')
    assert record_function['arguments']==['Record_Profile'] and record_manifest['format']==5, record_manifest
    browser_tasks=(out/'server_function_model_browser_tasks.goose').read_text()
    rpc=(out/'server_function_model_rpc.goose').read_text()
    assert 'body.append("R\\n")' in browser_tasks and "body[r.at]!='R'" in rpc
    check('flat record server parameters use owned schema-ordered RPC payloads')


    server.write_text('extern async fn lookupNumber(id:i64)->i64; server async fn getScore()->i64 {return lookupNumber(7);} server async fn echo(id:i64)->i64{return id;}')
    shared.write_text('async fn loadScore()->i64 {return getScore();}')
    zero_component='fn App(){signal score=loadScore();return (<p>{score}</p>);}'
    result=compile(zero_component); assert result.returncode==0,result.stderr
    zero=json.loads((out/'server-functions.json').read_text()); zero_score=next(f for f in zero['functions'] if f['name']=='getScore')
    assert zero_score['arguments']==[] and zero_score['url'].split('/')[-1]!=ids(first)['getScore']
    check('zero-argument server signatures and a component with no source signals compile without dummy inputs')
    owner_test=out/'zero_owner.goose'
    owner_test.write_text('''import std;
import server_function_model;
import server_function_model_owner;
import async_tasks from "TASKPATH";
fn main(){
    var state=server_function_model_owner::begin();
    assert(!state.has_view && state.status==async_tasks::PENDING);
    let initial,started=server_function_model_owner::take_work(state);
    assert(started && initial.kind==async_tasks::START && initial.request.key==7);
    assert(server_function_model_owner::complete(state,initial.ticket,200,"7"));
    assert(state.has_view && state.status==async_tasks::SUCCEEDED);
    assert(state.published.v0==7 && server_function_model::valid(state.published));
    var restored=server_function_model_owner::restore(state.published);
    let work,ready=server_function_model_owner::take_work(restored); assert(!ready);
    server_function_model_owner::flush(restored);
    assert(restored.status==async_tasks::SUCCEEDED && restored.published.v0==7);
    server_function_model_owner::dispose(restored); assert(restored.closed);
    var pending=server_function_model_owner::begin();
    let stale,dispatched=server_function_model_owner::take_work(pending); assert(dispatched);
    server_function_model_owner::dispose(pending);
    assert(!server_function_model_owner::complete(pending,stale.ticket,200,"99"));
}
'''.replace('TASKPATH',os.path.relpath(root/'packages/runtime/tasks',out)))
    built=subprocess.run([str(root/'scripts/goose'),'build','--debug','-o',str(out/'zero_owner'),str(owner_test)],cwd=root,capture_output=True,text=True)
    assert built.returncode==0,built.stdout+built.stderr
    subprocess.run([str(out/'zero_owner')],cwd=root,check=True,capture_output=True)
    check('a source-less native owner waits for I/O, publishes, restores without work and rejects completion after disposal')
    valid_zero={p.name:p.read_bytes() for p in out.iterdir()}
    result=compile(zero_component.replace('loadScore()','getScore(0)'))
    assert result.returncode==1 and 'argument count' in result.stderr,result.stderr
    assert {p.name:p.read_bytes() for p in out.iterdir()}==valid_zero
    check('zero-argument server signal calls reject supplied arguments without replacing valid outputs')

    server.write_text(original); shared.write_text('async fn loadScore(id:i64)->i64 { return getScore(id); }'); assert compile().returncode==0
    before={p.name:p.read_bytes() for p in out.iterdir()}
    cases=[('private component helper',component.replace('signal score=getScore(id)','signal score=getScore(id);signal secret=privateValue(id)'),'private server helpers'),
        ('private async component helper',component.replace('getScore(id)','hidden(id)'),'private server helpers'),
        ('private helper through shared function',component.replace('getScore(id)','loadScore(id)'),'private server helpers'),
        ('server declared in shared input',component,'in the server input'),
        ('shared external adapter',component,'external capabilities in the server-only input'),
        ('non-async server declaration',component,'server async fn'),
        ('unsupported server return type',component,'function types require i64, bool, string, a fieldless enum or a declared flat record'),
        ('missing public server function',component,'at least one server async fn')]
    for name,text,message in cases:
        server.write_text(original); shared.write_text('async fn loadScore(id:i64)->i64 { return getScore(id); }')
        if name=='private async component helper': server.write_text(original+' async fn hidden(id:i64)->i64 { return id; }')
        if name=='private helper through shared function': shared.write_text('async fn loadScore(id:i64)->i64 { return privateValue(id); }')
        if name=='shared external adapter': shared.write_text('extern async fn unsafe(id:i64)->i64; async fn loadScore(id:i64)->i64 { return getScore(id); }')
        if name=='server declared in shared input': shared.write_text('server async fn stolen(id:i64)->i64 { return id; }')
        if name=='non-async server declaration': server.write_text('server fn getScore(id:i64)->i64 { return id; }')
        if name=='unsupported server return type': server.write_text(original.replace('getScore(id:i64)->i64','getScore(id:i64)->User'))
        if name=='missing public server function': server.write_text('fn helper(id:i64)->i64 { return id; }')
        result=compile(text); assert result.returncode==1 and message in result.stderr,(name,result.stderr)
        assert {p.name:p.read_bytes() for p in out.iterdir()}==before
        if name=='private helper through shared function': assert str(shared) in result.stderr
        check(name+' rejects with preserved valid outputs')
    server.write_text(original); shared.write_text('async fn loadScore(id:i64)->i64 { return getScore(id); }')
    result=compile(component,'--support-namespace','server_function_model_browser'); assert result.returncode==1 and 'collides' in result.stderr
    check('support namespace cannot overwrite a generated browser model')
report_dir=Path(os.environ.get('GANDR_TEST_RESULTS_DIR',root/'build'))
report_dir.mkdir(parents=True,exist_ok=True)
(report_dir/'server-functions-cli-checks.json').write_text(json.dumps({'count':len(checks),'checks':checks},indent=2)+'\n')

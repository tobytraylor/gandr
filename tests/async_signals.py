"""Diagnostics and schema coverage for the bounded async GSX owner."""
from pathlib import Path
import json
import subprocess
import tempfile
root=Path(__file__).resolve().parents[1]
checks=[]
def checked(name): checks.append(name); print('PASS',name,flush=True)
with tempfile.TemporaryDirectory(prefix='goose-async-signals-') as directory:
    directory=Path(directory); source=directory/'source.gsx'; out=directory/'out'; funcs=directory/'functions.gsx'; support=directory/'support.goose'
    funcs.write_text((root/'examples/async/Parallel.gsx').read_text()); support.write_text((root/'examples/async/signal-capabilities.goose').read_text())
    def compile(text,*args):
        source.write_text(text)
        return subprocess.run([str(root/'scripts/gsxc'),str(source),'--async-view','--functions',str(funcs),'--support',str(support),'--namespace','async_signal_model','--out',str(out),*args],cwd=root,text=True,capture_output=True)
    valid='fn App(){signal id=17;signal value=loadPair(id);return (<button onClick={() => id++}>{value}</button>);}'
    result=compile(valid); assert result.returncode==0,result.stderr
    first=json.loads((out/'manifest.json').read_text()); assert first['profile']=='async-view-v1' and first['fields'][1]['kind']=='async'
    checked('shared GSX AST emits an async derived signal and profile-specific manifest')
    funcs.write_text(funcs.read_text().replace('value * 2','value * 3'))
    result=compile(valid); assert result.returncode==0,result.stderr
    second=json.loads((out/'manifest.json').read_text()); assert first['schema']!=second['schema']
    checked('async function changes invalidate the binary state schema')
    support.write_text(support.read_text()+'\n// changed capability binding\n')
    result=compile(valid); assert result.returncode==0,result.stderr
    third=json.loads((out/'manifest.json').read_text()); assert third['schema']!=second['schema']
    checked('capability binding changes invalidate the binary state schema')
    previous={p.name:p.read_bytes() for p in out.iterdir()}
    cases=[
        ('async value assignment','fn App(){signal id=17;signal value=loadPair(id);return (<button onClick={() => value=2}>{value}</button>);}','not a writable signal'),
        ('untracked pending seed','fn App(){signal id=17;signal value=loadPair(id);signal seed=untrack(value);return (<p>{seed}</p>);}','untrack of a pending'),
        ('async-dependent latest','fn App(){signal id=17;signal value=loadPair(id);return (<button onClick={() => id=latest(value)}>{value}</button>);}','latest of async-dependent'),
        ('async call in markup','fn App(){signal id=17;signal value=loadPair(id);return (<p>{loadPair(id)}</p>);}','directly initialize a signal'),
        ('external signal call','fn App(){signal id=17;signal value=fetchNumber(id);return (<p>{value}</p>);}','defined async function'),
        ('constant async input','fn App(){signal value=loadPair(17);return (<p>{value}</p>);}','tracked argument or a zero-argument function'),
        ('refresh non-async target','fn App(){signal id=17;signal value=loadPair(id);return (<button onClick={() => refresh(id)}>{value}</button>);}','requires an async signal target'),
        ('dynamic component children','fn Child(){return (<p>Hello</p>);} fn App(){signal id=17;signal value=loadPair(id);return (<div>{value}<Child><span>bad</span></Child></div>);}','component children are not supported'),
        ('unsupported event flush','fn App(){signal id=17;signal value=loadPair(id);return (<button onClick={() => {id++;flush();}}>{value}</button>);}','event flush() inside async'),
        ('async signal capacity','fn App(){signal id=17;'+''.join(f'signal value{i}=loadPair(id);' for i in range(17))+'return (<p>{value0}</p>);}','at most sixteen'),
        ('record profile mixing','struct User{id:i64} fn App(){signal id=17;signal value=loadPair(id);return (<p>{value}</p>);}','scalar values, not records'),
    ]
    for name,text,message in cases:
        result=compile(text); assert result.returncode==1 and message in result.stderr,(name,result.stderr)
        assert {p.name:p.read_bytes() for p in out.iterdir()}==previous
        checked(name+' rejects before replacing valid outputs')
    result=compile(valid,'--async'); assert result.returncode==1 and 'cannot combine' in result.stderr; checked('incompatible async profiles are rejected')
(root/'results/async-signals-cli-checks.json').write_text(json.dumps({'count':len(checks),'checks':checks},indent=2)+'\n')

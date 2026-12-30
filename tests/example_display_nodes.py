"""One real example edit: generated edges, subset execution and output parity."""
from pathlib import Path
import hashlib,json,subprocess,sys

ROOT=Path(__file__).resolve().parents[1]
sys.path.insert(0,str(ROOT/'website'))
from buildtools.generation_tasks import WatchTasks,examples
from buildtools.example_tasks import declared_nodes
OUT=ROOT/'build/example-display-nodes';OUT.mkdir(exist_ok=True)
source=ROOT/'website/routes/demos/route-layouts.gsx';original=source.read_bytes()
nodes=declared_nodes(ROOT);assert nodes,'Run scripts/gsexamples --bootstrap first'
modules=list((ROOT/'build/site-examples/modules').glob('*.gsx'))
def snapshot():return {p:(hashlib.sha256(p.read_bytes()).hexdigest(),p.stat().st_mtime_ns) for p in modules}
graph=WatchTasks();calls=[]
def full():
    calls.append(None)
    subprocess.run([str(ROOT/'build/gsexamples'),'--bootstrap'],cwd=ROOT,check=True)
def subset(names):
    calls.append(names);request=OUT/'selected.txt';request.write_text(''.join(name+'\n' for name in names))
    subprocess.run([str(ROOT/'build/gsexamples'),'--bootstrap','--only',str(request)],cwd=ROOT,check=True)
def prepare(changed):
    graph.begin(changed)
    return graph.call('examples',lambda:examples(ROOT,full,batch=subset))
prepare([]);before=snapshot();calls.clear()
try:
    source.write_bytes(original+b'\n// Display graph check.\n');assert prepare([source])
    assert calls==[['ExampleRouteLayouts']],calls
    after=snapshot();changed=[p.name for p in before if before[p]!=after[p]]
    assert changed==['ExampleRouteLayouts.gsx'],changed
    assert b'Display graph check.' in (ROOT/'build/site-examples/modules/ExampleRouteLayouts.gsx').read_bytes()
    # Missing targets are repaired by that node without dirtying other displays.
    target=ROOT/'build/site-examples/modules/ExampleRouteLayouts.gsx';target.unlink();calls.clear()
    assert prepare([target]) and calls==[['ExampleRouteLayouts']],calls
finally:
    source.write_bytes(original);prepare([source])
assert {p:stamp[0] for p,stamp in before.items()}=={p:stamp[0] for p,stamp in snapshot().items()}
(OUT/'nodes-proof.json').write_text(json.dumps({'passed':True,'examples':len(nodes)-2,'changedModules':changed,
    'unrelatedModuleBytesAndMtimesPreserved':True,'singleInvocationForDirtySubset':True,'missingTargetRepair':True,
    'sourceRestored':source.read_bytes()==original},indent=2)+'\n')
print('PASS generated example nodes: one display, one invocation, unrelated mtimes, repair and restore')

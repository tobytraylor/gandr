#!/usr/bin/env python3
"""Observe actual source opens and preserve GSX import/hash behavior."""
import argparse
import ctypes
import hashlib
import json
import os
from pathlib import Path
import struct
import subprocess
import sys

ROOT=Path(__file__).resolve().parents[1]
OUT=ROOT/'build/module-load-dec17'
p=argparse.ArgumentParser(description=__doc__)
p.add_argument('--before',type=Path,help='Optional preserved pre-change compiler executable')
a=p.parse_args()
OUT.mkdir(parents=True,exist_ok=True)
# Bootstrap outside the observed file reads.
subprocess.run([str(ROOT/'scripts/gsxc'),'--help'],cwd=ROOT,check=True,stdout=subprocess.DEVNULL)
tree=OUT/'inputs';tree.mkdir(exist_ok=True)
inputs={
 'included.gsx':'fn Included() { return <small>shared</small>; }\n',
 'leaf.gsx':'fn Leaf() { return <strong>café</strong>; }\r\n',
 'parent.gsx':'import .leaf;\nfn Card() { return <Leaf />; }\n',
 'app.gsx':'import .parent;\nfn App() { return <main><Included /><Card /></main>; }\n',
}
for name,body in inputs.items():(tree/name).write_bytes(body.encode())
env={**os.environ,'GANDR_PROJECT_ROOT':str(ROOT),'GANDR_REPO_ROOT':str(ROOT)}

def compile_observed(binary,folder,expected_text="café",loaded=tuple(inputs)):
    counts=None;fd=None;watch={}
    if sys.platform.startswith('linux'):
        libc=ctypes.CDLL(None,use_errno=True)
        libc.inotify_init1.argtypes=[ctypes.c_int];libc.inotify_init1.restype=ctypes.c_int
        libc.inotify_add_watch.argtypes=[ctypes.c_int,ctypes.c_char_p,ctypes.c_uint32];libc.inotify_add_watch.restype=ctypes.c_int
        fd=libc.inotify_init1(os.O_NONBLOCK|os.O_CLOEXEC);assert fd>=0,ctypes.get_errno()
        for name in inputs:
            wd=libc.inotify_add_watch(fd,os.fsencode(tree/name),0x20|0x10)
            assert wd>=0,ctypes.get_errno();watch[wd]=name
    try:
        r=subprocess.run([str(binary),str(tree/'app.gsx'),'--include',str(tree/'included.gsx'),'--out',str(folder),'--namespace','load_fixture'],cwd=ROOT,env=env,text=True,capture_output=True)
        assert r.returncode==0,r.stdout+r.stderr
        if fd is not None:
            counts={name:0 for name in inputs}
            while True:
                try:data=os.read(fd,65536)
                except BlockingIOError:break
                offset=0
                while offset<len(data):
                    wd,mask,cookie,length=struct.unpack_from('iIII',data,offset);offset+=16+length
                    assert not mask&0x4000,'inotify queue overflow'
                    if mask&0x20:counts[watch[wd]]+=1
    finally:
        if fd is not None:os.close(fd)
    manifest=json.loads((folder/'manifest.json').read_text())
    hashes={x['path']:x['sha256'] for x in manifest['dependencies']}
    assert set(hashes)=={str(tree/name) for name in loaded}
    for name in loaded:assert hashes[str(tree/name)]==hashlib.sha256((tree/name).read_bytes()).hexdigest(),name
    model=(folder/'load_fixture.goose').read_text();assert 'shared' in model and expected_text in model
    return counts

current=compile_observed(ROOT/'build/gsxc',OUT/'current')
expected={'included.gsx':1,'leaf.gsx':1,'parent.gsx':2,'app.gsx':3}
if current is not None:assert current==expected,current
before=None
if a.before:
    before=compile_observed(a.before.resolve(),OUT/'before')
    if before is not None:assert before=={'included.gsx':2,'leaf.gsx':2,'parent.gsx':2,'app.gsx':3},before
    for name in ('load_fixture.goose','client.goose','manifest.json'):
        assert (OUT/'before'/name).read_bytes()==(OUT/'current'/name).read_bytes(),name
# Mutation of a no-import dependency must still change the captured raw hash.
(tree/'leaf.gsx').write_bytes('fn Leaf() { return <strong>changed 🦢</strong>; }\r\n'.encode())
changed=compile_observed(ROOT/'build/gsxc',OUT/'changed','changed 🦢');assert changed==current
first=json.loads((OUT/'current/manifest.json').read_text());second=json.loads((OUT/'changed/manifest.json').read_text());assert first['sourceSha256']!=second['sourceSha256']
(tree/'app.gsx').write_text('fn App() { return <main><Included /><p>café</p></main>; }\n')
standalone=compile_observed(ROOT/'build/gsxc',OUT/'standalone',loaded=('included.gsx','app.gsx'))
if standalone is not None:assert standalone=={'included.gsx':1,'leaf.gsx':0,'parent.gsx':0,'app.gsx':2},standalone
if a.before:
    standalone_before=compile_observed(a.before.resolve(),OUT/'standalone-before',loaded=('included.gsx','app.gsx'))
    if standalone_before is not None:assert standalone_before=={'included.gsx':2,'leaf.gsx':0,'parent.gsx':0,'app.gsx':3}
    for name in ('load_fixture.goose','client.goose','manifest.json'):
        assert (OUT/'standalone-before'/name).read_bytes()==(OUT/'standalone'/name).read_bytes(),name
(OUT/'read-counts.json').write_text(json.dumps({'platform':sys.platform,'actualOpenCounts':current,'beforeOpenCounts':before,'standaloneOpenCounts':standalone,'beforeArtifactsIdentical':bool(a.before),'rawCRLFHashesChecked':True,'changedLeafInvalidates':True,'fullSuiteRun':False},indent=2)+'\n')
print('PASS module source opens: include/leaf once, importing parent/root restored; raw hashes and invalidation preserved')

"""Exact captured Source data and one relocated reader reload/failure trace."""
from pathlib import Path
import hashlib,json,subprocess,tempfile
ROOT=Path(__file__).resolve().parents[1];OUT=ROOT/'build/source-index-data';OUT.mkdir(exist_ok=True)
base=ROOT/'build/site-examples/source-map';data=(base/'sources.json').read_bytes();catalog=json.loads(data)
assert (base/'revision.txt').read_text()==hashlib.sha256(data).hexdigest()+'\n'
assert (base/'example_sources.goose').read_bytes()==(ROOT/'website/host/source_index/example_sources.goose').read_bytes()
files=0
for name,item in catalog['examples'].items():
    file,sha=item['info'].rsplit('|',1)
    assert item['source'].encode()==(ROOT/file).read_bytes(),name
    assert hashlib.sha256(item['source'].encode()).hexdigest()==sha,name
    for entry in item['files']:
        assert entry['bytes'].encode()==(ROOT/entry['path']).read_bytes(),(name,entry['path']);files+=1
probe=OUT/'probe.goose';probe.write_text('''import std; import os;
import sha256 from "../../packages/compiler";
import example_sources from "../site-examples/source-map";
fn replace(name:const u8[:]) {var data:u8[>..]=[];var revision:u8[>..]=[];
 assert(read_file(name,data));assert(read_file(str(name,".sha"),revision));
 assert(write_file("build/site-examples/source-map/sources.json",data));
 assert(write_file("build/site-examples/source-map/revision.txt",revision));}
fn main() {
 let argv=args();var value:u8[>..]=[];
 if argv.len>1 {assert(!example_sources::refresh());assert(!example_sources::source("Example",value));print("PASS invalid cold snapshot");return;}
 assert(example_sources::source("Example",value));assert(value=="first <&> 🦆");value.clear();
 assert(example_sources::info("Example",value) && value=="source.gsx|first");value.clear();
 assert(example_sources::aliases("Example",value) && value=="Example\\n");value.clear();
 example_sources::map(value);assert(value=="Example|/source/example/Example|generated-\\n");value.clear();
 var path:u8[>..]=[];assert(example_sources::file("Example",0,path,value));assert(path=="source.gsx" && value=="first <&> 🦆");
 assert(!example_sources::file("Example",-1,path,value));assert(!example_sources::file("Example",1,path,value));
 assert(!example_sources::source("../../outside",value));
 replace("second.json");
 value.clear();assert(example_sources::source("Example",value) && value=="first <&> 🦆");
 path.clear();path.append("/old/");example_sources::canonical_example(path);assert(path=="/new");
 value.clear();assert(example_sources::source("Example",value) && value=="second");
 replace("corrupt.json");assert(example_sources::refresh());value.clear();assert(example_sources::source("Example",value) && value=="second");
 replace("malformed.json");assert(example_sources::refresh());value.clear();assert(example_sources::source("Example",value) && value=="second");
 print("PASS data reader exact bytes, pinned request, reload, and last-good rejection");
}
''')
subprocess.run([str(ROOT/'scripts/goose'),'build','--debug','-o',str(OUT/'probe'),str(probe)],cwd=ROOT,check=True)
with tempfile.TemporaryDirectory(prefix='source-data-',dir=OUT) as raw:
    folder=Path(raw);published=folder/'build/site-examples/source-map';published.mkdir(parents=True)
    def payload(text):
        return json.dumps({'version':1,'map':'Example|/source/example/Example|generated-\n','redirects':[{'from':'/old','to':'/new'}],
            'examples':{'Example':{'source':text,'info':'source.gsx|first','aliases':'Example\n','files':[{'path':'source.gsx','bytes':text}]}}},ensure_ascii=False).encode()
    first=payload('first <&> 🦆');second=payload('second')
    (published/'sources.json').write_bytes(first);(published/'revision.txt').write_text(hashlib.sha256(first).hexdigest()+'\n')
    for name,body,sha in [('second.json',second,hashlib.sha256(second).hexdigest()),('corrupt.json',b'corrupt','0'*64),('malformed.json',b'{}',hashlib.sha256(b'{}').hexdigest())]:
        (folder/name).write_bytes(body);(folder/(name+'.sha')).write_text(sha+'\n')
    trace=subprocess.check_output([str(OUT/'probe')],cwd=folder,text=True)
    # Last trace left a checksum-correct but invalid schema; a new reader must reject it.
    trace+=subprocess.check_output([str(OUT/'probe'),'invalid'],cwd=folder,text=True)
    (OUT/'reader-trace.log').write_text(trace)
# The normal bundle copier consumes the checked export inventory. Verify the
# new runtime data travels through that path without building/packaging an SDK.
import sys
sys.path.insert(0,str(ROOT/'website'))
from buildtools.native_bundle import package
with tempfile.TemporaryDirectory(prefix='source-bundle-',dir=OUT) as raw:
    root=Path(raw);project=root/'build/website-source';runtime=project/'build/site-examples/source-map';runtime.mkdir(parents=True)
    inventory={}
    for leaf in ['sources.json','revision.txt']:
        value=(base/leaf).read_bytes();(runtime/leaf).write_bytes(value)
        inventory['build/site-examples/source-map/'+leaf]=hashlib.sha256(value).hexdigest()
    (project/'.producer-files.json').write_text(json.dumps({'files':inventory}))
    native=project/'build/gandr/native';native.parent.mkdir();native.write_bytes((OUT/'probe').read_bytes())
    generation='a'*64;(project/'source-generation').write_text(generation+'\n')
    package(root,'build/dist',{'native':native.relative_to(root).as_posix(),'nativeSha256':hashlib.sha256(native.read_bytes()).hexdigest(),'generation':generation})
    packed=json.loads((root/'build/dist/manifest.json').read_text())['files']
    assert all(packed[name]==sha for name,sha in inventory.items())
(OUT/'reader-proof.json').write_text(json.dumps({'passed':True,'capturedExamples':len(catalog['examples']),'exactProjectFiles':files,
    'relocatedReader':True,'requestSnapshotPinning':True,'validReload':True,'corruptAndMalformedRetainLastGood':True,'invalidColdRejected':True,'checkedBundleResources':True},indent=2)+'\n')
print(trace,end='');print('PASS captured Source data fidelity:',len(catalog['examples']),'entries,',files,'files')

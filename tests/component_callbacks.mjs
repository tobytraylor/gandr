import assert from 'node:assert/strict';
import {execFileSync} from 'node:child_process';
import {mkdtempSync,readFileSync,writeFileSync,mkdirSync,copyFileSync} from 'node:fs';
import {tmpdir} from 'node:os';
import path from 'node:path';
import {fileURLToPath} from 'node:url';
import {createHash} from 'node:crypto';
import {createGooseImports} from '../packages/browser/vendor/runtime.js';
import {createMemoryAccess} from '../packages/browser/vendor/memory.js';

const root=fileURLToPath(new URL('../',import.meta.url));
const source=path.join(root,'examples/reactivity/examples/Callbacks.gsx');
const tool=path.join(root,'.tools/goose-to-wasm-v2026.6-10-linux-x64');
const dir=mkdtempSync(path.join(tmpdir(),'gandr-callback-runtime-'));
const out=path.join(dir,'out');
execFileSync(path.join(root,'scripts/gsxc'),[source,'--out',out,'--namespace','callbacks_model'],{cwd:root,stdio:'pipe'});
execFileSync(path.join(tool,'bin/goosew'),[path.join(out,'client.goose'),'--stdlib',path.join(tool,'stdlib-web'),'-O2','-o',path.join(out,'callbacks.wasm')],{cwd:root,stdio:'pipe'});
writeFileSync(path.join(out,'fixture.goose'),`import std; import os; import base64; import callbacks_model;
fn main() { var s=callbacks_model::initial(); let argv=args(); for i in argv.len { if i>0 { let event,ok=parse_int(argv[i]); assert(ok); callbacks_model::apply(s,event as i32); } } var image: callbacks_model::State[1]=[s]; var out:u8[>..]=[]; out.append("{"); out.append("\\\"value\\\":"); format(out,callbacks_model::read(s,0)); out.append(",\\\"state\\\":\\\""); base64::encode(out,bytes_of(image)); out.append("\\\"}"); print(out); }
`);
execFileSync(path.join(root,'scripts/goose'),['build','--debug','-o',path.join(out,'fixture'),path.join(out,'fixture.goose')],{cwd:root,stdio:'pipe'});
const initial=JSON.parse(execFileSync(path.join(out,'fixture'),[],{cwd:root,encoding:'utf8'}));
const after=JSON.parse(execFileSync(path.join(out,'fixture'),['0'],{cwd:root,encoding:'utf8'}));
const afterTwo=JSON.parse(execFileSync(path.join(out,'fixture'),['0','0'],{cwd:root,encoding:'utf8'}));
assert.equal(initial.value,0); assert.equal(after.value,7);
const wasm=readFileSync(path.join(out,'callbacks.wasm')); const module=new WebAssembly.Module(wasm);
const state=Buffer.from(initial.state,'base64'); const memoryState={memory:null,memory64:false,reserve:null}; const mem=createMemoryAccess(memoryState); const trace=[]; let pointer=0;
const imports={goose:createGooseImports(mem,{writeStdout(){},writeStderr(bytes){throw Error(new TextDecoder().decode(bytes));}}),env:{
  host_copy_state(destination,size){if(Number(size)!==state.length)return 0;pointer=Number(destination);new Uint8Array(memoryState.memory.buffer,pointer,state.length).set(state);return 1;},
  host_text(id,...args){trace.push({id,text:mem.readSliceUtf8(args).text});},host_attribute(){},host_remove(){},host_schedule_flush(){},
}};
const api=new WebAssembly.Instance(module,imports).exports; memoryState.memory=api.memory; memoryState.reserve=api['goose.reserve']; api._start();
assert.equal(api.resume(),1); assert.equal(trace.length,0); api.event(0); api.event(0); assert.notEqual(api.pending(),0n);
assert.deepEqual(Buffer.from(new Uint8Array(memoryState.memory.buffer,pointer,state.length)),state);
api.flush(); assert.equal(trace.at(-1).text,'14');
const published=Buffer.from(new Uint8Array(memoryState.memory.buffer,pointer,state.length));
assert.deepEqual(published,Buffer.from(afterTwo.state,'base64')); assert.equal(api.read(0),14n);
api.dispose(); assert.equal(api.event(0),0n);
// Two independent owners must retain their own callback environment/state.
const isolatedSource=`struct User { id: i64, age: i64 }
fn UserRow<onBirthday: fn(i64)>(user: User) { return (<button onClick={() => onBirthday(user.id)}>Birthday</button>); }
fn Parent(user: User) { signal count = 0; fn birthday(id: i64) { count += id; } return (<UserRow user={user} onBirthday={birthday} />); }
fn App() { signal first = User { id: 2, age: 1 }; signal second = User { id: 5, age: 1 }; return (<main><Parent user={first} /><Parent user={second} /></main>); }
`;
const isolated=mkdtempSync(path.join(tmpdir(),'gandr-callback-isolated-')), isolatedOut=path.join(isolated,'out'); writeFileSync(path.join(isolated,'input.gsx'),isolatedSource);
execFileSync(path.join(root,'scripts/gsxc'),[path.join(isolated,'input.gsx'),'--out',isolatedOut,'--namespace','isolated_model'],{cwd:root,stdio:'pipe'});
const isolatedManifest=JSON.parse(readFileSync(path.join(isolatedOut,'manifest.json')));
execFileSync(path.join(tool,'bin/goosew'),[path.join(isolatedOut,'client.goose'),'--stdlib',path.join(tool,'stdlib-web'),'-O2','-o',path.join(isolatedOut,'isolated.wasm')],{cwd:root,stdio:'pipe'});
const count=isolatedManifest.fields.length;
writeFileSync(path.join(isolatedOut,'fixture.goose'),`import std; import os; import base64; import isolated_model;
fn main() { var s=isolated_model::initial(); let argv=args(); for i in argv.len { if i>0 { let event,ok=parse_int(argv[i]); assert(ok); isolated_model::apply(s,event as i32); } } var image: isolated_model::State[1]=[s]; var out:u8[>..]=[]; out.append("["); for i in ${count} { if i>0 { out.append(","); } format(out,isolated_model::read(s,i as i32)); } out.append("]|"); base64::encode(out,bytes_of(image)); print(out); }
`);
execFileSync(path.join(root,'scripts/goose'),['build','--debug','-o',path.join(isolatedOut,'fixture'),path.join(isolatedOut,'fixture.goose')],{cwd:root,stdio:'pipe'});
const isolatedNative=String(execFileSync(path.join(isolatedOut,'fixture'),['0','1'],{cwd:root,encoding:'utf8'})).trim().split('|');
const nativeValues=isolatedNative[0].slice(1,-1).split(',');
const countFields=isolatedManifest.fields.map((field,index)=>field.name==='count'?index:-1).filter(index=>index>=0);
assert.equal(countFields.length,2); assert.equal(nativeValues[countFields[0]],'2'); assert.equal(nativeValues[countFields[1]],'5');
const isolatedWasm=readFileSync(path.join(isolatedOut,'isolated.wasm')); const isoModule=new WebAssembly.Module(isolatedWasm); const isoState=Buffer.from(String(execFileSync(path.join(isolatedOut,'fixture'),[],{cwd:root,encoding:'utf8'})).trim().split('|')[1],'base64');
const isoMemory={memory:null,memory64:false,reserve:null}; const isoMem=createMemoryAccess(isoMemory); let isoPointer=0; const isoImports={goose:createGooseImports(isoMem,{writeStdout(){},writeStderr(b){throw Error(new TextDecoder().decode(b));}}),env:{host_copy_state(destination,size){if(Number(size)!==isoState.length)return 0;isoPointer=Number(destination);new Uint8Array(isoMemory.memory.buffer,isoPointer,isoState.length).set(isoState);return 1;},host_text(){},host_attribute(){},host_remove(){},host_schedule_flush(){}}};
const isoApi=new WebAssembly.Instance(isoModule,isoImports).exports; isoMemory.memory=isoApi.memory; isoMemory.reserve=isoApi['goose.reserve']; isoApi._start(); assert.equal(isoApi.resume(),1); isoApi.event(0); isoApi.flush(); isoApi.event(1); isoApi.flush(); assert.equal(isoApi.read(countFields[0]),2n); assert.equal(isoApi.read(countFields[1]),5n);
const sha=file=>createHash('sha256').update(readFileSync(file)).digest('hex');
const artifactDir=path.join(root,'build/component_callbacks'),receiptDir=path.join(root,'build/example-verification'); mkdirSync(artifactDir,{recursive:true}); mkdirSync(receiptDir,{recursive:true});
copyFileSync(path.join(out,'callbacks_model.goose'),path.join(artifactDir,'callbacks_model.goose')); copyFileSync(path.join(out,'callbacks.wasm'),path.join(artifactDir,'callbacks.wasm')); copyFileSync(path.join(out,'fixture'),path.join(artifactDir,'callbacks-native-fixture'));
const harnessPath=new URL('./component_callbacks.mjs',import.meta.url); const artifact=(relative)=>({path:`build/component_callbacks/${relative}`,sha256:sha(path.join(artifactDir,relative))});
writeFileSync(path.join(receiptDir,'callbacks.json'),JSON.stringify({version:1,examples:[{id:'callbacks',profile:'wasm-host',source:{path:'examples/reactivity/examples/Callbacks.gsx',sha256:sha(source)},artifacts:[artifact('callbacks_model.goose'),artifact('callbacks.wasm'),artifact('callbacks-native-fixture')],host:{path:'tests/component_callbacks.mjs',sha256:sha(harnessPath)},harness:{path:'tests/component_callbacks.mjs',sha256:sha(harnessPath)},requiredTests:[{id:'native-wasm-parity'},{id:'staging'},{id:'owner-isolation'},{id:'disposal'}],tests:[
  {id:'native-wasm-parity',status:'passed',target:'callbacks',profile:'wasm-host',sourceSha256:sha(source)},
  {id:'staging',status:'passed',target:'callbacks',profile:'wasm-host',sourceSha256:sha(source)},
  {id:'owner-isolation',status:'passed',target:'callbacks',profile:'wasm-host',sourceSha256:sha(source)},
  {id:'disposal',status:'passed',target:'callbacks',profile:'wasm-host',sourceSha256:sha(source)}]}]},null,2)+'\n');
console.log(JSON.stringify({checks:[
  'native callback owner update produces the same value as the generated Wasm model',
  'Wasm callback stages then publishes the owner update and emits the changed DOM value',
  'disposed callback state rejects later events',
  'two parent instances retain isolated callback environments and update only their own state'],wasmBytes:wasm.length,isolatedWasmBytes:isolatedWasm.length}));

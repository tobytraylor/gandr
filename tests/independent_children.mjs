import assert from 'node:assert/strict';
import {readFileSync,writeFileSync} from 'node:fs';
import {createGooseImports} from '../packages/browser/vendor/runtime.js';
import {createMemoryAccess} from '../packages/browser/vendor/memory.js';
import {createSolid} from '../packages/browser/solid-bridge.js';
const dir=new URL('../build/independent_children/',import.meta.url),checks=[];
const memory={memory:null,memory64:false,reserve:null};let wasmOutput='';
const goose=createGooseImports(createMemoryAccess(memory),{writeStdout:b=>wasmOutput+=new TextDecoder().decode(b),writeStderr:b=>{throw Error(new TextDecoder().decode(b));}});
const instance=new WebAssembly.Instance(new WebAssembly.Module(readFileSync(new URL('conformance.wasm',dir))),{goose,env:{gs_os_arg_count:()=>0n,gs_os_arg:()=>{throw Error('unexpected argument');},gs_os_write_file:()=>{throw Error('unexpected file write');}}});
memory.memory=instance.exports.memory;memory.reserve=instance.exports['goose.reserve'];instance.exports._start();assert.equal(wasmOutput,readFileSync(new URL('native-output.txt',dir),'utf8'));checks.push('13 native/Wasm lifecycle cases agree');
const nestedMemory={memory:null,memory64:false,reserve:null};let nestedOutput='';
const nestedGoose=createGooseImports(createMemoryAccess(nestedMemory),{writeStdout:b=>nestedOutput+=new TextDecoder().decode(b),writeStderr:b=>{throw Error(new TextDecoder().decode(b));}});
const nested=new WebAssembly.Instance(new WebAssembly.Module(readFileSync(new URL('../independent_children_nested/conformance.wasm',dir))),{goose:nestedGoose});
nestedMemory.memory=nested.exports.memory;nestedMemory.reserve=nested.exports['goose.reserve'];nested.exports._start();
assert.equal(nestedOutput,readFileSync(new URL('../independent_children_nested/native-output.txt',dir),'utf8'));checks.push('nested parent retirement, owned rich results and retired computation match native');
const targets=new Map(),requests=[],effects=[];
const dom={querySelector(selector){if(!targets.has(selector))targets.set(selector,{textContent:'',setAttribute(){},removeAttribute(){},remove(){}});return targets.get(selector);}};
let app;
app=await createSolid(new WebAssembly.Module(readFileSync(new URL('../public/independent-children.wasm',dir))),readFileSync(new URL('state.bin',dir)),{
 document:dom,fetch:(url,options)=>new Promise(resolve=>{requests.push({key:new URL(url,'http://127.0.0.1').pathname.split('/').pop(),resolve,signal:options?.signal});}),
 writeStdout:b=>effects.push({text:new TextDecoder().decode(b),writes:app?.metrics.textWrites.length??0}),
});
const read=()=>[0,1,2,3,4].map(i=>Number(app.exports.read(i)));
async function until(test){for(let i=0;i<100;i++){if(test())return;await new Promise(r=>setTimeout(r,2));}assert(test(),'condition timed out');}
const release=list=>{for(const r of list)r.resolve(new Response(r.key));};
assert(app.accepted);assert.deepEqual(read(),[10,3,54,3,54]);assert.equal(requests.length,0);assert.equal(app.metrics.textWrites.length,0);checks.push('completed SSR resumes without requests or initial DOM writes');
app.exports.event(0);await until(()=>requests.length===2);const left=requests.slice();
app.exports.event(2);await until(()=>requests.length===4);const right=requests.slice(2);
release(right);await until(()=>app.exports.read(3)===4n);assert.deepEqual(read(),[10,3,54,4,58]);assert.equal(app.exports.status(),1);assert.equal(left.filter(r=>r.signal?.aborted).length,0);
release(left);await until(()=>app.exports.status()===2);assert.deepEqual(read(),[10,4,58,4,58]);checks.push('fast child publishes while sibling remains pending; effects follow DOM');
assert(effects.some(e=>e.text.includes('58')&&e.writes>0));
let at=requests.length;app.exports.event(4);await until(()=>requests.length===at+4);release(requests.slice(at,at+2));await new Promise(r=>setTimeout(r,10));assert.deepEqual(read(),[10,4,58,4,58]);release(requests.slice(at+2));await until(()=>app.exports.status()===2);assert.deepEqual(read(),[11,4,62,4,62]);checks.push('shared input and both children publish together');
at=requests.length;app.exports.event(0);app.exports.event(2);await until(()=>requests.length===at+4);release(requests.slice(at,at+2));await new Promise(r=>setTimeout(r,10));assert.deepEqual(read(),[11,4,62,4,62]);release(requests.slice(at+2));await until(()=>app.exports.status()===2);assert.deepEqual(read(),[11,5,66,5,66]);checks.push('one microtask with both local writes remains coherent');
at=requests.length;app.exports.event(0);await until(()=>requests.length===at+2);const stale=requests.slice(at);const generation=app.exports.component_generation(1);assert(generation>0n);assert.equal(app.exports.dispose_child(1,generation),1);assert.equal(app.exports.dispose_child(1,generation),0);await until(()=>app.tasks.pending()===0);assert(stale.every(r=>r.signal.aborted));
app.exports.event(0);await new Promise(r=>setTimeout(r,5));assert.equal(requests.length,at+2);release(stale);await new Promise(r=>setTimeout(r,5));assert.deepEqual(read(),[11,5,66,5,66]);
at=requests.length;app.exports.event(2);await until(()=>requests.length===at+2);release(requests.slice(at));await until(()=>app.exports.read(3)===6n);assert.deepEqual(read(),[11,5,66,6,70]);checks.push('host lifecycle retirement aborts exclusive work and rejects retired events; sibling survives');
app.dispose();assert.equal(app.exports.component_generation(2),0n);checks.push('root disposal retires descendant handles');
writeFileSync(new URL('focused-checks.json',dir),JSON.stringify({date:new Date().toISOString(),source:'examples/async/IndependentChildren.gsx',checks,nativeCases:wasmOutput.trim().split('\n'),scope:'Static ownership, coherent/disjoint publication, lifecycle interop; no dynamic DOM removal, boundaries, shared tasks or streaming SSR.',fullSuiteRun:false},null,2)+'\n');console.log(`${checks.length} focused Wasm/host checks passed`);

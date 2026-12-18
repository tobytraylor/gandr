// Shared native/Wasm semantics plus a real generated Wasm client with held I/O.
import assert from 'node:assert/strict';
import {readFileSync,writeFileSync} from 'node:fs';
import {createGooseImports} from '../packages/browser/vendor/runtime.js';
import {createMemoryAccess} from '../packages/browser/vendor/memory.js';
import {createSolid} from '../packages/browser/solid-bridge.js';
const directory=new URL('../build/branch-dependencies/',import.meta.url),checks=[];
const native=readFileSync(new URL('native-output.txt',directory),'utf8');let output='';
const memory={memory:null,memory64:false,reserve:null};
const goose=createGooseImports(createMemoryAccess(memory),{writeStdout:b=>output+=new TextDecoder().decode(b),writeStderr:b=>{throw Error(new TextDecoder().decode(b));}});
const {instance}=await WebAssembly.instantiate(readFileSync(new URL('conformance.wasm',directory)),{goose,env:{gs_os_arg_count:()=>0n,gs_os_arg:()=>{throw Error('unexpected argument read');},gs_os_write_file:()=>{throw Error('unexpected guest file write');}}});
memory.memory=instance.exports.memory;memory.reserve=instance.exports['goose.reserve'];instance.exports._start();assert.equal(output,native);
checks.push({target:'native/wasm',check:'Six ownership/dependency scenarios have identical assertion output'});
const targets=['true','1','20','10'].map(textContent=>({textContent})),held=[];
const dom={querySelector(selector){const match=selector.match(/^\[data-gs-text="(\d+)"\]$/);if(match)return targets[Number(match[1])];if(selector==='#solid-view')return{remove(){}};return null;}};
const app=await createSolid(new WebAssembly.Module(readFileSync(new URL('client.wasm',directory))),readFileSync(new URL('state.bin',directory)),{document:dom,fetch:(url,options)=>new Promise(resolve=>held.push({url,options,resolve}))});
const wait=async fn=>{for(let i=0;i<200;i++){if(fn())return;await new Promise(resolve=>setTimeout(resolve,5));}throw Error('Conditional async proof timed out');};
try{
 assert(app.accepted);assert.equal(held.length,0);
 app.exports.event(2);await wait(()=>app.exports.read(2)===21n);assert.equal(held.length,0);
 checks.push({target:'wasm-host',check:'Completed state resumes and inactive edits publish without requests'});
 app.exports.event(1);await wait(()=>held.length===1);const active=held[0];
 app.exports.event(2);await new Promise(resolve=>queueMicrotask(resolve));
 assert.equal(held.length,1);assert(!active.options.signal.aborted);assert.deepEqual(targets.map(t=>t.textContent),['true','1','21','10']);
 active.resolve(new Response('2'));await wait(()=>app.exports.status()===2);
 assert.deepEqual(targets.map(t=>t.textContent),['true','2','22','20']);
 checks.push({target:'wasm-host',check:'An inactive edit preserves the same pending request and coherent DOM publication'});
 app.exports.event(1);await wait(()=>held.length===2);const obsolete=held[1];
 app.exports.event(0);await wait(()=>held.length===3);assert(obsolete.options.signal.aborted);
 held[2].resolve(new Response('22'));await wait(()=>app.exports.status()===2);
 obsolete.resolve(new Response('999'));await wait(()=>app.tasks.trace[1].accepted===false);
 assert.deepEqual(targets.map(t=>t.textContent),['false','3','22','2200']);
 checks.push({target:'wasm-host',check:'Branch switches cancel old I/O; a host that ignores abort cannot publish its late result'});
}finally{app.dispose();}
writeFileSync(new URL('wasm-checks.json',directory),JSON.stringify({checks,fullSuiteRun:false,benchmarksRun:false},null,2)+'\n');
console.log(checks.length,'conditional async native/Wasm observations passed');

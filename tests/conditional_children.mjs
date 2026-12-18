import assert from 'node:assert/strict';
import {readFileSync,writeFileSync} from 'node:fs';
import {createGooseImports} from '../packages/browser/vendor/runtime.js';
import {createMemoryAccess} from '../packages/browser/vendor/memory.js';
import {createSolid} from '../packages/browser/solid-bridge.js';
const dir=new URL('../build/conditional_children/',import.meta.url),checks=[];
const memory={memory:null,memory64:false,reserve:null};let output='';
const goose=createGooseImports(createMemoryAccess(memory),{writeStdout:b=>output+=new TextDecoder().decode(b),writeStderr:b=>{throw Error(new TextDecoder().decode(b));}});
const instance=new WebAssembly.Instance(new WebAssembly.Module(readFileSync(new URL('conformance.wasm',dir))),{goose,env:{gs_os_arg_count:()=>0n,gs_os_arg:()=>{throw Error('unexpected argument');},gs_os_write_file:()=>{throw Error('unexpected file write');}}});
memory.memory=instance.exports.memory;memory.reserve=instance.exports['goose.reserve'];instance.exports._start();assert.equal(output,readFileSync(new URL('native-output.txt',dir),'utf8'));checks.push('native/Wasm conditional lifecycle cases match');
const edgeMemory={memory:null,memory64:false,reserve:null};let edgeOutput='';
const edgeGoose=createGooseImports(createMemoryAccess(edgeMemory),{writeStdout:b=>edgeOutput+=new TextDecoder().decode(b),writeStderr:b=>{throw Error(new TextDecoder().decode(b));}});
const edge=new WebAssembly.Instance(new WebAssembly.Module(readFileSync(new URL('../conditional_children_edge/conformance.wasm',dir))),{goose:edgeGoose});edgeMemory.memory=edge.exports.memory;edgeMemory.reserve=edge.exports['goose.reserve'];edge.exports._start();assert.equal(edgeOutput,readFileSync(new URL('../conditional_children_edge/native-output.txt',dir),'utf8'));checks.push('native/Wasm edge cases match: hidden computation, seed preservation, nested static owners, pure DOM branch and epoch exhaustion');
for(const [file,visible,generation]of[['state.bin',0n,0n],['state-mounted.bin',1n,2n]]){
 const targets=new Map();const dom={querySelector(key){if(!targets.has(key))targets.set(key,{textContent:'',setAttribute(){},removeAttribute(){},remove(){}});return targets.get(key);}};
 let requests=0;const effects=[];
 const app=await createSolid(new WebAssembly.Module(readFileSync(new URL('../public/conditional-children.wasm',dir))),readFileSync(new URL(file,dir)),{document:dom,fetch:()=>{requests++;throw Error('resumption must not fetch');},writeStdout:b=>effects.push(new TextDecoder().decode(b))});
 assert(app.accepted);assert.equal(app.exports.read(0),visible);assert.equal(app.exports.component_generation(1),generation);assert.equal(requests,0);assert.equal(app.metrics.textWrites.length,0);assert.equal(app.metrics.branchWrites.length,0);assert.equal(app.tasks.trace.length,0);app.dispose();checks.push(`${file}: no-refetch/no-DOM-rewrite resumption with matching ownership generations`);
}
writeFileSync(new URL('focused-checks.json',dir),JSON.stringify({date:new Date().toISOString(),source:'examples/async/ConditionalChildren.gsx',checks,nativeCases:output.trim().split('\n'),fullSuiteRun:false},null,2)+'\n');console.log(`${checks.length} conditional Wasm/resumption checks passed`);

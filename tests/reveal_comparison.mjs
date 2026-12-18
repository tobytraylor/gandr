import assert from 'node:assert/strict';
import {readFileSync,writeFileSync} from 'node:fs';
import {createGooseImports} from '../packages/browser/vendor/runtime.js';
import {createMemoryAccess} from '../packages/browser/vendor/memory.js';
import {createSolid} from '../packages/browser/solid-bridge.js';
const dir=new URL('../build/reveal/',import.meta.url),memory={memory:null,memory64:false,reserve:null};let output='';
const goose=createGooseImports(createMemoryAccess(memory),{writeStdout:b=>output+=new TextDecoder().decode(b),writeStderr:b=>{throw Error(new TextDecoder().decode(b));}});
const wasm=new WebAssembly.Instance(new WebAssembly.Module(readFileSync(new URL('conformance.wasm',dir))),{goose,env:{gs_os_arg_count:()=>0n,gs_os_arg:()=>{throw Error('unexpected argument');},gs_os_write_file:()=>{throw Error('unexpected write');}}});
memory.memory=wasm.exports.memory;memory.reserve=wasm.exports['goose.reserve'];wasm.exports._start();
assert.equal(output,readFileSync(new URL('native-output.txt',dir),'utf8'));
const checks=['twelve-job/keyed-remount lifecycle cases match native outcomes'];
const client=new WebAssembly.Module(readFileSync(new URL('../public/reveal-boundaries.wasm',dir)));
for(const [file,accepted] of [['ready.bin',true],['pending.bin',false]]){
 const app=await createSolid(client,readFileSync(new URL(file,dir)),{document:{querySelector(){return {textContent:'',setAttribute(){},removeAttribute(){},remove(){}};}},fetch:()=>{throw Error('resume must not fetch');}});
 assert.equal(app.accepted,accepted);assert.equal(app.tasks.trace.length,0);assert.equal(app.metrics.branchWrites.length,0);if(accepted)assert.equal(app.exports.read(14),4n);app.dispose();checks.push(file+': completed image resumes silently; pending image rejects');
}
writeFileSync(new URL('comparison-checks.json',dir),JSON.stringify({checks,lifecycleCases:output.trim().split("\n").length,fullSuiteRun:false},null,2)+'\n');console.log(checks.length,'comparison Wasm/resumption checks passed');

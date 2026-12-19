import assert from 'node:assert/strict';
import {readFileSync} from 'node:fs';
import {createGooseImports} from '../packages/browser/vendor/runtime.js';
import {createMemoryAccess} from '../packages/browser/vendor/memory.js';
for(const [folder,count] of [['build/async-focus',4],['build/async-focus/dependencies',2]]) {
const state={memory:null,memory64:false,reserve:null},mem=createMemoryAccess(state);let output='';
const instance=new WebAssembly.Instance(new WebAssembly.Module(readFileSync(folder+'/conformance.wasm')),{goose:createGooseImports(mem,{writeStdout:b=>output+=new TextDecoder().decode(b),writeStderr:b=>{throw Error(new TextDecoder().decode(b));}}),env:{gs_os_arg_count:()=>0n,gs_os_arg:()=>{throw Error("unexpected Wasm argument read");},gs_os_write_file:()=>{throw Error("unexpected Wasm fixture file write");}}});
state.memory=instance.exports.memory;state.reserve=instance.exports['goose.reserve'];instance.exports._start();
assert.equal(output,readFileSync(folder+'/native-output.txt','utf8'));
assert.equal(output.split('\n').filter(line=>line.startsWith('PASS ')).length,count);
}
console.log('PASS six async focus/blur/dependency checks agree in native and Wasm');

import assert from 'node:assert/strict';
import {readFileSync} from 'node:fs';
import {createGooseImports} from '../packages/browser/vendor/runtime.js';
import {createMemoryAccess} from '../packages/browser/vendor/memory.js';
for (const name of ['helper','record']) {
  const state={memory:null,memory64:false,reserve:null},mem=createMemoryAccess(state);let output='';
  const instance=new WebAssembly.Instance(new WebAssembly.Module(readFileSync(`build/async-argument-readiness/${name}/fixture.wasm`)),{goose:createGooseImports(mem,{writeStdout:b=>output+=new TextDecoder().decode(b),writeStderr:b=>{throw Error(new TextDecoder().decode(b));}}),env:{}});
  state.memory=instance.exports.memory;state.reserve=instance.exports['goose.reserve'];instance.exports._start();assert.equal(output.trim(),'2');
}
console.log('PASS native/Wasm argument and record readiness probes agree');

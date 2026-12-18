import assert from 'node:assert/strict';
import {readFileSync,writeFileSync} from 'node:fs';
import {createGooseImports} from '../packages/browser/vendor/runtime.js';
import {createMemoryAccess} from '../packages/browser/vendor/memory.js';
for(const name of ['default','slow']){
 const dir=new URL('../build/async-timeout/'+name+'/',import.meta.url),state={memory:null,memory64:false,reserve:null};let output='';
 const goose=createGooseImports(createMemoryAccess(state),{writeStdout:b=>output+=new TextDecoder().decode(b),writeStderr:b=>{throw Error(new TextDecoder().decode(b));}});
 const wasm=new WebAssembly.Instance(new WebAssembly.Module(readFileSync(new URL('probe.wasm',dir))),{goose});state.memory=wasm.exports.memory;state.reserve=wasm.exports['goose.reserve'];wasm.exports._start();assert.equal(output,readFileSync(new URL('native.txt',dir),'utf8'));
}
writeFileSync(new URL('../build/async-timeout/wasm-checks.json',import.meta.url),JSON.stringify({checks:2,fullSuiteRun:false})+'\n');console.log('Default and slow deadlines agree on native and Wasm');

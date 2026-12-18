import assert from 'node:assert/strict';
import {readFileSync} from 'node:fs';
import {createGooseImports} from '../../../packages/browser/vendor/runtime.js';
import {createMemoryAccess} from '../../../packages/browser/vendor/memory.js';
const output=new URL('../../../build/packages/auth/',import.meta.url);
const bytes=readFileSync(new URL('public-session.wasm',output));
const module=await WebAssembly.compile(bytes);
assert(!WebAssembly.Module.imports(module).some(item=>/random_bytes/.test(item.name)));
const state={memory:null,memory64:false,reserve:null};let stdout='';
const imports=createGooseImports(createMemoryAccess(state),{
 writeStdout:bytes=>{stdout+=new TextDecoder().decode(bytes);},
 writeStderr:bytes=>{throw Error(new TextDecoder().decode(bytes));},
});
const instance=await WebAssembly.instantiate(module,{goose:imports});
state.memory=instance.exports.memory;state.reserve=instance.exports['goose.reserve'];instance.exports._start();
assert.equal(stdout,readFileSync(new URL('public-session.stdout',output),'utf8'));
console.log('PASS public session model executes in Wasm without native entropy imports');

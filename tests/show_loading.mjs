import assert from 'node:assert/strict';
import {readFileSync} from 'node:fs';
import {createGooseImports} from '../packages/browser/vendor/runtime.js';
import {createMemoryAccess} from '../packages/browser/vendor/memory.js';

const root=new URL('../build/show-loading/',import.meta.url);
const memory={memory:null,memory64:false,reserve:null};
let output='';
const goose=createGooseImports(createMemoryAccess(memory),{
  writeStdout:bytes=>output+=new TextDecoder().decode(bytes),
  writeStderr:bytes=>{throw Error(new TextDecoder().decode(bytes));},
});
const instance=new WebAssembly.Instance(new WebAssembly.Module(readFileSync(new URL('conformance.wasm',root))),{
  goose,
  env:{gs_os_arg_count:()=>0n,gs_os_arg:()=>{throw Error('unexpected argument');},gs_os_write_file:()=>{throw Error('unexpected file write');}},
});
memory.memory=instance.exports.memory; memory.reserve=instance.exports['goose.reserve']; instance.exports._start();
assert.equal(output,'PASS Show membership inside Loading cancels, remounts and preserves boundary readiness\n');
console.log('PASS Show inside Loading executes the same branch cancellation/remount lifecycle in Wasm');

import assert from 'node:assert/strict';
import {readFileSync} from 'node:fs';
import {createGooseImports} from '../packages/browser/vendor/runtime.js';
import {createMemoryAccess} from '../packages/browser/vendor/memory.js';
const base=new URL('../build/static-html-dec17/current/',import.meta.url);
const output=[];
const memory={memory:null,memory64:false,reserve:null};
const goose=createGooseImports(createMemoryAccess(memory),{
  writeStdout:b=>output.push(Buffer.from(b)),
  writeStderr:b=>{throw new Error(new TextDecoder().decode(b));},
});
const {instance}=await WebAssembly.instantiate(readFileSync(new URL('coalesce.wasm',base)),{goose});
memory.memory=instance.exports.memory;
memory.reserve=instance.exports['goose.reserve'];
instance.exports._start();
assert.deepEqual(Buffer.concat(output),readFileSync(new URL('coalesce.stdout',base)),'actual Wasm HTML/state bytes must match native');
console.log('PASS actual Wasm static-chunk renderer parity');

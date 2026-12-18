import assert from 'node:assert/strict';
import {readFileSync} from 'node:fs';
import {createGooseImports} from '../../../packages/browser/vendor/runtime.js';
import {createMemoryAccess} from '../../../packages/browser/vendor/memory.js';

const output = new URL('../../../build/packages/i18n/', import.meta.url);
const state = {memory:null, memory64:false, reserve:null};
let observed='';
const imports=createGooseImports(createMemoryAccess(state),{
  writeStdout:bytes=>{observed+=new TextDecoder().decode(bytes);},
  writeStderr:bytes=>{throw Error(new TextDecoder().decode(bytes));},
});
const {instance}=await WebAssembly.instantiate(readFileSync(new URL('example.wasm',output)),{goose:imports});
state.memory=instance.exports.memory;
state.reserve=instance.exports['goose.reserve'];
instance.exports._start();
assert.equal(observed,readFileSync(new URL('expected.txt',import.meta.url),'utf8'));
assert.equal(observed,readFileSync(new URL('example.stdout',output),'utf8'));
console.log('PASS: actual Wasm output matches native English/Spanish interpolation');

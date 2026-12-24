import assert from 'node:assert/strict';
import {readFileSync} from 'node:fs';
import {createGooseImports} from '../packages/browser/vendor/runtime.js';
import {createMemoryAccess} from '../packages/browser/vendor/memory.js';
const out = process.env.GANDR_ASYNC_RECORD_COMPOUND_OUT;
assert.ok(out, 'GANDR_ASYNC_RECORD_COMPOUND_OUT is required');
const state = {memory:null, memory64:false, reserve:null};
let output = '';
const imports = createGooseImports(createMemoryAccess(state), {
  writeStdout: bytes => { output += new TextDecoder().decode(bytes); },
  writeStderr: bytes => { throw Error(new TextDecoder().decode(bytes)); },
});
const {instance} = await WebAssembly.instantiate(readFileSync(`${out}/conformance.wasm`), {goose: imports});
state.memory = instance.exports.memory;
state.reserve = instance.exports['goose.reserve'];
instance.exports._start();
assert.equal(output, readFileSync(`${out}/native.txt`, 'utf8'));
console.log('PASS compound record native/Wasm execution parity');

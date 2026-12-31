import assert from 'node:assert/strict';
import {readFileSync} from 'node:fs';
import {createGooseImports} from '../packages/browser/vendor/runtime.js';
import {createMemoryAccess} from '../packages/browser/vendor/memory.js';

const out = process.env.GANDR_ASYNC_MUTABLE_UPDATES_OUT;
assert.ok(out, 'GANDR_ASYNC_MUTABLE_UPDATES_OUT is required');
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
assert.deepEqual(output.trim().split('\n'), [
  'SUBTRACT 2029943', 'SCALAR 17007090', 'SCALAR IMPLICIT 10',
  'LOOP -28', 'BOOL SNAPSHOT true false', 'TEXT SNAPSHOT old π 🪿 -> awaited 🪿',
  'IMMEDIATE 20285', 'DIVIDE MODULO 103', 'DIVIDE INVALID', 'CANCEL STALE', 'RECORD ROLLBACK CAPACITY', 'TEXT ROLLBACK CAPACITY',
]);
console.log('PASS mutable updates native/Wasm execution parity');

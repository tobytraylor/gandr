import assert from 'node:assert/strict';
import {readFileSync} from 'node:fs';
import {createGooseImports} from '../packages/browser/vendor/runtime.js';
import {createMemoryAccess} from '../packages/browser/vendor/memory.js';

const wasmPath = process.env.GANDR_ASYNC_IMPORTS_WASM;
assert.ok(wasmPath, 'GANDR_ASYNC_IMPORTS_WASM is required');
const state = {memory: null, memory64: false, reserve: null};
let output = '';
const mem = createMemoryAccess(state);
const goose = createGooseImports(mem, {
  writeStdout(bytes) { output += new TextDecoder().decode(bytes); },
  writeStderr(bytes) { throw new Error(new TextDecoder().decode(bytes)); },
});
const {instance} = await WebAssembly.instantiate(readFileSync(wasmPath), {goose});
state.memory = instance.exports.memory;
state.reserve = instance.exports['goose.reserve'];
instance.exports._start();
assert.match(output, /PASS imported helper awaited native completion/);
console.log('PASS imported helper actual Wasm execution');

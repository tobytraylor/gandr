// Handwritten semantic comparison for the source-backed async record scenario;
// the native/Wasm proof is the generated conformance run below.
import assert from 'node:assert/strict';
import {app as App} from '../examples/async/MutableRecord.js';
import {readFileSync} from 'node:fs';
import {createGooseImports} from '../packages/browser/vendor/runtime.js';
import {createMemoryAccess} from '../packages/browser/vendor/memory.js';
const out = process.env.GANDR_ASYNC_MUTABLE_RECORD_OUT;
const state = {memory: null, memory64: false, reserve: null};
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
console.log('PASS mutable record native/Wasm execution');
const pending = [];
const seen = [];
const result = App(0, id => new Promise(resolve => pending.push({id, resolve})), value => seen.push(value));
assert.deepEqual(pending.map(item => item.id), [0]);
pending.shift().resolve(1);
for (let turn = 0; turn < 8; turn++) await Promise.resolve();
assert.deepEqual(pending.map(item => item.id), [1]);
pending.shift().resolve(1);
assert.equal(await result, 'Bea π 🪿');
assert.deepEqual(seen, ['Ada π 🪿', 'Bea π 🪿', 1, true]);
console.log('PASS mutable record JavaScript snapshots and UTF-8');

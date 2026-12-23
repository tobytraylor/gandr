import assert from 'node:assert/strict';
import {readFileSync} from 'node:fs';
import {createGooseImports} from '../packages/browser/vendor/runtime.js';
import {createMemoryAccess} from '../packages/browser/vendor/memory.js';

const [wasmPath, statePath] = process.argv.slice(2);
const initial = readFileSync(statePath);
const state = {memory: null, memory64: false, reserve: null};
const access = createMemoryAccess(state);
const updates = [];
const goose = createGooseImports(access, {
  writeStdout() {},
  writeStderr(bytes) { throw new Error(new TextDecoder().decode(bytes)); },
});
const env = {
  host_copy_frame_v1(...args) {
    const destination = access.readSliceView(args);
    assert.ok(destination.len >= initial.length);
    destination.view.set(initial);
    return BigInt(initial.length);
  },
  host_text(id, ...bytes) { updates.push([Number(id), access.readSliceUtf8(bytes).text]); },
  host_attribute() {}, host_class() {}, host_property() {}, host_remove() {},
  host_schedule_flush() {},
};
const {instance} = await WebAssembly.instantiate(readFileSync(wasmPath), {goose, env});
state.memory = instance.exports.memory;
state.reserve = instance.exports['goose.reserve'];
assert.equal(instance.exports.resume(), 1);
assert.equal(Number(instance.exports.read(0)), 3);
assert.notEqual(Number(instance.exports.event(0)), 0); // Increment
assert.notEqual(Number(instance.exports.flush()), 0);
assert.equal(Number(instance.exports.read(0)), 4);
assert.notEqual(Number(instance.exports.event(1)), 0); // fn() reset callback
assert.notEqual(Number(instance.exports.flush()), 0);
assert.equal(Number(instance.exports.read(0)), 0);
console.log('Wasm zero-argument callback transitions passed');

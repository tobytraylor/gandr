import assert from 'node:assert/strict';
import {readFileSync} from 'node:fs';
import {createGooseImports} from '../packages/browser/vendor/runtime.js';
import {createMemoryAccess} from '../packages/browser/vendor/memory.js';

const [wasmPath, statePath] = process.argv.slice(2);
const initial = readFileSync(statePath);
const state = {memory: null, memory64: false, reserve: null};
const access = createMemoryAccess(state);
const text = [];
const goose = createGooseImports(access, {writeStdout() {}, writeStderr(bytes) {
  throw new Error(new TextDecoder().decode(bytes));
}});
const imports = {goose, env: {
  host_copy_frame_v1(...args) {
    const destination = access.readSliceView(args);
    assert.ok(destination.len >= initial.length);
    destination.view.set(initial);
    return BigInt(initial.length);
  },
  host_text(id, ...args) { text.push({id: Number(id), value: access.readSliceUtf8(args).text}); },
  host_attribute() {}, host_class() {}, host_property() {},
  host_schedule_flush() {}, host_remove() {},
}};
const instance = new WebAssembly.Instance(new WebAssembly.Module(readFileSync(wasmPath)), imports);
state.memory = instance.exports.memory;
state.reserve = instance.exports['goose.reserve'];
instance.exports._start();
assert.equal(instance.exports.resume(), 1);
assert.deepEqual(text, []);
console.log('B099 module Wasm execution passed');

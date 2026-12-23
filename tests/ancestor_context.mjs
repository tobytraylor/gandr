import assert from 'node:assert/strict';
import {readFileSync} from 'node:fs';
import {createGooseImports} from '../packages/browser/vendor/runtime.js';
import {createMemoryAccess} from '../packages/browser/vendor/memory.js';
const root = new URL('../', import.meta.url);
const wasm = readFileSync(new URL('build/b011-ancestor-context/app.wasm', root));
const image = readFileSync(new URL('build/b011-ancestor-context/generated/state.bin', root));
const state = {memory: null, memory64: false, reserve: null};
const mem = createMemoryAccess(state); const output = []; let pointer = 0;
const imports = {goose: createGooseImports(mem, {writeStdout() {}, writeStderr(bytes) { throw Error(new TextDecoder().decode(bytes)); }}), env: {
  host_text(_id, ...args) { output.push(mem.readSliceUtf8(args).text); }, host_attribute() {}, host_class() {}, host_property() {}, host_remove() {}, host_schedule_flush() {},
  host_copy_frame_v1(...args) { const destination = mem.readSliceView(args); if (image.length > destination.len) return 0n; destination.view.set(image); return BigInt(image.length); },
}};
const api = new WebAssembly.Instance(new WebAssembly.Module(wasm), imports).exports;
state.memory = api.memory; state.reserve = api['goose.reserve']; api._start(); assert.equal(api.resume(), 1); api.test_render();
assert.deepEqual(output, ['2', '8', 'Ada', 'false']); output.length = 0;
assert.equal(api.event(0), 2n); assert.equal(api.flush(), 2n); assert.deepEqual(output, ['3']); output.length = 0;
assert.equal(api.event(1), 1n); assert.equal(api.flush(), 1n); assert.deepEqual(output, []); output.length = 0;
assert.equal(api.event(2), 4n); assert.equal(api.flush(), 4n); assert.deepEqual(output, ['9']); output.length = 0;
assert.notEqual(api.event(3), 0n); assert.notEqual(api.flush(), 0n); assert.deepEqual(output, ['Bea π 🪿']); output.length = 0;
assert.notEqual(api.event(4), 0n); assert.notEqual(api.flush(), 0n); assert.deepEqual(output, ['true']);
console.log('PASS Wasm ancestor context publishes inherited integer, record, string and bool values');

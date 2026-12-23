import assert from 'node:assert/strict';
import {readFileSync} from 'node:fs';
import {createGooseImports} from '../packages/browser/vendor/runtime.js';
import {createMemoryAccess} from '../packages/browser/vendor/memory.js';
const root = new URL('../', import.meta.url);
const wasm = readFileSync(new URL('build/b010-collection-structure/app.wasm', root));
const state = {memory: null, memory64: false, reserve: null}; const mem = createMemoryAccess(state); const output = [];
const imports = {goose: createGooseImports(mem, {writeStdout() {}, writeStderr(bytes) { throw Error(new TextDecoder().decode(bytes)); }}), env: {
  host_text(_id, ...args) { output.push(mem.readSliceUtf8(args).text); }, host_attribute() {}, host_class() {}, host_property() {}, host_remove() {}, host_schedule_flush() {}, host_copy_frame_v1() { return 0n; },
}};
const api = new WebAssembly.Instance(new WebAssembly.Module(wasm), imports).exports; state.memory = api.memory; state.reserve = api['goose.reserve']; api._start(); api.test_seed();
assert.equal(api.event(0), 1n); assert.equal(api.flush(), 1n); assert.deepEqual(output, ['3', '1']); output.length = 0;
assert.equal(api.event(1), 1n); assert.equal(api.flush(), 1n); assert.deepEqual(output, ['2', '2']);
console.log('PASS Wasm list draft push/remove_at updates publish structural values');

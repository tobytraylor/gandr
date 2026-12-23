import assert from 'node:assert/strict';
import {readFileSync} from 'node:fs';
import {createGooseImports} from '../packages/browser/vendor/runtime.js';
import {createMemoryAccess} from '../packages/browser/vendor/memory.js';
const root = new URL('../', import.meta.url);
const stateBytes = Buffer.from(readFileSync(new URL('build/untrack-leaf-tracking/initial.b64', root), 'utf8').trim(), 'base64');
const events = JSON.parse(readFileSync(new URL('build/untrack-leaf-tracking/events.json', root), 'utf8'));
const wasm = readFileSync(new URL('build/untrack-leaf-tracking/app.wasm', root));
function run(event) {
  const state = {memory: null, memory64: false, reserve: null}; const mem = createMemoryAccess(state); const trace = [];
  const imports = {goose: createGooseImports(mem, {writeStdout() {}, writeStderr(bytes) {throw Error(new TextDecoder().decode(bytes));}}), env: {
    host_copy_frame_v1(...args) {const destination=mem.readSliceView(args); if (stateBytes.length > destination.len) return 0n; destination.view.set(stateBytes); return BigInt(stateBytes.length);},
    host_text(id, ...args) {trace.push([Number(id), mem.readSliceUtf8(args).text]);}, host_attribute() {}, host_class() {}, host_property() {}, host_remove() {}, host_schedule_flush() {},
  }};
  const api = new WebAssembly.Instance(new WebAssembly.Module(wasm), imports).exports; state.memory = api.memory; state.reserve = api['goose.reserve']; api._start(); assert.equal(api.resume(), 1); trace.length = 0;
  api.event(event); api.flush(); return trace;
}
const age = run(events.age); assert.deepEqual(age.map(([id]) => id).sort((a,b) => a-b), [2, 3], 'age publishes tracked leaf and mixed tracked expression only');
const name = run(events.name); assert.deepEqual(name.map(([id]) => id).sort((a,b) => a-b), [4], 'name publishes only string length leaf');
const offset = run(events.offset); assert.deepEqual(offset.map(([id]) => id).sort((a,b) => a-b), [3], 'tracked offset publishes only fully tracked mixed expression');
console.log('PASS untrack clears direct/nested leaf metadata while preserving tracked mixed invalidation');

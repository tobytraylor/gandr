import assert from 'node:assert/strict';
import { readFileSync } from 'node:fs';
import { createGooseImports } from '../packages/browser/vendor/runtime.js';
import { createMemoryAccess } from '../packages/browser/vendor/memory.js';
const root = new URL('../', import.meta.url);
const stateBytes = Buffer.from(readFileSync(new URL('build/leaf-tracking/initial.b64', root), 'utf8').trim(), 'base64');
const events = JSON.parse(readFileSync(new URL('build/leaf-tracking/events.json', root), 'utf8'));
const wasm = readFileSync(new URL('build/leaf-tracking/app.wasm', root));
function run(event) {
  const state = { memory: null, memory64: false, reserve: null }; const mem = createMemoryAccess(state); const trace = [];
  const imports = { goose: createGooseImports(mem, { writeStdout() {}, writeStderr(bytes) { throw Error(new TextDecoder().decode(bytes)); } }), env: {
    host_copy_frame_v1(...args) { const destination=mem.readSliceView(args); if (destination.len < stateBytes.length) return 0n; destination.view.set(stateBytes); return BigInt(stateBytes.length); },
    host_text(id, ...args) { trace.push([Number(id), mem.readSliceUtf8(args).text]); }, host_attribute() {}, host_class() {}, host_property() {}, host_remove() {}, host_schedule_flush() {},
  } };
  const api = new WebAssembly.Instance(new WebAssembly.Module(wasm), imports).exports; state.memory = api.memory; state.reserve = api['goose.reserve']; api._start(); assert.equal(api.resume(), 1); trace.length = 0;
  api.event(event); api.flush(); return trace;
}
const ageWrites = run(events.age); assert(ageWrites.some(([id]) => id === 1), 'age binding publishes'); assert(ageWrites.some(([id]) => id === 2), 'mixed leaf binding publishes for age change'); assert(!ageWrites.some(([id]) => id === 0), 'name sibling is not republished for age-only change');
const nameWrites = run(events.name); assert(nameWrites.some(([id]) => id === 0), 'name binding publishes'); assert(!nameWrites.some(([id]) => id === 1), 'age sibling is not republished for name-only change'); assert(!nameWrites.some(([id]) => id === 2), 'mixed leaf binding skips name-only change');
const offsetWrites = run(events.offset); assert(offsetWrites.some(([id]) => id === 2), 'mixed scalar and leaf binding publishes for scalar change'); assert(offsetWrites.some(([id]) => id === 3), 'conditional scalar selector remains conservative');
console.log('PASS generated Wasm observes changed-leaf-only host writes while whole-record state remains valid');

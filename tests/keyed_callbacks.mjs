import assert from 'node:assert/strict';
import { readFileSync } from 'node:fs';
import { createGooseImports } from '../packages/browser/vendor/runtime.js';
import { createMemoryAccess } from '../packages/browser/vendor/memory.js';

const root = new URL('../', import.meta.url);
const initial = JSON.parse(readFileSync(new URL('build/keyed_callbacks/initial.json', root), 'utf8'));
const wasm = readFileSync(new URL('build/keyed_callbacks/app.wasm', root));
const snapshot = Buffer.from(initial.state, 'base64');
const state = { memory: null, memory64: false, reserve: null };
const mem = createMemoryAccess(state);
const imports = { goose: createGooseImports(mem, { writeStdout() {}, writeStderr(bytes) { throw Error(new TextDecoder().decode(bytes)); } }), env: {
  host_copy_frame_v1(...args) { const destination=mem.readSliceView(args); if (snapshot.length > destination.len) return 0n; destination.view.set(snapshot); return BigInt(snapshot.length); },
  host_text() {}, host_attribute() {}, host_class() {}, host_property() {}, host_remove() {}, host_schedule_flush() {},
  host_row_remove() {}, host_row_place() {},
} };
const api = new WebAssembly.Instance(new WebAssembly.Module(wasm), imports).exports;
state.memory = api.memory; state.reserve = api['goose.reserve']; api._start(); assert.equal(api.resume(), 1);
assert.equal(api.read(0), 0n);
assert.notEqual(api.event_scoped(3, 1n), 0n); api.flush();
assert.equal(api.read(0), 1n, 'forwarded keyed callback updates parent owner');
assert.notEqual(api.event_scoped(2, 1n), 0n); api.flush();
assert.equal(api.read(3), 1n, 'row-local callback state remains row-owned');
assert.notEqual(api.event_scoped(4, 1n), 0n); api.flush();
assert.equal(api.read(3), 2n, 'row-owned callback body captures its keyed row signal');
assert.notEqual(api.event(0), 0n); api.flush();
assert.equal(api.group_key(0, 0n), 2n); assert.equal(api.group_key(0, 1n), 1n);
assert.equal(api.read(3), 2n, 'reordering retains the keyed row state');
assert.notEqual(api.event(1), 0n); api.flush();
assert.equal(api.event_scoped(7, 1n), 0n, 'retired row generation cannot dispatch after removal');
console.log('PASS Wasm keyed callback forwarding, retention, and retired generation rejection');

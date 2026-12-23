import assert from 'node:assert/strict';
import { readFileSync } from 'node:fs';
import { createGooseImports } from '../packages/browser/vendor/runtime.js';
import { createMemoryAccess } from '../packages/browser/vendor/memory.js';

const root = new URL('../', import.meta.url);
const initial = JSON.parse(readFileSync(new URL('build/keyed-callback-flush/initial.json', root), 'utf8'));
const manifest = JSON.parse(readFileSync(new URL('build/keyed-callback-flush/manifest.json', root), 'utf8'));
const firstRowLocal = manifest.fields.find(field => field.instance === 1 && field.name === 'local');
assert.ok(firstRowLocal, 'manifest identifies first row local field');
const firstRowBindingEntry = manifest.bindings.find(binding => binding.code === `s.${firstRowLocal.field}`);
assert.ok(firstRowBindingEntry, 'manifest identifies first row local binding');
const firstRowBinding = firstRowBindingEntry.id;
const wasm = readFileSync(new URL('build/keyed-callback-flush/app.wasm', root));
const snapshot = Buffer.from(initial.state, 'base64');
const state = { memory: null, memory64: false, reserve: null };
const mem = createMemoryAccess(state);
const writes = [];
let stdout = '';
const effectLines = [];
const imports = { goose: createGooseImports(mem, { writeStdout(bytes) { stdout += new TextDecoder().decode(bytes); while (stdout.includes('\n')) { const end = stdout.indexOf('\n'); const line = stdout.slice(0, end); stdout = stdout.slice(end + 1); if (line.startsWith('row-effect=')) { effectLines.push(line); if (line === 'row-effect=3') { if (!writes.some(([id, text]) => id === firstRowBinding && text === '3')) throw Error(`effect before row write: ${JSON.stringify(writes)}`); } } } }, writeStderr(bytes) { throw Error(new TextDecoder().decode(bytes)); } }), env: {
  host_copy_frame_v1(...args) { const destination=mem.readSliceView(args); if (snapshot.length > destination.len) return 0n; destination.view.set(snapshot); return BigInt(snapshot.length); },
  host_text(id, ...args) { writes.push([Number(id), mem.readSliceUtf8(args).text]); }, host_attribute() {}, host_class() {}, host_property() {}, host_remove() {}, host_schedule_flush() {},
  host_row_remove() {}, host_row_place() {},
} };
const api = new WebAssembly.Instance(new WebAssembly.Module(wasm), imports).exports;
state.memory = api.memory; state.reserve = api['goose.reserve']; api._start(); assert.equal(api.resume(), 1);
assert.equal(api.read(0), 0n);
assert.equal(api.read(3), 0n);
assert.notEqual(api.event_scoped(0, 1n), 0n); api.flush();
assert.notEqual(api.event_scoped(3, 1n), 0n); api.flush();
assert.equal(api.read(3), 3n, 'nested return-valued keyed flush publishes its row-local state');
assert.ok(writes.some(([id, text]) => id === firstRowBinding && text === '3'), 'first row text host trace observes committed flush');
assert.ok(effectLines.includes('row-effect=3'), 'effect trace observed after DOM publication');
assert.notEqual(api.event_scoped(4, 1n), 0n); api.flush();
assert.equal(api.read(0), 3n, 'parent callback flush retains parent authority');
assert.equal(api.read(3), 0n, 'caller tail cannot write retired row state');
assert.ok(!writes.some(([, text]) => text === '99'), 'retired row tail produced no text99 host write');
const writesAfterRemoval = writes.length;
assert.equal(api.event_scoped(3, 1n), 0n, 'removed keyed callback generation is rejected');
assert.equal(writes.length, writesAfterRemoval, 'stale removed callback produces no row host writes');
console.log('PASS Wasm keyed callback flush generation guard and publication');

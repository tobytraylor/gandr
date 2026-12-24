import assert from 'node:assert/strict';
import {readFileSync} from 'node:fs';
import {createSolid} from '../packages/browser/solid-bridge.js';

const root = process.env.GANDR_FOREIGN_ENUM_VIEW_OUT;
assert(root);
const bindingIds = JSON.parse(process.env.GANDR_FOREIGN_ENUM_VIEW_BINDINGS);
const initial = JSON.parse(process.env.GANDR_FOREIGN_ENUM_VIEW_INITIAL);
const initialSequence = JSON.parse(process.env.GANDR_FOREIGN_ENUM_VIEW_INITIAL_SEQUENCE);
const nodes = new Map(bindingIds.map(id => [String(id), {textContent: initial[String(id)] ?? ''}]));
const pending = [];
const nextEvent = Number(process.env.GANDR_FOREIGN_ENUM_VIEW_NEXT_EVENT);
assert(Number.isSafeInteger(nextEvent));
const host = {
  querySelector(selector) {
    const match = /data-gs-text="(\d+)"/.exec(selector);
    return match ? nodes.get(match[1]) : null;
  },
  remove() {},
};
const app = await createSolid(
  new WebAssembly.Module(readFileSync(`${root}/client.wasm`)),
  readFileSync(`${root}/state.bin`),
  {
    document: {querySelector: selector => selector === '#solid-view' ? host : null},
    fetch: (url, options) => new Promise(resolve => pending.push({url, options, resolve})),
  },
);
assert(app.accepted);
assert.equal(pending.length, 0);
assert.equal(app.metrics.textWrites.length, 0);
const initialValues = [...nodes.values()].map(node => node.textContent);
assert.deepEqual(initialValues, initialSequence);
assert.deepEqual(initialValues, ['Mode.cold', '7', 'π 🪿', 'true']);

assert.equal(Number(app.exports.event(nextEvent)), 1);
app.exports.flush();
for (let i = 0; pending.length < 1 && i < 100; i++) await new Promise(resolve => setTimeout(resolve, 5));
assert.equal(pending.length, 1);
assert.equal(app.metrics.textWrites.length, 0);
assert.deepEqual([...nodes.values()].map(node => node.textContent), initialValues);
pending[0].resolve(new Response('8'));
for (let i = 0; app.exports.status() === 1 && i < 100; i++) await new Promise(resolve => setTimeout(resolve, 5));
assert.equal(app.exports.status(), 2);
assert.deepEqual([...nodes.values()].map(node => node.textContent), ['Mode.warm', '9', 'π 🪿', 'true']);
const writes = app.metrics.textWrites.length;
assert.ok(writes > 0);

assert.equal(Number(app.exports.event(nextEvent)), 1);
app.exports.flush();
for (let i = 0; pending.length < 2 && i < 100; i++) await new Promise(resolve => setTimeout(resolve, 5));
assert.equal(pending.length, 2);
const heldValues = [...nodes.values()].map(node => node.textContent);
const heldWrites = app.metrics.textWrites.length;
assert.deepEqual(heldValues, ['Mode.warm', '9', 'π 🪿', 'true']);
app.dispose();
assert.equal(pending[1].options.signal.aborted, true);
pending[1].resolve(new Response('99'));
await new Promise(resolve => setTimeout(resolve, 10));
assert.equal(app.metrics.textWrites.length, heldWrites);
assert.deepEqual([...nodes.values()].map(node => node.textContent), heldValues);
console.log('PASS foreign enum async-view bridge, warm refresh, retained pending result, and disposal');

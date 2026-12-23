import assert from 'node:assert/strict';
import {readFileSync} from 'node:fs';
import {createSolid} from '../packages/browser/solid-bridge.js';

const root = process.env.GANDR_ENUM_FIELDS_VIEW_OUT;
assert(root);
const bindingIds = JSON.parse(process.env.GANDR_ENUM_FIELDS_VIEW_BINDINGS);
const initial = JSON.parse(process.env.GANDR_ENUM_FIELDS_VIEW_INITIAL);
const initialSequence = JSON.parse(process.env.GANDR_ENUM_FIELDS_VIEW_INITIAL_SEQUENCE);
const nodes = new Map(bindingIds.map(id => [String(id), {textContent: initial[String(id)] ?? ''}]));
const pending = [];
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
assert.deepEqual(initialValues, ['Mode.cold', '7', 'π 🪿', 'Mode.cold']);

app.exports.event(0);
app.exports.flush();
for (let i = 0; pending.length < 1 && i < 100; i++) await new Promise(resolve => setTimeout(resolve, 5));
assert.equal(pending.length, 1);
assert.equal(app.metrics.textWrites.length, 0);
assert.deepEqual([...nodes.values()].map(node => node.textContent), initialValues);
const before = app.metrics.textWrites.length;
pending[0].resolve(new Response('8'));
for (let i = 0; app.exports.status() === 1 && i < 100; i++) await new Promise(resolve => setTimeout(resolve, 5));
assert.equal(app.exports.status(), 2);
assert.ok([...nodes.values()].some(node => node.textContent === '8'));
assert.ok([...nodes.values()].some(node => node.textContent.includes('π')));
const writes = app.metrics.textWrites.length;
assert.ok(writes > before);

app.exports.event(0);
app.exports.flush();
for (let i = 0; pending.length < 2 && i < 100; i++) await new Promise(resolve => setTimeout(resolve, 5));
assert.equal(pending.length, 2);
const heldValues = [...nodes.values()].map(node => node.textContent);
const heldWrites = app.metrics.textWrites.length;
assert.deepEqual(heldValues, ['Mode.warm', '8', 'π 🪿', 'Mode.warm']);
app.dispose();
pending[1].resolve(new Response('99'));
await new Promise(resolve => setTimeout(resolve, 10));
assert.equal(app.metrics.textWrites.length, heldWrites);
assert.deepEqual([...nodes.values()].map(node => node.textContent), heldValues);
console.log('PASS enum-field async-view bridge, retained pending result, and disposal');

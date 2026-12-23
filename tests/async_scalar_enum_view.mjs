import assert from 'node:assert/strict';
import {readFileSync} from 'node:fs';
import {createSolid} from '../packages/browser/solid-bridge.js';

const out = process.env.GANDR_SCALAR_ENUM_VIEW_OUT;
const ids = JSON.parse(process.env.GANDR_SCALAR_ENUM_VIEW_BINDINGS);
const initial = JSON.parse(process.env.GANDR_SCALAR_ENUM_VIEW_INITIAL);
const expectedInitial = ['Mode.cold', 'Mode.cold'];
const expectedWarm = ['Mode.warm', 'Mode.warm'];
const nodes = new Map(ids.map(id => [String(id), {textContent: initial[String(id)] ?? ''}]));
const pending = [];
const host = {
  querySelector(selector) {
    const match = /data-gs-text="(\d+)"/.exec(selector);
    return match ? nodes.get(match[1]) : null;
  },
  remove() {},
};
const app = await createSolid(new WebAssembly.Module(readFileSync(`${out}/client.wasm`)),
  readFileSync(`${out}/state.bin`), {
    document: {querySelector: selector => selector === '#solid-view' ? host : null},
    fetch: (url, options) => new Promise(resolve => pending.push({url, options, resolve})),
  });
assert(app.accepted);
assert.equal(pending.length, 0);
assert.equal(app.metrics.textWrites.length, 0);
const initialValues = [...nodes.values()].map(node => node.textContent);
assert.deepEqual(initialValues, expectedInitial);

app.exports.event(0);
app.exports.flush();
for (let i = 0; pending.length < 1 && i < 100; i++) await new Promise(resolve => setTimeout(resolve, 5));
assert.equal(pending.length, 1);
assert.equal(app.metrics.textWrites.length, 0);
assert.deepEqual([...nodes.values()].map(node => node.textContent), initialValues);
pending[0].resolve(new Response('7'));
for (let i = 0; app.exports.status() === 1 && i < 100; i++) await new Promise(resolve => setTimeout(resolve, 5));
assert.equal(app.exports.status(), 2);
assert.deepEqual([...nodes.values()].map(node => node.textContent), expectedWarm);

const heldWrites = app.metrics.textWrites.length;
app.exports.event(0);
app.exports.flush();
for (let i = 0; pending.length < 2 && i < 100; i++) await new Promise(resolve => setTimeout(resolve, 5));
assert.equal(pending.length, 2);
assert.deepEqual([...nodes.values()].map(node => node.textContent), expectedWarm);
app.dispose();
pending[1].resolve(new Response('9'));
await new Promise(resolve => setTimeout(resolve, 10));
assert.equal(app.metrics.textWrites.length, heldWrites);
assert.deepEqual([...nodes.values()].map(node => node.textContent), expectedWarm);
console.log('PASS scalar enum async-view bridge retains values and disposes stale work');

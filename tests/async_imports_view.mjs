import assert from 'node:assert/strict';
import {readFileSync} from 'node:fs';
import {createSolid} from '../packages/browser/solid-bridge.js';

const root = process.env.GANDR_ASYNC_IMPORTS_VIEW_OUT || 'build/async-imports-view';
const held = [];
const nodes = new Map(Array.from({length: 8}, (_, id) => [String(id), {textContent: '37'}]));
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
    fetch: (url, options) => new Promise(resolve => held.push({url, options, resolve})),
  },
);
assert(app.accepted);
assert.equal(app.tasks.trace.length, 0);
assert.equal(app.metrics.textWrites.length, 0);

app.exports.event(0);
app.exports.flush();
for (let i = 0; held.length < 1 && i < 100; i++) await new Promise(resolve => setTimeout(resolve, 5));
assert.equal(held.length, 1);
assert.equal(app.metrics.textWrites.length, 0);
held[0].resolve(new Response('18'));
for (let i = 0; app.exports.status() === 1 && i < 100; i++) await new Promise(resolve => setTimeout(resolve, 5));
assert.equal(app.exports.status(), 2);
assert.ok([...nodes.values()].some(node => node.textContent === '39'));
const writes = app.metrics.textWrites.length;

const late = held.length;
app.dispose();
if (held[late]) held[late].resolve(new Response('99'));
await new Promise(resolve => setTimeout(resolve, 10));
assert.equal(app.metrics.textWrites.length, writes);
console.log('PASS imported-helper async-view resume, event refresh, and disposal');

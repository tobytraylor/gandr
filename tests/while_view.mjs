import assert from 'node:assert/strict';
import {readFileSync} from 'node:fs';
import {createSolid} from '../packages/browser/solid-bridge.js';

const dir = new URL('../build/while-view/', import.meta.url);
const wasm = new WebAssembly.Module(readFileSync(new URL('client.wasm', dir)));
const image = readFileSync(new URL('state.bin', dir));
const held = [];
const nodes = new Map([
  ['0', {textContent: '5000'}],
  ['1', {textContent: '10000'}],
  ['2', {textContent: '15001'}],
  ['3', {textContent: '25001'}],
]);
const root = {
  querySelector(selector) {
    const match = /data-gs-text="(\d+)"/.exec(selector);
    return match ? nodes.get(match[1]) : null;
  },
  remove() {},
};

const app = await createSolid(
  wasm,
  image,
  {
    document: {querySelector: selector => selector === '#solid-view' ? root : null},
    fetch: (url, options) => new Promise(resolve => held.push({url, options, resolve})),
  },
);
assert(app.accepted);
assert.equal(app.tasks.trace.length, 0);
assert.equal(app.metrics.textWrites.length, 0);

// Resumption itself does not refetch the completed initial image.  A later
// event starts both independent signals; CPU continuations and held fetches
// still cannot publish a partial view. Resolve one response first to prove it.
app.exports.event(0);
app.exports.flush();
for (let i = 0; held.length < 2 && i < 200; i++)
  await new Promise(resolve => setTimeout(resolve, 5));
assert.equal(held.length, 2);
assert.equal(app.metrics.textWrites.length, 0);
held[0].resolve(new Response('20'));
for (let i = 0; i < 20; i++)
  await new Promise(resolve => setTimeout(resolve, 5));
assert.equal(app.metrics.textWrites.length, 0);
held[1].resolve(new Response('21'));
for (let i = 0; i < 200 && app.metrics.textWrites.length === 0; i++)
  await new Promise(resolve => setTimeout(resolve, 5));
assert.deepEqual([
  nodes.get('1').textContent,
  nodes.get('2').textContent,
  nodes.get('3').textContent,
], ['5021', '10023', '15044']);

// Disposing with external requests pending makes their late completions inert.
app.exports.event(0);
app.exports.flush();
for (let i = 0; held.length < 4 && i < 200; i++)
  await new Promise(resolve => setTimeout(resolve, 5));
assert.equal(held.length, 4);
const writes = app.metrics.textWrites.length;
app.dispose();
held[2].resolve(new Response('99'));
held[3].resolve(new Response('100'));
await new Promise(resolve => setTimeout(resolve, 20));
assert.equal(app.metrics.textWrites.length, writes);

// Replace work before its first continuation timer fires. Only the newer
// generation may fetch or publish. Then dispose another generation while its
// CPU work is still waiting for its first timer turn.
const fastHeld = [];
const fastNodes = new Map(['5000', '10000', '15001', '25001'].map((textContent, id) => [String(id), {textContent}]));
const fastRoot = {querySelector(selector) {const match = /data-gs-text="(\d+)"/.exec(selector); return match ? fastNodes.get(match[1]) : null;}, remove() {}};
const fast = await createSolid(wasm, image, {
  document: {querySelector: selector => selector === '#solid-view' ? fastRoot : null},
  fetch: (url, options) => new Promise(resolve => fastHeld.push({url, options, resolve})),
});
assert(fast.accepted);
fast.exports.event(0); fast.exports.flush();
fast.exports.event(0); fast.exports.flush();
for (let i = 0; fastHeld.length < 2 && i < 200; i++) await new Promise(resolve => setTimeout(resolve, 5));
assert.equal(fastHeld.length, 2);
assert.equal(fast.metrics.textWrites.length, 0);
assert(fastHeld.some(job => job.url.includes('5002')) && fastHeld.some(job => job.url.includes('5003')));
fastHeld[0].resolve(new Response('32')); fastHeld[1].resolve(new Response('33'));
for (let i = 0; fast.metrics.textWrites.length === 0 && i < 200; i++) await new Promise(resolve => setTimeout(resolve, 5));
assert.deepEqual(['0', '1', '2', '3'].map(id => fastNodes.get(id).textContent), ['5002', '5034', '10037', '15071']);
const fastWrites = fast.metrics.textWrites.length;
fast.exports.event(0); fast.exports.flush();
fast.dispose();
await new Promise(resolve => setTimeout(resolve, 20));
assert.equal(fastHeld.length, 2);
assert.equal(fast.metrics.textWrites.length, fastWrites);
console.log('PASS async-view while native image, coherent refresh, stale disposal');

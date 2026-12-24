import assert from 'node:assert/strict';
import {readFileSync} from 'node:fs';
import {createSolid} from '../packages/browser/solid-bridge.js';

const out = process.env.GANDR_ASYNC_LATEST_OUT;
const initial = JSON.parse(readFileSync(`${out}/initial.json`, 'utf8'));
const nodes = new Map(Object.entries(initial).map(([id, textContent]) => [id, {textContent}]));
const held = [];
const root = {
  querySelector(selector) {
    const match = /data-gs-text="(\d+)"/.exec(selector);
    return match ? nodes.get(match[1]) : null;
  },
  remove() {},
};
const app = await createSolid(new WebAssembly.Module(readFileSync(`${out}/client.wasm`)),
  readFileSync(`${out}/state.bin`), {
    document: {querySelector: selector => selector === '#solid-view' ? root : null},
    fetch: (url, options) => new Promise(resolve => held.push({url, options, resolve})),
  });
const texts = () => {
  const values = [...nodes.values()].map(node => node.textContent);
  // The multi-component fixture has a second independently owned child.
  // Updating the first child must preserve its sibling's initial view.
  assert(values.slice(3).every(value => value === '0'), 'sibling preview remains unchanged');
  return values.slice(0, 3);
};
const waitFor = async (predicate, label) => {
  for (let i = 0; i < 200 && !predicate(); i++) await new Promise(resolve => setTimeout(resolve, 5));
  assert(predicate(), label);
};
const click = id => assert.notEqual(app.tasks.run(() => app.exports.event(id)), 0);
const answer = (work, delta = 0) => work.resolve(new Response(String(Number(work.url.split('/').at(-1)) + delta)));
assert(app.accepted);
assert.equal(held.length, 0, 'SSR resumes without refetch');
assert.equal(app.metrics.textWrites.length, 0, 'SSR resumes without rewriting text');
assert.deepEqual(texts(), ['0', '0', '0']);

click(0);
await waitFor(() => held.length === 4, 'both authored refreshes start');
const first = held.slice();
assert.deepEqual(first.map(work => Number(work.url.split('/').at(-1))), [17, 18, 18, 19]);
assert.deepEqual(texts(), ['0', '0', '0'], 'pending refresh retains coherent SSR');
answer(first[0], 100); answer(first[1], 100);
await waitFor(() => app.tasks.pending() === 2, 'fast result ready while slow remains pending');
assert.deepEqual(texts(), ['0', '0', '0'], 'ready fast result does not publish early');

// Run authored latest expressions, rather than a harness-only owner projection.
click(0);
await waitFor(() => held.length === 8, 'second event supersedes the pending refresh');
assert.deepEqual(first.slice(2).map(work => work.options.signal.aborted), [true, true],
  JSON.stringify(app.tasks.trace));
const writes = app.metrics.textWrites.length;
answer(first[2], 900); answer(first[3], 900);
await new Promise(resolve => setTimeout(resolve, 20));
assert.equal(app.metrics.textWrites.length, writes, 'superseded responses cannot publish');
for (const work of held.slice(4, 8)) answer(work);
await waitFor(() => app.tasks.pending() === 0 && texts()[0] === '470', 'ready preview publishes with replacement');
assert.deepEqual(texts(), ['470', '74', '0'], 'latest sees ready fast and retained slow');

// Two events in one turn prove queued compound writes feed latest(doubled).
click(1); click(1);
await waitFor(() => held.length === 12, 'queued input starts one coherent replacement');
assert.deepEqual(texts(), ['470', '74', '0'], 'queued preview remains held with async input');
assert.deepEqual(held.slice(8, 12).map(work => Number(work.url.split('/').at(-1))), [19, 20, 20, 21]);
for (const work of held.slice(8, 12)) answer(work);
await waitFor(() => app.tasks.pending() === 0 && texts()[2] === '38', 'queued memo preview publishes');
assert.deepEqual(texts(), ['70', '74', '38']);

click(0);
await waitFor(() => held.length === 16, 'last refresh starts before disposal');
const beforeDispose = texts();
app.dispose();
const disposedWrites = app.metrics.textWrites.length;
for (const work of held.slice(12)) {
  assert(work.options.signal.aborted);
  answer(work, 900);
}
await new Promise(resolve => setTimeout(resolve, 20));
assert.deepEqual(texts(), beforeDispose);
assert.equal(app.metrics.textWrites.length, disposedWrites, 'disposed responses cannot publish');
assert.equal(app.tasks.pending(), 0);
console.log('PASS generated async latest client: ready/retained preview, queued memo, supersession, disposal');

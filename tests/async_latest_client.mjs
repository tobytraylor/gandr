import assert from 'node:assert/strict';
import {readFileSync} from 'node:fs';
import {createSolid} from '../packages/browser/solid-bridge.js';

const out = process.env.GANDR_ASYNC_LATEST_OUT;
const initial = JSON.parse(readFileSync(`${out}/initial.json`, 'utf8'));
const initialTexts = initial.texts ?? initial;
const nodes = new Map(Object.entries(initialTexts).map(([id, textContent]) => [id, {textContent}]));
const statusNodes = initial.status ?? {};
for (const [name, ids] of Object.entries(statusNodes)) {
  ids.forEach((id, index) => {
    if (!nodes.has(id)) nodes.set(id, {textContent: initial.statusTexts?.[name]?.[index] ?? ''});
  });
}
class FakeInput extends EventTarget {
  constructor(value, disabled) {
    super();
    this.type = 'text';
    this.value = value;
    this.disabled = disabled;
    this.attributes = new Map();
    this.setAttribute('value', value);
    if (disabled) this.setAttribute('disabled', '');
  }
  setAttribute(name, value) {
    this.attributes.set(name, String(value));
    if (name === 'value') this.value = String(value);
    if (name === 'disabled') this.disabled = true;
  }
  removeAttribute(name) {
    this.attributes.delete(name);
    if (name === 'disabled') this.disabled = false;
  }
  getAttribute(name) { return this.attributes.get(name) ?? null; }
}
const controls = new Map(Object.entries(initial.controls ?? {})
  .map(([id, item]) => [id, new FakeInput(item.value, item.disabled)]));
const firstControl = controls.values().next().value;
const held = [];
const root = {
  querySelector(selector) {
    const match = /data-gs-text="(\d+)"/.exec(selector);
    if (match) return nodes.get(match[1]);
    const control = /data-gs-node="(\d+)"/.exec(selector);
    return control ? controls.get(control[1]) : null;
  },
  remove() {},
};
const defaultView = {HTMLInputElement: FakeInput};
const app = await createSolid(new WebAssembly.Module(readFileSync(`${out}/client.wasm`)),
  readFileSync(`${out}/state.bin`), {
    document: {defaultView, querySelector: selector => selector === '#solid-view' ? root : null},
    fetch: (url, options) => new Promise(resolve => held.push({url, options, resolve})),
  });
const texts = () => {
  const values = Object.keys(initialTexts).map(id => nodes.get(id).textContent);
  // The multi-component fixture has a second independently owned child.
  // Updating the first child must preserve its sibling's initial view.
  assert(values.slice(3).every(value => value === '0'), 'sibling preview remains unchanged');
  return values.slice(0, 3);
};
const controlValues = () => [...controls.values()].map(node => ({value: node.value, disabled: node.disabled}));
const statusValues = () => Object.fromEntries(Object.entries(statusNodes).map(([name, ids]) =>
  [name, ids.map(id => nodes.get(id)?.textContent)]));
const firstStatus = () => Object.fromEntries(Object.entries(statusValues()).map(([name, values]) => [name, values[0]]));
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
assert(controlValues().length > 0, 'SSR rendered the input control');
assert(controlValues().every(item => item.value === 'seed' && item.disabled), 'SSR control seed');
assert(Object.values(firstStatus()).length === 3 && Object.values(firstStatus()).every(value => value === 'false'), 'SSR pending statuses are false');

click(0);
await waitFor(() => held.length === 4, 'both authored refreshes start');
const first = held.slice();
assert.deepEqual(first.map(work => Number(work.url.split('/').at(-1))), [17, 18, 18, 19]);
assert.deepEqual(texts(), ['0', '0', '0'], 'pending refresh retains coherent SSR');
assert(Object.values(firstStatus()).length === 3 && Object.values(firstStatus()).every(value => value === 'false'), 'bare refresh does not mark pending');
answer(first[0], 100); answer(first[1], 100);
await waitFor(() => app.tasks.pending() === 2, 'fast result ready while slow remains pending');
assert.deepEqual(texts(), ['0', '0', '0'], 'ready fast result does not publish early');
assert(Object.values(firstStatus()).length === 3 && Object.values(firstStatus()).every(value => value === 'false'), 'bare refresh keeps pending statuses false');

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
assert(Object.values(firstStatus()).length === 3 && Object.values(firstStatus()).every(value => value === 'true'), 'source change marks downstream pending');
for (const values of Object.values(statusValues())) assert(values.slice(1).every(value => value === 'false'), 'sibling owner remains not pending');
assert.equal(firstControl.value, 'next', 'queued text preview publishes without fast result');
assert(firstControl.disabled, 'queued bool preview retains true while fast result is pending');
assert.deepEqual(held.slice(8, 12).map(work => Number(work.url.split('/').at(-1))), [19, 20, 20, 21]);
answer(held[8]); answer(held[9]);
await waitFor(() => app.tasks.pending() === 2, 'fast source completion leaves slow pending');
assert(Object.values(firstStatus()).every(value => value === 'true'), 'ready fast remains pending until coherent reveal');
assert.deepEqual(texts(), ['470', '74', '0'], 'status updates retain coherent content');
answer(held[10]); answer(held[11]);
await waitFor(() => app.tasks.pending() === 0 && texts()[2] === '38', 'queued memo preview publishes');
assert.deepEqual(texts(), ['70', '74', '38']);
assert(Object.values(firstStatus()).length === 3 && Object.values(firstStatus()).every(value => value === 'false'), 'pending status clears coherently');

click(0);
await waitFor(() => held.length === 16, 'last refresh starts before disposal');
const beforeDispose = texts();
answer(held[12], -100); answer(held[13], -100);
await waitFor(() => !firstControl.disabled, 'latest bool preview flips while sibling remains pending');
assert([...controls.values()].slice(1).every(node => node.value === 'seed' && node.disabled), 'sibling controls remain unchanged');
app.dispose();
const controlWrites = app.metrics.attributeWrites.length + app.metrics.propertyWrites.length;
const disposedWrites = app.metrics.textWrites.length;
for (const work of held.slice(14)) {
  assert(work.options.signal.aborted);
  answer(work, 900);
}
await new Promise(resolve => setTimeout(resolve, 20));
assert.deepEqual(texts(), beforeDispose);
assert.equal(app.metrics.textWrites.length, disposedWrites, 'disposed responses cannot publish');
assert.equal(app.metrics.attributeWrites.length + app.metrics.propertyWrites.length, controlWrites,
  'disposed responses cannot rewrite controls');
assert.equal(app.tasks.pending(), 0);
console.log('PASS generated async latest client: ready/retained preview, queued memo, supersession, disposal');

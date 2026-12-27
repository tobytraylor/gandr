import assert from 'node:assert/strict';
import {readFileSync} from 'node:fs';
import {pathToFileURL} from 'node:url';
import path from 'node:path';
import {createSolid} from '../packages/browser/solid-bridge.js';

const dir = process.env.GANDR_TYPED_SIGNAL_OUT ? pathToFileURL(path.resolve(process.env.GANDR_TYPED_SIGNAL_OUT) + '/') : new URL('../build/typed-signals/', import.meta.url);
const plan = JSON.parse(readFileSync(new URL('plan.json', dir), 'utf8'));
const nodes = new Map(Object.entries(plan.initial).map(([id, text]) => [id, {textContent: text}]));
const root = {remove() {}, addEventListener() {}};
const query = selector => selector === '#solid-view' ? root : nodes.get(/data-gs-text="([^"]+)"/.exec(selector)?.[1]) || null;
root.querySelector = query;
const document = {querySelector: query, defaultView: globalThis};
const texts = () => Object.fromEntries([...nodes].map(([id, node]) => [id, node.textContent]));
const app = await createSolid(new WebAssembly.Module(readFileSync(new URL('client.wasm', dir))),
  readFileSync(new URL('initial.bin', dir)), {document, fetch: () => { throw Error('unexpected request'); }});
assert.equal(app.accepted, true);
assert.deepEqual(texts(), plan.initial);
assert.equal(app.metrics.textWrites.length, 0);
app.exports.event(plan.event); app.exports.flush();
assert.deepEqual(texts(), plan.changed);
const writes = app.metrics.textWrites.length;
app.exports.event(plan.event); app.exports.flush();
assert.deepEqual(texts(), plan.changed);
assert.equal(app.metrics.textWrites.length, writes);
app.dispose();
app.exports.event(plan.event); app.exports.flush();
assert.equal(app.metrics.textWrites.length, writes);
console.log('PASS typed component values generated O2 client, coherent updates and equal suppression');

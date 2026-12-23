import assert from 'node:assert/strict';
import {readFileSync} from 'node:fs';
import {createSolid} from '../packages/browser/solid-bridge.js';

const root = new URL('../', import.meta.url);
const wasm = new WebAssembly.Module(readFileSync(new URL('build/public/server-actions.wasm', root)));
const image = readFileSync(new URL('build/actions/ready.bin', root));
const nodes = new Map();
function node() {
  return {textContent:'', value:'', dataset:{}, disabled:false, checked:false,
    setAttribute() {}, removeAttribute() {}, remove() {}, addEventListener() {}, removeEventListener() {},
    querySelector(selector) { return nodes.get(selector) ?? node(); }, contains() { return true; }};
}
const view = node();
const dom = {defaultView:{}, activeElement:null, querySelector(selector) { if (selector === '#solid-view') return view; const value = nodes.get(selector) ?? node(); nodes.set(selector, value); return value; }, addEventListener() {}, removeEventListener() {}};
view.querySelector = selector => { const value = nodes.get(selector) ?? node(); nodes.set(selector, value); return value; };
let resolveResponse;
const request = new Promise(resolve => { resolveResponse = resolve; });
const app = await createSolid(wasm, image, {document:dom, fetch:async () => request, writeStdout() {}});
assert(app.accepted);
app.metrics.textWrites.length = 0;
app.metrics.attributeWrites.length = 0;
app.exports.event(0); app.exports.flush();
for (let i = 0; i < 100 && app.tasks.pending() !== 1; i++) await new Promise(resolve => setTimeout(resolve, 0));
assert.equal(app.tasks.pending(), 1, 'action request enters pending state');
const pendingWrites = app.metrics.textWrites.length;
assert(pendingWrites > 0, 'pending transition publishes host text');
assert.deepEqual(app.metrics.attributeWrites.filter(({id,name}) => id === 3 && name === 'disabled').map(({value}) => value), ['true'], 'isPending publishes disabled=true');
assert.deepEqual(app.metrics.textWrites.filter(({id}) => id === 6).map(({text}) => text), ['Saving…'], 'pending status publishes Saving');
assert.equal(app.metrics.textWrites.some(({id}) => id === 7), false, 'pending does not publish confirmed revision');
resolveResponse(new Response('1', {status:200}));
for (let i = 0; i < 200 && app.tasks.pending() !== 0; i++) await new Promise(resolve => setTimeout(resolve, 0));
assert.equal(app.tasks.pending(), 0, 'action request completes');
assert.equal(app.exports.read(3), 1n, 'completed action publishes response state');
assert(app.metrics.textWrites.length > pendingWrites, 'completion publishes host text after pending state');
assert.deepEqual(app.metrics.attributeWrites.filter(({id,name}) => id === 3 && name === 'disabled').map(({value}) => value), ['true', 'false'], 'isPending publishes disabled=false on completion');
assert.deepEqual(app.metrics.textWrites.filter(({id}) => id === 6).map(({text}) => text), ['Saving…', 'Ready'], 'completion status publishes Ready');
assert.deepEqual(app.metrics.textWrites.filter(({id}) => id === 7).map(({text}) => text), ['1'], 'completion publishes confirmed revision');
app.dispose();
console.log('PASS native-image Wasm action pending/completed host trace');

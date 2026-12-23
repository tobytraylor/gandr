import assert from 'node:assert/strict';
import {readFileSync} from 'node:fs';
import {createSolid} from '../packages/browser/solid-bridge.js';
const dir = new URL('../build/async-callback-retire/', import.meta.url);
const wasm = new WebAssembly.Module(readFileSync(new URL('client.wasm', dir)));
const image = readFileSync(new URL('state.bin', dir));
const nodes = new Map([['0',{textContent:'true'}],['1',{textContent:'1'}]]);
const start = {nodeValue:'gs-branch:0:start'};
const child = {nodeValue:'child'};
const end = {nodeValue:'gs-branch:0:end'};
const root = {
  childNodes:[start, child, end],
  querySelector(selector) { const match=/data-gs-text="(\d+)"/.exec(selector); return match ? nodes.get(match[1]) : null; },
  createTreeWalker() { let index=0; return {nextNode() { return index < 3 ? thisRoot.childNodes[index++] : null; }}; },
  removeChild(node) { this.childNodes=this.childNodes.filter(item => item !== node); if (node === child) start.nextSibling=end; },
  remove() {},
};
const thisRoot = root;
start.parentNode=root; child.parentNode=root; end.parentNode=root;
start.nextSibling=child; child.nextSibling=end;
const document = {querySelector:selector=>selector==='#solid-view'?root:null, createTreeWalker(...args) { return root.createTreeWalker(...args); }};
const app = await createSolid(wasm, image, {document, fetch:()=>Promise.reject(new Error('resume must not refetch'))});
assert(app.accepted);
const generation = app.exports.component_generation(1);
assert(generation > 0n);
const before = app.metrics.textWrites.length;
app.exports.event(0);
assert.equal(nodes.get('0').textContent, 'false');
assert.equal(app.metrics.textWrites.length, before + 1);
assert.equal(app.exports.event_scoped?.(0, generation) ?? 0, 0);
assert.equal(app.metrics.textWrites.length, before + 1);
app.dispose();
console.log('PASS async-view callback retirement Wasm stale event');

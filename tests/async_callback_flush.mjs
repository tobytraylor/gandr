import assert from 'node:assert/strict';
import {readFileSync} from 'node:fs';
import {createSolid} from '../packages/browser/solid-bridge.js';

const dir = new URL('../build/async-callback-flush/', import.meta.url);
const wasm = new WebAssembly.Module(readFileSync(new URL('client.wasm', dir)));
const image = readFileSync(new URL('state.bin', dir));
const trace = [];
let localText = '0', stdout = '';
const nodes = new Map([
  ['0', {get textContent() {return localText;}, set textContent(value) {localText=value;trace.push(['dom',value]);}}], ['1', {textContent: '1'}], ['2', {textContent: '1'}],
  ['3', {textContent: '1'}], ['4', {textContent: '0'}],
]);
const held = [];
const root = {
  querySelector(selector) {
    const match = /data-gs-text="(\d+)"/.exec(selector);
    return match ? nodes.get(match[1]) : null;
  },
  remove() {},
};
const app = await createSolid(wasm, image, {
  writeStdout(bytes) {
    stdout += new TextDecoder().decode(bytes);
    let end;
    while ((end=stdout.indexOf('\n')) >= 0) {
      trace.push(['effect',stdout.slice(0,end)]);stdout=stdout.slice(end+1);
    }
  },
  document: {querySelector: selector => selector === '#solid-view' ? root : null},
  fetch: (url, options) => new Promise(resolve => held.push({url, options, resolve})),
});
assert(app.accepted);
assert.deepEqual(['0', '1', '2', '3', '4'].map(id => nodes.get(id).textContent), ['0', '1', '1', '1', '0']);
trace.length = 0;
const result = app.exports.event(0);
assert(result !== 0);
assert.deepEqual(['0', '1', '2', '3', '4'].map(id => nodes.get(id).textContent), ['2', '1', '1', '1', '0']);
assert.deepEqual(app.metrics.textWrites.filter(write => write.id === 0).map(write => write.text).slice(0, 2), ['1', '2']);
assert.deepEqual(trace, [['dom','1'],['effect','callback-local=1'],['dom','2'],['effect','callback-local=2']]);
app.exports.event(1);
// The second callback changes an input feeding a pending async lane.  The
// committed frame remains coherent until its replacement is ready.
assert.deepEqual(['0', '1', '2', '3', '4'].map(id => nodes.get(id).textContent), ['2', '1', '1', '1', '0']);
assert.equal(held.length, 1);
held[0].resolve(new Response('2'));
for (let i = 0; i < 100 && nodes.get('2').textContent === '1'; i++) await new Promise(resolve => setTimeout(resolve, 5));
assert.deepEqual(['0', '1', '2', '3', '4'].map(id => nodes.get(id).textContent), ['2', '2', '2', '1', '2']);
app.exports.event(1);
assert.equal(held.length, 2);
const writes = app.metrics.textWrites.length;
app.dispose();
held[1].resolve(new Response('3'));
await new Promise(resolve => setTimeout(resolve, 20));
assert.equal(app.metrics.textWrites.length, writes);
assert(app.metrics.textWrites.length >= 1);
console.log('PASS async-view typed callback inline flush Wasm');

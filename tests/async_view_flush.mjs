import assert from 'node:assert/strict';
import {readFileSync} from 'node:fs';
import {createSolid} from '../packages/browser/solid-bridge.js';

const base = new URL('../build/async-view-flush/', import.meta.url);
const manifest = JSON.parse(readFileSync(new URL('manifest.json', base)));
const wasm = new WebAssembly.Module(readFileSync(new URL('client.wasm', base)));
const trace = [], held = [], nodes = new Map();
const initial = {input: '1', result: '10', local: '0', seen: '-1', tail: '-1', label: 'Ada π 🪿', saved: ''};
for (const field of manifest.fields) {
  const binding = manifest.bindings.find(item => item.kind === 'text' && item.code === `s.${field.field}`);
  if (!binding) continue;
  let text = initial[field.name];
  nodes.set(String(binding.id), {
    get textContent() { return text; },
    set textContent(value) { text = value; trace.push(['text', field.name, value]); },
  });
}
const root = {
  querySelector(selector) { const match = /data-gs-text="(\d+)"/.exec(selector); return match ? nodes.get(match[1]) : null; },
  remove() {},
};
let stdout = '';
const app = await createSolid(wasm, readFileSync(new URL('state.frame', base)), {
  document: {querySelector: selector => selector === '#solid-view' ? root : null},
  fetch: (url, options) => new Promise(resolve => held.push({url, options, resolve})),
  writeStdout(bytes) {
    stdout += new TextDecoder().decode(bytes);
    let end;
    while ((end = stdout.indexOf('\n')) >= 0) {
      trace.push(['effect', stdout.slice(0, end)]); stdout = stdout.slice(end + 1);
    }
  },
});
assert(app.accepted);
assert.equal(held.length, 0);
assert.equal(app.metrics.textWrites.length, 0);
trace.length = 0;

// These publications must happen before event() returns. An event-end update
// would lose local=1 and its effect, even if the final view looked correct.
app.exports.event(0);
const localWrites = trace.filter(item => item[0] === 'text' && item[1] === 'local');
assert.deepEqual(localWrites, [['text', 'local', '1'], ['text', 'local', '2']]);
for (const value of ['1', '2']) {
  const dom = trace.findIndex(item => item[0] === 'text' && item[1] === 'local' && item[2] === value);
  const effect = trace.findIndex(item => item[0] === 'effect' && item[1] === `local=${value}`);
  assert(effect > dom, `DOM must precede local=${value} effect`);
}
app.exports.flush();
const value = name => {
  const field = manifest.fields.find(item => item.name === name);
  const binding = manifest.bindings.find(item => item.kind === 'text' && item.code === `s.${field.field}`);
  return nodes.get(String(binding.id)).textContent;
};
assert.equal(value('seen'), '1'); assert.equal(value('tail'), '2');

trace.length = 0;
app.exports.event(3);
assert.deepEqual(trace.filter(item => item[0] === 'text' && item[1] === 'local'),
                 [['text', 'local', '5'], ['text', 'local', '7']]);
assert.equal(value('seen'), '5');
assert.equal(value('tail'), '2');
app.exports.flush();
assert.equal(value('tail'), '5');
app.exports.event(4);
assert.equal(value('label'), 'Bea π 🪿'); assert.equal(value('saved'), '');
app.exports.flush();
assert.equal(value('saved'), 'Ada π 🪿');

app.exports.event(1);
app.exports.flush();
assert.equal(value('input'), '1'); assert.equal(value('result'), '10');
assert.equal(held.length, 2);
assert(held[0].url.endsWith('/2') && held[1].url.endsWith('/3'));
assert(held[0].options.signal.aborted);
held[0].resolve(new Response('999')); held[1].resolve(new Response('30'));
for (let i = 0; i < 50 && value('input') !== '3'; i++) await new Promise(resolve => setTimeout(resolve, 2));
assert.equal(value('input'), '3'); assert.equal(value('result'), '30'); assert.equal(value('seen'), '1');

app.exports.event(2); app.exports.flush();
const writes = app.metrics.textWrites.length;
app.dispose();
for (const request of held.slice(2)) request.resolve(new Response('500'));
await new Promise(resolve => setTimeout(resolve, 5));
assert.equal(app.metrics.textWrites.length, writes);
console.log('PASS inline async-view flush DOM/effect ordering, held frame, queued replacement and disposal');

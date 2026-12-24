import assert from 'node:assert/strict';
import {readFileSync} from 'node:fs';
import {createSolid} from '../packages/browser/solid-bridge.js';

const out = process.env.GANDR_SERVER_FUNCTION_FLUSH_OUT;
const manifest = JSON.parse(readFileSync(`${out}/server-functions.json`, 'utf8'));
const getScore = manifest.functions.find(item => item.name === 'getScore');
assert(getScore?.url, manifest);
const html = readFileSync(`${out}/initial.html`, 'utf8');
const values = [...html.matchAll(/data-gs-text="(\d+)"[^>]*>([^<]*)</g)].map(match => [match[1], match[2]]);
assert.equal(values.length, 4, html);
const trace = [];
const nodes = new Map(values.map(([id, text]) => [id, {
  get textContent() { return text; },
  set textContent(value) { text = value; trace.push(['dom', id, value]); },
}]));
const held = [];
const requests = [];
let stdout = '';
const root = {querySelector(selector) {
  const match = /data-gs-text="(\d+)"/.exec(selector);
  return match ? nodes.get(match[1]) : null;
}, remove() {}};
const app = await createSolid(new WebAssembly.Module(readFileSync(`${out}/client.wasm`)), readFileSync(`${out}/state.bin`), {
  document: {querySelector: selector => selector === '#solid-view' ? root : null},
  writeStdout: bytes => {
    stdout += new TextDecoder().decode(bytes);
    let end;
    while ((end = stdout.indexOf('\n')) >= 0) {
      trace.push(['effect', stdout.slice(0, end)]);
      stdout = stdout.slice(end + 1);
    }
  },
  fetch: (url, options) => {
    requests.push({url, options});
    return new Promise(resolve => held.push({url, options, resolve}));
  },
});
assert(app.accepted);
assert.equal(requests.length, 0, 'SSR image resumes without RPC refetch');
const text = () => [...nodes.values()].map(node => node.textContent);
assert.deepEqual(text(), ['1', '8675312', '0', '0']);
assert.equal(app.metrics.textWrites.length, 0);
assert.deepEqual(trace, [['effect', 'rpc-flush-local=0']]);
trace.length = 0;
const waitFor = async (predicate, label) => {
  for (let i = 0; i < 200 && !predicate(); i++) await new Promise(resolve => setTimeout(resolve, 5));
  assert(predicate(), label);
};
const complete = (work, value) => work.resolve(new Response(String(value)));

// The first event contains two explicit flushes. Both DOM publications and
// effects must occur before event() returns, with no RPC lane involved.
const beforeInline = app.metrics.textWrites.length;
assert.notEqual(app.exports.event(0), 0);
assert.deepEqual(text().slice(2), ['2', '0']);
assert.equal(app.metrics.textWrites.length - beforeInline, 2);
assert.deepEqual(trace, [
  ['dom', '2', '1'], ['effect', 'rpc-flush-local=1'],
  ['dom', '2', '2'], ['effect', 'rpc-flush-local=2'],
]);
trace.length = 0;

// Refresh uses the existing public server-function RPC codec. flush() starts
// the replacement but retains the old coherent input/result frame.
assert.notEqual(app.exports.event(1), 0);
assert.equal(held.length, 1, 'RPC request uses the generated typed endpoint');
assert.deepEqual(text(), ['1', '8675312', '2', '0'], 'pending RPC retains exact coherent frame');
assert.deepEqual(trace, []);
for (const request of held) {
  assert(request.url.includes('/_gsx/rpc/'));
  assert.equal(new URL(request.url, 'http://localhost').pathname, getScore.url);
  assert.equal(request.options.method, 'POST');
  assert.equal(request.options.headers['X-GSX-RPC'], '1');
  assert(request.options.body instanceof Uint8Array || typeof request.options.body === 'string');
  assert.equal(typeof request.options.body === 'string' ? request.options.body : new TextDecoder().decode(request.options.body), '2\n3');
}
const old = held.splice(0, 1);
assert.notEqual(app.exports.event(1), 0);
const replacement = held.splice(0, 1);
assert.equal(replacement.length, 1);
assert.deepEqual(text(), ['1', '8675312', '2', '0'], 'newer input stays held with RPC replacement');
assert.deepEqual(trace, []);
assert(old[0].options.signal.aborted, 'superseded RPC is aborted');
assert.equal(typeof replacement[0].options.body === 'string' ? replacement[0].options.body : new TextDecoder().decode(replacement[0].options.body), '3\n3');
const writes = app.metrics.textWrites.length;
complete(old[0], '999999');
await new Promise(resolve => setTimeout(resolve, 15));
assert.equal(app.metrics.textWrites.length, writes, 'late superseded response cannot publish');
complete(replacement[0], '8675318');
await waitFor(() => app.tasks.pending() === 0 && text()[0] === '3', 'newer RPC completes');
assert.deepEqual(text(), ['3', '8675318', '2', '2']);

// A second refresh is superseded by a newer one. The old request is aborted;
// its late response cannot write. Disposal aborts the replacement as well.
assert.notEqual(app.exports.event(1), 0);
const disposed = held.splice(0);
assert.equal(disposed.length, 1);
const writesBeforeDispose = app.metrics.textWrites.length;
app.dispose();
assert(disposed.every(item => item.options.signal.aborted));
for (const item of disposed) complete(item, '777777');
await new Promise(resolve => setTimeout(resolve, 15));
assert.equal(app.metrics.textWrites.length, writesBeforeDispose);
console.log('PASS server-function RPC flush: inline DOM/effect order, retained pending view, typed POST, supersession and disposal');

import assert from 'node:assert/strict';
import { readFileSync } from 'node:fs';
import { createGooseImports } from '../packages/browser/vendor/runtime.js';
import { createMemoryAccess } from '../packages/browser/vendor/memory.js';
import { createSolid } from '../packages/browser/solid-bridge.js';

const folder = new URL('../build/async-string-args/', import.meta.url);
const state = { memory: null, memory64: false, reserve: null };
let output = '';
const goose = createGooseImports(createMemoryAccess(state), {
  writeStdout(bytes) { output += new TextDecoder().decode(bytes); },
  writeStderr(bytes) { throw new Error(new TextDecoder().decode(bytes)); },
});
const { instance } = await WebAssembly.instantiate(
  readFileSync(new URL('conformance.wasm', folder)),
  { goose, env: {
    gs_os_arg_count: () => 0n,
    gs_os_arg: () => {},
    gs_os_write_file: () => 1,
  } },
);
state.memory = instance.exports.memory;
state.reserve = instance.exports['goose.reserve'];
instance.exports._start();
assert.match(output, /PASS bounded string argument survives two async waits/);
console.log('async string arguments: Wasm conformance execution passed');

const client = new WebAssembly.Module(readFileSync(new URL('client.wasm', folder)));
const held = [];
const targets = new Map();
const dom = { querySelector(selector) {
  if (!targets.has(selector)) targets.set(selector, { textContent: '', setAttribute() {}, removeAttribute() {}, remove() {} });
  return targets.get(selector);
} };
const wait = async predicate => { for (let i = 0; i < 500; i++) { if (predicate()) return; await new Promise(r => setTimeout(r, 5)); } throw new Error('async string argument browser proof timed out'); };
const app = await (async () => createSolid(client, readFileSync(new URL('state.bin', folder)), {
  document: dom,
  fetch: (url, options) => new Promise(resolve => held.push({ url, options, resolve })),
}))(/* keep the host construction explicit for source provenance */);
assert(app.accepted);
app.exports.event(0); // Use Grace; the generated owner copies the new query into its frame.
await wait(() => held.length === 2);
for (const request of held) request.resolve(new Response(request.url.split('/').at(-1)));
await wait(() => app.exports.status() === 2);
assert(app.tasks.trace.slice(-2).every(task => task.accepted));
app.dispose();
assert.equal(app.exports.event(0), 0n);
console.log('async string arguments: browser refresh copied string input across suspension');

import assert from 'node:assert/strict';
import {readFileSync} from 'node:fs';
import {createTasks} from '../packages/browser/task-bridge.js';

// The fetcher deliberately ignores AbortSignal. This is the real host path
// used by task-bridge, with a generated Wasm application rather than a fake
// callback handler.
const module = new WebAssembly.Module(readFileSync('build/public/tasks.wasm'));
const pending = [];
const renders = [];
const app = await createTasks(module, {
  fetch: (url, options) => new Promise(resolve => pending.push({url, options, resolve})),
  onResult: text => renders.push(text),
});
const turn = () => new Promise(resolve => setTimeout(resolve, 0));

app.begin(0);
assert.equal(pending.length, 2);
await turn();

// Replacing the scope cancels the first two requests, but the fetcher will
// still resolve them. Their completion must be rejected before clock.run()
// advances/renders the replacement scope.
app.begin(0);
assert.equal(pending.length, 4);
const replacementRenderCount = renders.length;
const replacementStatus = app.exports.status();
pending[0].resolve(new Response('999'));
await turn();
assert.equal(app.exports.status(), replacementStatus);
assert.equal(renders.length, replacementRenderCount);
assert.equal(app.trace[0].accepted, false);

pending[2].resolve(new Response('17'));
pending[3].resolve(new Response('25'));
for (let i = 0; i < 40 && app.exports.status() === 1; i++) await turn();
assert.equal(app.exports.status(), 2);
assert.equal(app.exports.total(), 42n);

// Disposal also invalidates completions before the host clock is entered.
app.begin(0);
assert.equal(pending.length, 6);
const disposedRenderCount = renders.length;
app.dispose();
pending[4].resolve(new Response('999'));
pending[5].resolve(new Response('999'));
await turn();
assert.equal(renders.length, disposedRenderCount);
assert.equal(app.pending(), 0);
console.log('PASS stale fetch completions are rejected before clock advancement on replacement and disposal');

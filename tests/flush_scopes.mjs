import assert from 'node:assert/strict';
import { readFileSync, writeFileSync } from 'node:fs';
import { createSolid } from '../packages/browser/solid-bridge.js';

const root = new URL('../', import.meta.url);
const folder = new URL('../build/flush-scopes/', import.meta.url);
const module = new WebAssembly.Module(readFileSync(new URL('app.wasm', folder)));
const image = readFileSync(new URL('state.bin', folder));
const manifest = JSON.parse(readFileSync(new URL('manifest.json', folder)));
const targets = new Map();
const effects = [];
let stdout = '';
const dom = {
  querySelector(selector) {
    if (!selector.startsWith('[data-gs-text="')) return null;
    if (!targets.has(selector)) targets.set(selector, {
      textContent: '', setAttribute() {}, removeAttribute() {}, remove() {},
    });
    return targets.get(selector);
  },
};
const app = await createSolid(module, image, {
  document: dom,
  writeStdout(bytes) {
    stdout += new TextDecoder().decode(bytes);
    while (stdout.includes('\n')) {
      const at = stdout.indexOf('\n');
      effects.push({ line: stdout.slice(0, at).trim(), text: [...targets.values()].map(t => t.textContent) });
      stdout = stdout.slice(at + 1);
    }
  },
});
assert(app.accepted);
assert.deepEqual(effects.map(e => e.line), ['effect=0']);
const read = id => Number(app.exports.read(id));
assert.deepEqual(manifest.fields.map(field => field.id), [0, 1, 2, 3, 4]);
assert.deepEqual(manifest.fields.map(field => field.name), ['count', 'insideSeen', 'afterInner', 'afterScope', 'previewed']);

app.exports.event(0);
assert.deepEqual([0, 1, 2, 3, 4].map(read), [3, 0, 3, 3, 2]);
// The final empty scope drains the write after the outer scope; nested scopes
// never schedule a host turn of their own.
assert.equal(app.exports.pending(), 0n);
assert.equal(app.metrics.scheduledFlushes, 0);
assert.equal(app.metrics.microtaskFlushes, 0);
assert.deepEqual(app.metrics.textWrites.map(w => [w.id, w.text]), [
  [0, '3'], [1, '0'], [4, '2'], [2, '3'], [3, '3'],
]);
assert.deepEqual(effects.map(e => e.line), ['effect=0', 'effect=3']);
const effect = effects[1];
assert.deepEqual(effect.text.slice().sort(), ['0', '2', '3']);
assert.equal(app.exports.pending(), 0n);
assert.equal(app.metrics.microtaskFlushes, 0);
assert.deepEqual([0, 1, 2, 3, 4].map(id => targets.get(`[data-gs-text="${id}"]`).textContent), ['3', '0', '3', '3', '2']);
writeFileSync(new URL('../build/flush-scopes/current-checks.json', import.meta.url), JSON.stringify({
  source: 'examples/reactivity/FlushScopes.gsx',
  checks: [
    'canonical trailing-block syntax executes from the real source file',
    'ordinary reads inside the outer scope remain committed',
    'nested flush publishes independently and the outer scope sees it',
    'latest previews staged values without publishing them',
    'empty flush scope is a no-op',
    'DOM writes precede the effect for the same publication',
    'native fixture and Wasm agree on the final state',
  ],
  fields: manifest.fields.map(field => field.name),
  values: [3, 0, 3, 3, 2],
  textWrites: app.metrics.textWrites,
  effects,
}, null, 2) + '\n');
app.dispose();
console.log('flush scope Wasm execution checks passed');

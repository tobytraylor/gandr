// Behavioral checks for analysis candidates; these do not replace app.wasm.
import assert from 'node:assert/strict';
import { readFileSync, writeFileSync } from 'node:fs';
import { createBridge } from '../packages/browser/bridge.js';

const root = new URL('../', import.meta.url);
const names = ['full', 'full-oz', 'no_diagnostics', 'no_diagnostics-oz',
  'json_reader', 'json_reader_no_diagnostics', 'json_reader_no_diagnostics-oz'];
const rows = [];
for (const name of names) {
  const bytes = readFileSync(new URL(`build/size-analysis/${name}.wasm`, root));
  assert(WebAssembly.validate(bytes));
  const text = new Map();
  const dom = { querySelector: key => ({ set textContent(v) { text.set(key, v); } }) };
  let wire = 'success';
  const tasks = [];
  const app = await createBridge(new WebAssembly.Module(bytes), { document: dom, fetch: url => new Promise(resolve => {
    tasks.push({ url, resolve, wire });
  }) });
  const finish = async (position, overrides = {}) => {
    const task = tasks.splice(position, 1)[0];
    assert(task);
    const slot = task.url.startsWith('/api/a') ? 0 : 1;
    const response = JSON.stringify({ label: slot ? 'Source B' : 'Source A', value: slot ? 25 : 17,
      payload: 'x'.repeat(32000), nested: { list: [null, true, 1.25, 'a\\b'] }, ...overrides });
    task.resolve(new Response(task.wire === 'malformed' && slot === 1 ? '{bad json' : response,
      { status: task.wire === 'http-error' && slot === 1 ? 503 : 200 }));
    // Wait through both fetch/arrayBuffer promise continuations.
    await new Promise(resolve => setImmediate(resolve));
  };
  app.exports.initialize();
  assert.equal(app.exports.increment(), 1n);
  assert.equal(app.exports.increment(), 2n);
  assert.equal(text.get('#count'), '2');
  app.exports.start(0);
  assert.equal(tasks.length, 2);
  await finish(1); // B completes before A.
  assert.equal(text.get('#total'), 'Waiting for both results');
  await finish(0);
  assert.equal(text.get('#total'), '42');
  assert(text.get('#second').includes('Source B: 25'));

  app.exports.start(0);
  await finish(0, { label: 'A quote " and Unicode 🪿', value: -7 });
  await finish(0, { value: 49 });
  assert.equal(text.get('#total'), '42');
  assert(text.get('#first').includes('A quote " and Unicode 🪿'));

  for (const scenario of ['http-error', 'malformed', 'wrong-shape']) {
    wire = scenario;
    app.exports.start(0);
    await finish(0);
    await finish(0, scenario === 'wrong-shape' ? { value: 'bad' } : {});
    assert.equal(text.get('#total'), 'Unavailable');
  }
  wire = 'success';
  for (let round = 0; round < 5; round++) {
    app.exports.start(0);
    await finish(0);
    await finish(0);
    assert.equal(text.get('#total'), '42');
  }
  const warm = app.memory.buffer.byteLength;
  app.exports.start(0);
  await finish(0);
  await finish(0);
  assert.equal(app.memory.buffer.byteLength, warm);
  rows.push({ name, bytes: bytes.length, passed: true,
    coverage: ['Wasm validation', 'persistent counter', 'two operations started before completion', 'reverse completion order',
      'large payload', 'unknown nested values', 'negative integer', 'escaped Unicode label', 'HTTP failure',
      'malformed JSON', 'schema mismatch', 'repeated cycles and warmed memory reuse'] });
  console.log(`PASS ${name} (${bytes.length} bytes)`);
}
writeFileSync(new URL('results/wasm-size-variant-checks.json', root), JSON.stringify({ node: process.version, rows }, null, 2) + '\n');

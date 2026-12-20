import assert from 'node:assert/strict';
import fs from 'node:fs/promises';
import { createWasmServer, createWasmRouter } from '../extensions/adapters/cloudflare/runtime.js';

const entries = JSON.parse(await fs.readFile('build/cloudflare/registry.json'));
for (const entry of entries) entry.module = await WebAssembly.compile(await fs.readFile('build/cloudflare/' + entry.file));
const module = entries[0].module;
const registry = JSON.parse(await fs.readFile('build/server_functions/server-functions.json'));
const origin = process.env.GANDR_CLOUDFLARE_ORIGIN || 'https://gandr.test';
const local = createWasmRouter(entries);
const send = request => process.env.GANDR_CLOUDFLARE_ORIGIN ? fetch(request) : local.fetch(request);
const path = name => registry.functions.find(f => f.name === name).url;
async function rpc(name, body, headers = {}) {
  return send(new Request(origin + path(name), { method: 'POST', body,
    headers: { Origin: origin, 'X-GSX-RPC': '1', 'Content-Type': 'application/octet-stream', ...headers } }));
}
const cases = [
  ['echo', '-9223372036854775808', '-9223372036854775808'],
  ['sumFour', '1\n2\n3\n4', '10'],
  ['matches', '1\n2\ntrue', 'true'],
  ['applicationName', '', 'GSX1\n5:Gandr\n'],
  ['getScore', '7\n3', '8675330'],
  ['defaultNumber', '', '7'],
];
for (const [name, input, expected] of cases) {
  const response = await rpc(name, input);
  assert.equal(response.status, 200, name);
  assert.equal(await response.text(), expected, name);
  assert.equal(response.headers.get('Cache-Control'), 'no-store');
}
const concurrent = await Promise.all(Array.from({ length: 4 }, (_, i) => rpc('getScore', `${i}\n2`)));
for (const [i, response] of concurrent.entries()) {
  assert.equal(response.status, 200);
  assert.equal(await response.text(), String(8675309 + i * 2));
}
assert.equal((await rpc('echo', '01')).status, 400);
assert.equal((await rpc('echo', '1', { Origin: 'https://other.test' })).status, 403);
assert.equal((await send(new Request(origin + path('echo')))).status, 403);
assert.equal((await rpc('echo', 'x'.repeat(17000))).status, 413);
assert.equal((await send(new Request(origin + '/unknown-backend-route'))).status, 404);
if (!process.env.GANDR_CLOUDFLARE_ORIGIN) {
  const controller = new AbortController();
  const pending = local.fetch(new Request(origin + '/compiled-async/input/1', { signal: controller.signal }));
  setTimeout(() => controller.abort(), 5);
  assert.equal((await pending).status, 499);
  const timeout = createWasmServer(module, { timeout: 25 });
  assert.equal((await timeout.fetch(new Request(origin + '/compiled-async/input/1'))).status, 503);
}
// Same generated stream renderer and patch framing as the native server.
for (const route of ['/demos/compiler-streaming', '/demos/loading-streaming']) {
  const response = await send(new Request(origin + route));
  assert.equal(response.status, 200);
  const reader = response.body.getReader();
  let html = '', sawHoleBeforePatch = false;
  for (;;) {
    const { value, done } = await reader.read();
    if (done) break;
    html += new TextDecoder().decode(value);
    if (html.includes('data-region=') && !html.includes('data-gandr-patch=')) sawHoleBeforePatch = true;
  }
  assert(sawHoleBeforePatch, route + ': shell with slots must arrive before async patches');
  assert.match(html, /data-gandr-patch=/);
  assert.match(html, /id="solid-state"/);
  assert.match(html, /<\/body><\/html>$/);
}
const loading = JSON.parse(await fs.readFile('build/server-loading/server-functions.json'));
const number = loading.functions.find(f => f.name === 'readValue');
const result = await send(new Request(origin + number.url, { method: 'POST', body: 'GSXA1\n9\n',
  headers: { Origin: origin, 'X-GSX-RPC': '1', 'Content-Type': 'application/octet-stream' } }));
assert.equal(result.status, 200);
assert.equal(await result.text(), '26');
const actions = JSON.parse(await fs.readFile('build/actions/server-functions.json'));
const action = actions.functions.find(f => f.name === 'savePreferences');
const saved = await send(new Request(origin + action.url, { method: 'POST', body: 'GSXA1\n7:<Gandr>\n5:basic\n5:email\n',
  headers: { Origin: origin, 'X-GSX-RPC': '1', 'Content-Type': 'application/octet-stream' } }));
assert.equal(saved.status, 200);
assert(BigInt(await saved.text()) > 0n);
const diagnostic = await send(new Request(origin + '/server-actions/state'));
assert.equal(diagnostic.status, 200);
assert.equal(diagnostic.headers.get('Cache-Control'), 'no-store');
// A real deployment may route a later request to a different ephemeral isolate.
if (!process.env.GANDR_CLOUDFLARE_ORIGIN) assert.match(await diagnostic.text(), /&lt;Gandr&gt;/);
if (!process.env.GANDR_CLOUDFLARE_ORIGIN) {
  const bounded = createWasmServer(module);
  const make = value => new Request(origin + path('getScore'), { method: 'POST', body: `${value}\n2`,
    headers: { Origin: origin, 'X-GSX-RPC': '1', 'Content-Type': 'application/octet-stream' } });
  const admitted = [1, 2, 3, 4, 5].map(i => bounded.fetch(make(i)));
  const responses = await Promise.all(admitted);
  assert.equal(responses.filter(r => r.status === 200).length, 4);
  assert.equal(responses.filter(r => r.status === 503).length, 1);
  for (let i = 0; i < 30; i++) {
    const response = await bounded.fetch(new Request(origin + path('echo'), { method: 'POST', body: String(i),
      headers: { Origin: origin, 'X-GSX-RPC': '1', 'Content-Type': 'application/octet-stream' } }));
    assert.equal(await response.text(), String(i));
  }
  assert.deepEqual({ ...bounded.statistics(), memoryBytes: 0 }, { active: 0, roots: 0, memoryBytes: 0, poisoned: false });
  assert(bounded.statistics().memoryBytes <= 96 * 1024 * 1024);
}
await fs.mkdir('build/cloudflare', { recursive: true });
const proofName = !process.env.GANDR_CLOUDFLARE_ORIGIN ? 'node' :
  ['localhost', '127.0.0.1'].includes(new URL(origin).hostname) ? 'workerd' : 'published';
await fs.writeFile(`build/cloudflare/${proofName}-proof.json`,
  JSON.stringify({ runtime: process.env.GANDR_CLOUDFLARE_ORIGIN || 'node', cases: cases.length,
    concurrentRequests: concurrent.length, source: 'existing compiler-generated server_function_model_rpc', passed: true }, null, 2) + '\n');
console.log('PASS server Wasm: generated typed RPC, async I/O, concurrent isolation and request guards');

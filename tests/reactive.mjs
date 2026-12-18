import {ports} from './ports.mjs';
import assert from 'node:assert/strict';
import { spawn } from 'node:child_process';
import { once } from 'node:events';
import { existsSync, readFileSync, readdirSync, writeFileSync } from 'node:fs';
import { fileURLToPath } from 'node:url';
import path from 'node:path';
import os from 'node:os';
import { gzipSync } from 'node:zlib';
import { createHash } from 'node:crypto';
import { chromium, firefox } from 'playwright';
import { createCustomer } from '../packages/browser/customer-bridge.js';

const root = fileURLToPath(new URL('../', import.meta.url));
const nativeBinary = process.argv[2] ? path.resolve(process.argv[2]) : path.join(root, 'build/reactor');
const origin = `http://127.0.0.1:${ports.reactive}`;
const wasm = readFileSync(path.join(root, 'build/public/customer.wasm'));
const module = new WebAssembly.Module(wasm);
const results = { checks: [], engines: [], wasmBytes: wasm.length, gzipBytes: gzipSync(wasm).length };
results.sourcesSha256 = Object.fromEntries([
  'examples/legacy/reactive/tasks.goose', 'examples/legacy/reactive/customer.goose', 'examples/legacy/reactive/client.goose',
  'examples/legacy/reactive/customer_server.goose', 'packages/browser/customer-bridge.js',
  'website/host/reactor.goose', 'packages/server/transport.c',
].map(name => [name, createHash('sha256').update(readFileSync(path.join(root, name))).digest('hex')]));
results.wasmSha256 = createHash('sha256').update(wasm).digest('hex');
results.nativeBinarySha256 = createHash('sha256').update(readFileSync(nativeBinary)).digest('hex');
const check = (name, evidence = {}) => { console.log(`PASS ${name}`); results.checks.push({ name, ...evidence }); };
const encoder = new TextEncoder();
const bytes = value => encoder.encode(JSON.stringify(value));
const profile = id => ({ id, name: id === 1 ? 'Ada & Co' : id === 2 ? 'Grace <Labs>' : 'Recovered' });
const orders = id => id === 1 ? { id, count: 2, amount0: 1250, amount1: 2750 } : { id, count: 3, amount0: 500, amount1: 1500, amount2: 2500 };
const flush = async () => { for (let i = 0; i < 8; i++) await new Promise(resolve => setImmediate(resolve)); };
function controlled() {
  const calls = [];
  return { calls, fetch(url, options) { return new Promise(resolve => calls.push({ url, options, resolve })); },
    async finish(call, value, status = 200) { call.resolve(new Response(typeof value === 'string' ? value : JSON.stringify(value), { status })); await flush(); },
  };
}
function mockDom() {
  const nodes = new Map();
  for (const [key, text] of Object.entries({ '#customer-name': 'Ada & Co', '#customer-id': '1', '#customer-order-count': '2', '#customer-total': '4000', '#customer-pending': 'Up to date', '#customer-error': '', '#customer-view': '' })) {
    nodes.set(key, { textContent: text, removed: false, remove() { this.removed = true; } });
  }
  return { nodes, querySelector(selector) { assert(nodes.has(selector), selector); return nodes.get(selector); } };
}
function executable(name, type) {
  if (process.env[`PROTOTYPE_${name.toUpperCase()}_EXECUTABLE`]) return process.env[`PROTOTYPE_${name.toUpperCase()}_EXECUTABLE`];
  if (existsSync(type.executablePath())) return type.executablePath();
  const cache = path.join(os.homedir(), '.cache/ms-playwright');
  const prefix = name === 'chromium' ? 'chromium_headless_shell-' : 'firefox-';
  for (const dir of readdirSync(cache).filter(d => d.startsWith(prefix)).sort((a, b) => b.localeCompare(a, undefined, { numeric: true }))) {
    const file = path.join(cache, dir, name === 'chromium' ? 'chrome-headless-shell-linux64/chrome-headless-shell' : 'firefox/firefox');
    if (existsSync(file)) return file;
  }
}

const server = spawn(nativeBinary, [String(ports.reactive)], { cwd: root, stdio: ['ignore', 'pipe', 'pipe'] });
let log = '';
server.stdout.on('data', data => { log += data; });
server.stderr.on('data', data => { log += data; });
try {
  let ready = false;
  for (let i = 0; i < 100; i++) {
    if (server.exitCode !== null) throw Error(log);
    try { ready = (await fetch(`${origin}/health`)).ok; } catch {}
    if (ready) break;
    await new Promise(resolve => setTimeout(resolve, 30));
  }
  assert(ready, log);
  const started = performance.now();
  const response = await fetch(`${origin}/customers`);
  assert.equal(response.status, 200);
  assert(response.headers.get('content-type').startsWith('text/html'));
  const html = await response.text();
  const elapsed = performance.now() - started;
  assert(html.includes('Ada &amp; Co') && html.includes('id="customer-total">4000'));
  assert(elapsed < 800, `SSR loads should overlap: ${elapsed}`);
  const image = Buffer.from(html.match(/id="customer-state"[^>]*>([^<]+)</)[1], 'base64');
  assert.equal(image.length, 92);
  check('native SSR runs shared model with concurrent backend HTTP reads', { elapsedMs: elapsed, snapshotBytes: image.length });
  const second = await (await fetch(`${origin}/customers/2`)).text();
  assert(second.includes('Grace &lt;Labs&gt;') && second.includes('id="customer-total">4500'));
  assert.equal((await fetch(`${origin}/customers/3`)).status, 502);
  check('native rendering derives alternate totals, escapes text and propagates errors');

  const transport = controlled();
  const dom = mockDom();
  const app = await createCustomer(module, image, { document: dom, fetch: transport.fetch });
  assert(app.accepted);
  assert.equal(app.exports.total(), 4000n);
  assert.equal(app.metrics.domWrites, 0);
  assert.equal(transport.calls.length, 0);
  assert.equal(app.metrics.copies, 1);
  check('Wasm resumes native completed data without fetching or initial DOM writes');

  for (const [name, mutate] of Object.entries({
    truncated: b => b.subarray(0, -1),
    magic: b => { b.writeUInt32LE(0, 0); return b; },
    version: b => { b.writeUInt32LE(9, 4); return b; },
    identity: b => { b.writeInt32LE(2, 8); return b; },
    nameLength: b => { b.writeUInt32LE(33, 16); return b; },
    orderCount: b => { b.writeUInt32LE(5, 56); return b; },
    negativeAmount: b => { b.writeBigInt64LE(-1n, 60); return b; },
  })) {
    const bad = await createCustomer(module, mutate(Buffer.from(image)), { document: dom, fetch: transport.fetch });
    assert.equal(bad.accepted, false);
    assert.equal(bad.exports.select(2), 0);
    assert.equal(bad.metrics.domWrites, 0);
    check(`reject invalid resumed state: ${name}`);
  }

  assert(app.exports.select(2));
  assert.equal(transport.calls.length, 2);
  assert.equal(app.exports.pending(), 1);
  assert.equal(app.exports.committed_customer(), 1);
  const startGap = Math.abs(app.trace[0].started - app.trace[1].started);
  assert(startGap < 20);
  await transport.finish(transport.calls[1], orders(2));
  assert.equal(app.exports.pending(), 1);
  assert.equal(app.exports.committed_customer(), 1);
  assert.equal(app.exports.total(), 4000n);
  await transport.finish(transport.calls[0], profile(2));
  assert.equal(app.exports.pending(), 0);
  assert.equal(app.exports.committed_customer(), 2);
  assert.equal(app.exports.total(), 4500n);
  assert.equal(dom.nodes.get('#customer-name').textContent, 'Grace <Labs>');
  assert.equal(app.exports.select(2), 0);
  check('typed paired resource dispatches together and commits atomically in reverse completion order', { startGapMs: startGap });

  app.exports.select(1);
  const obsolete = transport.calls.slice(-2);
  app.exports.select(2);
  assert(obsolete.every(call => call.options.signal.aborted));
  const current = transport.calls.slice(-2);
  await transport.finish(current[0], profile(2));
  await transport.finish(current[1], orders(2));
  const writes = app.metrics.domWrites;
  // This transport deliberately ignores AbortSignal to force real late completions.
  await transport.finish(obsolete[1], orders(1));
  await transport.finish(obsolete[0], profile(1));
  assert.equal(app.exports.committed_customer(), 2);
  assert.equal(app.exports.total(), 4500n);
  assert.equal(app.metrics.domWrites, writes);
  app.deliver(app.exports.generation(), 0, 200, bytes(profile(1)));
  app.deliver(app.exports.generation(), 9, 200, bytes(orders(1)));
  assert.equal(app.metrics.domWrites, writes);
  check('supersession cancels work and ignores late, duplicate and invalid-slot completions');

  app.exports.select(3);
  await transport.finish(transport.calls.at(-2), profile(3));
  await transport.finish(transport.calls.at(-1), 'unavailable', 500);
  assert.equal(app.exports.pending(), 0);
  assert.equal(app.exports.error(), 500);
  assert.equal(app.exports.committed_customer(), 2);
  assert.equal(app.exports.total(), 4500n);
  assert(dom.nodes.get('#customer-error').textContent.includes('Previous data retained'));
  app.exports.refresh();
  await transport.finish(transport.calls.at(-2), profile(3));
  await transport.finish(transport.calls.at(-1), orders(3));
  assert.equal(app.exports.error(), 0);
  assert.equal(app.exports.committed_customer(), 3);
  check('refresh failure retains a coherent old result and explicit retry recovers');

  for (const [name, payload, slot] of [
    ['malformed JSON', '{bad', 0],
    ['wrong customer ID', profile(1), 0],
    ['overlong name', { id: 4, name: 'x'.repeat(33) }, 0],
    ['excess order capacity', { id: 4, count: 5 }, 1],
    ['negative amount', { id: 4, count: 1, amount0: -1 }, 1],
  ]) {
    app.exports.select(4); app.exports.refresh();
    // Resolve superseded transport calls too, so the host pending set can drain.
    for (const call of transport.calls.filter(c => c.options.signal.aborted && !c.done)) {
      call.done = true; call.resolve(new Response('{}'));
    }
    const calls = transport.calls.slice(-2);
    await transport.finish(calls[slot], payload);
    await transport.finish(calls[1 - slot], slot === 0 ? orders(4) : profile(4));
    assert.equal(app.exports.error(), 422);
    assert.equal(app.exports.committed_customer(), 3);
    check(`typed decoder rejects ${name} without partial commit`);
  }

  app.exports.refresh();
  await transport.finish(transport.calls.at(-2), { id: 4, name: 'x'.repeat(17000) });
  await transport.finish(transport.calls.at(-1), orders(4));
  assert.equal(app.exports.error(), 502);
  assert.equal(app.exports.committed_customer(), 3);
  check('browser adapter bounds response bytes before Goose decoding');

  app.exports.select(2);
  await transport.finish(transport.calls.at(-2), profile(2));
  await transport.finish(transport.calls.at(-1), orders(2));
  const warmed = app.memory.buffer.byteLength;
  for (let i = 0; i < 24; i++) {
    app.exports.refresh();
    await transport.finish(transport.calls.at(-2), profile(2));
    await transport.finish(transport.calls.at(-1), orders(2));
  }
  assert.equal(app.memory.buffer.byteLength, warmed);
  check('repeated async refreshes reuse warmed Wasm memory', { bytes: warmed });

  app.exports.select(1);
  const last = transport.calls.slice(-2);
  app.dispose(); app.dispose();
  assert.equal(app.exports.active(), 0);
  assert.equal(app.exports.pending(), 0);
  assert(last.every(call => call.options.signal.aborted));
  const disposedWrites = app.metrics.domWrites;
  await transport.finish(last[0], profile(1));
  await transport.finish(last[1], orders(1));
  assert.equal(app.exports.select(2), 0);
  assert.equal(app.metrics.domWrites, disposedWrites);
  assert(dom.nodes.get('#customer-view').removed);
  assert.equal(app.pending(), 0);
  assert.deepEqual(app.metrics.ignoredErrors, []);
  check('disposal cancels tasks, releases pending operations and rejects later activity');

  for (const [name, type] of [['chromium', chromium], ['firefox', firefox]]) {
    const browser = await type.launch({ headless: true, executablePath: executable(name, type) });
    results.engines.push({ name, version: browser.version() });
    try {
      const context = await browser.newContext({ javaScriptEnabled: false });
      const plain = await context.newPage();
      await plain.goto(`${origin}/customers`);
      assert.equal(await plain.locator('#customer-name').textContent(), 'Ada & Co');
      assert.equal(await plain.locator('#customer-total').textContent(), '4000');
      await context.close();
      check(`${name}: complete native HTML works with JavaScript disabled`);

      const page = await browser.newPage({ viewport: { width: 1100, height: 950 } });
      const errors = [];
      page.on('pageerror', error => errors.push(error.message));
      const requests = [];
      page.on('request', request => { if (request.url().includes('/customer-api/')) requests.push(request.url()); });
      let release;
      const gate = new Promise(resolve => { release = resolve; });
      await page.route('**/customer-bridge.js', async route => { await gate; await route.continue(); });
      await page.goto(`${origin}/customers`, { waitUntil: 'commit' });
      await page.waitForFunction(() => document.getElementById('customer-state'));
      await page.locator('#customer-note').fill('Typed before activation');
      await page.locator('#customer-note').focus();
      await page.evaluate(() => {
        const view = document.getElementById('customer-view');
        globalThis.beforeCustomer = { view, html: view.outerHTML, name: document.getElementById('customer-name'), mutations: [] };
        new MutationObserver(records => beforeCustomer.mutations.push(...records)).observe(view, { subtree: true, childList: true, characterData: true, attributes: true });
      });
      release();
      await page.waitForFunction(() => globalThis.gooseCustomer || globalThis.gooseCustomerError);
      const activation = await page.evaluate(() => ({ accepted: gooseCustomer.accepted, writes: gooseCustomer.metrics.domWrites,
        mutations: beforeCustomer.mutations.length, same: beforeCustomer.view === document.getElementById('customer-view') && beforeCustomer.html === beforeCustomer.view.outerHTML,
        focus: document.activeElement.id, note: document.getElementById('customer-note').value, requests: gooseCustomer.trace.length }));
      assert.deepEqual(activation, { accepted: true, writes: 0, mutations: 0, same: true, focus: 'customer-note', note: 'Typed before activation', requests: 0 });
      assert.equal(requests.length, 0);
      check(`${name}: resumption preserves DOM/input/focus and issues no data requests`, activation);

      let releaseOrders;
      const ordersGate = new Promise(resolve => { releaseOrders = resolve; });
      await page.route('**/customer-api/orders/2', async route => { await ordersGate; await route.continue(); });
      await page.selectOption('#customer-selection', '2');
      await page.waitForFunction(() => gooseCustomer.trace.some(t => t.url.endsWith('/profile/2') && t.finished));
      assert.equal(await page.locator('#customer-name').textContent(), 'Ada & Co');
      assert.equal(await page.locator('#customer-total').textContent(), '4000');
      assert(await page.evaluate(() => gooseCustomer.exports.pending()));
      releaseOrders();
      await page.waitForFunction(() => !gooseCustomer.exports.pending());
      assert.equal(await page.locator('#customer-name').textContent(), 'Grace <Labs>');
      assert.equal(await page.locator('#customer-total').textContent(), '4500');
      assert(await page.evaluate(() => beforeCustomer.name === document.getElementById('customer-name')));
      await page.unroute('**/customer-api/orders/2');
      check(`${name}: selection retains old data until both real HTTP results commit`);

      await page.selectOption('#customer-selection', '3');
      await page.waitForFunction(() => !gooseCustomer.exports.pending() && gooseCustomer.exports.error() === 500);
      assert.equal(await page.locator('#customer-name').textContent(), 'Grace <Labs>');
      assert.equal(await page.locator('#customer-total').textContent(), '4500');
      const beforeRetry = await page.evaluate(() => gooseCustomer.trace.length);
      await page.click('#customer-refresh');
      await page.waitForFunction(() => !gooseCustomer.exports.pending());
      assert.equal(await page.evaluate(() => gooseCustomer.trace.length), beforeRetry + 2);
      await page.selectOption('#customer-selection', '2');
      await page.waitForFunction(() => !gooseCustomer.exports.pending() && gooseCustomer.exports.error() === 0);
      check(`${name}: backend error retains prior data; retry and selection recover`);

      await page.selectOption('#customer-selection', '1');
      await page.selectOption('#customer-selection', '2');
      await page.waitForFunction(() => !gooseCustomer.exports.pending());
      assert.equal(await page.locator('#customer-id').textContent(), '2');
      assert((await page.evaluate(() => gooseCustomer.trace)).some(t => t.error === 'AbortError'));
      check(`${name}: rapid selection changes cancel obsolete browser work`);
      if (name === 'chromium') await page.screenshot({ path: path.join(root, 'results/reactive-customers.png'), fullPage: true });

      await page.selectOption('#customer-selection', '1');
      await page.click('#customer-remove');
      await page.waitForFunction(() => !gooseCustomer.exports.active() && gooseCustomer.pending() === 0);
      assert.equal(await page.locator('#customer-view').count(), 0);
      assert.equal(await page.evaluate(() => gooseCustomer.exports.select(2)), 0);
      assert.deepEqual(await page.evaluate(() => gooseCustomer.metrics.ignoredErrors), []);
      assert.deepEqual(errors, []);
      check(`${name}: removing the component disposes requests without later DOM writes`);

      const early = await browser.newPage();
      let activate;
      const earlyGate = new Promise(resolve => { activate = resolve; });
      await early.route('**/customer-bridge.js', async route => { await earlyGate; await route.continue(); });
      await early.goto(`${origin}/customers`, { waitUntil: 'commit' });
      await early.waitForFunction(() => document.getElementById('customer-state'));
      await early.selectOption('#customer-selection', '2');
      assert.equal(await early.locator('#customer-id').textContent(), '1');
      activate();
      await early.waitForFunction(() => globalThis.gooseCustomer && !gooseCustomer.exports.pending() && gooseCustomer.exports.committed_customer() === 2);
      assert.equal(await early.evaluate(() => gooseCustomer.trace.length), 2);
      assert.equal(await early.locator('#customer-total').textContent(), '4500');
      await early.evaluate(() => gooseCustomer.dispose());
      await early.close();
      check(`${name}: selection made before activation becomes a new async load`);
    } finally { await browser.close(); }
  }
  for (let i = 0; i < 80; i++) {
    results.finalStats = await (await fetch(`${origin}/stats`)).json();
    if (results.finalStats.active_ops === 0) break;
    await new Promise(resolve => setTimeout(resolve, 30));
  }
  assert.equal(results.finalStats.active_ops, 0);
  check('native request/task storage drains after browser disposal', results.finalStats);
} finally {
  if (server.exitCode === null) { server.kill('SIGTERM'); await once(server, 'exit'); }
  assert.equal(server.exitCode, 0, log);
  assert.doesNotMatch(log, /AddressSanitizer|LeakSanitizer|UndefinedBehaviorSanitizer|runtime error:/, log);
}
writeFileSync(path.join(root, nativeBinary.endsWith('-asan') ? 'results/reactive-sanitizer-checks.json' : 'results/reactive-checks.json'), JSON.stringify(results, null, 2) + '\n');
console.log(`${results.checks.length} reactive checks passed.`);

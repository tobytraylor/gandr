import {ports} from './ports.mjs';
import assert from 'node:assert/strict';
import { spawn } from 'node:child_process';
import { once } from 'node:events';
import { readFileSync, writeFileSync, existsSync, readdirSync } from 'node:fs';
import { fileURLToPath } from 'node:url';
import { createHash } from 'node:crypto';
import { gzipSync } from 'node:zlib';
import path from 'node:path';
import os from 'node:os';
import { chromium, firefox } from 'playwright';
import { createGraph } from '../packages/browser/graph-bridge.js';

const root = fileURLToPath(new URL('../', import.meta.url));
const binary = process.argv[2] ? path.resolve(process.argv[2]) : path.join(root, 'build/reactor');
const origin = `http://127.0.0.1:${ports.graph}`;
const wasm = readFileSync(path.join(root, 'build/public/graph.wasm'));
const module = new WebAssembly.Module(wasm);
const results = { checks: [], engines: [], wasmBytes: wasm.length, gzipBytes: gzipSync(wasm).length };
const hash = bytes => createHash('sha256').update(bytes).digest('hex');
results.nativeBinarySha256 = hash(readFileSync(binary));
results.wasmSha256 = hash(wasm);
results.sourcesSha256 = Object.fromEntries(['graph.goose', 'customer_graph.goose', 'graph_client.goose', 'graph_server.goose'].map(name => [`examples/legacy/reactive/${name}`, hash(readFileSync(path.join(root, 'examples/legacy/reactive', name)))]));
for (const name of ['packages/browser/graph-bridge.js', 'packages/server/transport.c']) results.sourcesSha256[name] = hash(readFileSync(path.join(root, name)));
const check = (name, evidence = {}) => { console.log(`PASS ${name}`); results.checks.push({ name, ...evidence }); };
const flush = async () => { for (let i = 0; i < 8; i++) await new Promise(resolve => setImmediate(resolve)); };
const bytes = value => new TextEncoder().encode(JSON.stringify(value));
const profile = id => ({ id, name: id === 1 ? 'Ada & Co' : 'Grace <Labs>' });
const orders = id => ({ id, count: 1, amount0: id === 1 ? 4000 : 4500 });
const quote = id => ({ id, subtotal: id === 1 ? 4000 : 4500, fee: 100 });
function fixture() {
  const calls = [];
  const nodes = new Map(Object.entries({ '#graph-pending': 'Up to date', '#graph-error': '', '#graph-name': 'Ada & Co', '#graph-id': '1', '#graph-subtotal': '4000', '#graph-fee': '100', '#graph-grand': '4100', '#graph-view': '', '#probe-view': '', '#graph-probe': 'Background value: 9' }).map(([key, text]) => [key, { textContent: text, removed: false, remove() { this.removed = true; } }]));
  return { calls, nodes, document: { querySelector(selector) { assert(nodes.has(selector), selector); return nodes.get(selector); } },
    fetch(url, options) { return new Promise(resolve => calls.push({ url, options, resolve, done: false })); },
    async finish(call, payload, status = 200) {
      assert(call, 'missing operation'); call.done = true;
      call.resolve(new Response(typeof payload === 'string' ? payload : JSON.stringify(payload), { status })); await flush();
    },
    async drain() { for (const call of calls.filter(c => !c.done)) { call.done = true; call.resolve(new Response('{}')); } await flush(); },
  };
}
function executable(name, type) {
  if (process.env[`PROTOTYPE_${name.toUpperCase()}_EXECUTABLE`]) return process.env[`PROTOTYPE_${name.toUpperCase()}_EXECUTABLE`];
  if (existsSync(type.executablePath())) return type.executablePath();
  const cache = path.join(os.homedir(), '.cache/ms-playwright');
  for (const dir of readdirSync(cache).filter(d => d.startsWith(name === 'chromium' ? 'chromium_headless_shell-' : 'firefox-')).sort((a,b) => b.localeCompare(a, undefined, { numeric: true }))) {
    const file = path.join(cache, dir, name === 'chromium' ? 'chrome-headless-shell-linux64/chrome-headless-shell' : 'firefox/firefox');
    if (existsSync(file)) return file;
  }
}
const server = spawn(binary, [String(ports.graph)], { cwd: root, stdio: ['ignore', 'pipe', 'pipe'] });
let log = '';
server.stdout.on('data', data => { log += data; }); server.stderr.on('data', data => { log += data; });
try {
  let ready = false;
  for (let i = 0; i < 100; i++) {
    if (server.exitCode !== null) throw Error(log);
    try { ready = (await fetch(`${origin}/health`)).ok; } catch {}
    if (ready) break;
    await new Promise(resolve => setTimeout(resolve, 30));
  }
  assert(ready, log);
  const start = performance.now();
  const response = await fetch(`${origin}/graph-customers`);
  const html = await response.text();
  assert.equal(response.status, 200, html);
  const elapsed = performance.now() - start;
  assert(elapsed < 900, elapsed);
  assert(html.includes('id="graph-grand">4100') && html.includes('Background value: 9'));
  const image = Buffer.from(html.match(/id="graph-state"[^>]*>([^<]+)</)[1], 'base64');
  assert.equal(image.length, 136);
  check('native DAG loads independent scopes and async-after-derived work', { elapsedMs: elapsed, snapshotBytes: image.length });
  const isolation = await fetch(`${origin}/graph-scope-dispose`);
  assert.equal(isolation.status, 200);
  assert.deepEqual(await isolation.json(), { probe: 9, main_active: false });
  check('native scope disposal leaves sibling HTTP work alive');

  const f = fixture();
  const app = await createGraph(module, image, f);
  assert(app.accepted); assert.equal(app.metrics.writes, 0); assert.equal(f.calls.length, 0);
  assert.equal(app.exports.grand_total(), 4100n);
  check('completed native graph boundary resumes without evaluation, fetches or DOM writes');
  for (const [name, offset, value] of [['version', 4, 2], ['subtotal consistency', 92, 5], ['grand-total consistency', 120, 0]]) {
    const bad = Buffer.from(image); bad.writeUInt32LE(value, offset);
    const rejected = await createGraph(module, bad, fixture());
    assert.equal(rejected.accepted, false);
    check(`snapshot rejects ${name}`);
  }

  app.exports.select(2);
  assert.equal(f.calls.length, 2);
  const p = f.calls[0], o = f.calls[1];
  await f.finish(o, orders(2));
  assert.equal(f.calls.length, 3);
  assert.equal(f.calls[2].url, '/graph-api/quote/2/4500');
  assert.equal(app.exports.node_state(2), 2); // subtotal READY
  assert.equal(app.exports.node_state(3), 1); // quote RUNNING
  assert.equal(app.exports.committed_customer(), 1);
  check('orders drive subtotal and quote before unrelated profile completes');
  await f.finish(f.calls[2], quote(2));
  assert.equal(app.exports.node_state(4), 2); // grand READY
  assert.equal(app.exports.pending(), 1);
  assert.equal(app.exports.grand_total(), 4100n);
  await f.finish(p, profile(2));
  assert.equal(app.exports.pending(), 0);
  assert.equal(app.exports.committed_customer(), 2);
  assert.equal(app.exports.grand_total(), 4600n);
  check('boundary waits for all branches and publishes one coherent new view');

  const count = f.calls.length;
  app.exports.select(3);
  await f.finish(f.calls[count + 1], 'orders failed', 500);
  assert.equal(app.exports.node_state(2), 4);
  assert.equal(app.exports.node_state(3), 4);
  assert.equal(f.calls.length, count + 2);
  await f.finish(f.calls[count], profile(3));
  assert.equal(app.exports.pending(), 0);
  assert.equal(app.exports.error(), 500);
  assert.equal(app.exports.grand_total(), 4600n);
  check('upstream failure skips dependent async work and retains previous boundary');

  app.exports.refresh();
  const retry = f.calls.slice(-2);
  await f.finish(retry[0], profile(3)); await f.finish(retry[1], orders(3));
  await f.finish(f.calls.at(-1), quote(3));
  assert.equal(app.exports.error(), 0);
  assert.equal(app.exports.committed_customer(), 3);
  check('a fresh generation heals a failed dependency chain');

  app.exports.select(1);
  const old = f.calls.slice(-2), oldEpoch = app.exports.epoch();
  await f.finish(old[1], orders(1));
  const oldQuote = f.calls.at(-1);
  app.exports.select(2);
  const current = f.calls.slice(-2);
  assert(old[0].options.signal.aborted && oldQuote.options.signal.aborted);
  await f.finish(current[0], profile(2)); await f.finish(current[1], orders(2));
  await f.finish(f.calls.at(-1), quote(2));
  const writes = app.metrics.writes;
  await f.finish(oldQuote, quote(1)); await f.finish(old[0], profile(1));
  app.deliver(1, oldEpoch, 3, 200, bytes(quote(1)));
  app.deliver(1, app.exports.epoch(), 2, 200, bytes(quote(2))); // sync node cannot accept I/O
  app.deliver(9, app.exports.epoch(), 3, 200, bytes(quote(2)));
  assert.equal(app.metrics.writes, writes);
  assert.equal(app.exports.committed_customer(), 2);
  check('supersession invalidates downstream tasks and ignores stale/wrong-scope/sync-node completions');

  app.exports.refresh();
  const invalid = f.calls.slice(-2);
  await f.finish(invalid[0], profile(2)); await f.finish(invalid[1], orders(2));
  await f.finish(f.calls.at(-1), { id: 2, subtotal: 4000, fee: 100 });
  assert.equal(app.exports.error(), 422);
  assert.equal(app.exports.grand_total(), 4600n);
  check('dependent decoder validates the exact upstream subtotal');

  app.exports.refresh();
  const main = f.calls.slice(-2);
  app.exports.start_probe();
  const probe = f.calls.at(-1);
  assert(main.every(c => !c.options.signal.aborted));
  app.exports.refresh();
  assert(!probe.options.signal.aborted);
  assert(main.every(c => c.options.signal.aborted));
  app.exports.dispose_main();
  assert(!probe.options.signal.aborted);
  await f.finish(probe, '9');
  assert.equal(app.exports.probe_pending(), 0);
  assert.equal(f.nodes.get('#graph-probe').textContent, 'Background value: 9');
  await f.drain();
  assert.equal(app.pending(), 0);
  assert.equal(app.exports.select(1), 0);
  assert(f.nodes.get('#graph-view').removed);
  check('refresh and disposal cancel only their own scope, including ignored aborts');

  const inverse = fixture();
  const other = await createGraph(module, image, inverse);
  other.exports.select(2); other.exports.start_probe();
  const main2 = inverse.calls.slice(0, 2), probe2 = inverse.calls.at(-1);
  other.exports.dispose_probe();
  assert(main2.every(c => !c.options.signal.aborted) && probe2.options.signal.aborted);
  await inverse.finish(main2[0], profile(2)); await inverse.finish(main2[1], orders(2));
  await inverse.finish(inverse.calls.at(-1), quote(2));
  await inverse.finish(probe2, '9');
  assert.equal(other.exports.grand_total(), 4600n);
  check('disposing the sibling resource also leaves the primary graph intact');
  const warm = other.memory.buffer.byteLength;
  for (let i = 0; i < 16; i++) {
    other.exports.refresh(); const calls = inverse.calls.slice(-2);
    await inverse.finish(calls[1], orders(2)); await inverse.finish(calls[0], profile(2));
    await inverse.finish(inverse.calls.at(-1), quote(2));
  }
  assert.equal(other.memory.buffer.byteLength, warm);
  assert.deepEqual(other.metrics.errors, []);
  other.dispose();
  check('repeated graph waves reuse warmed Wasm memory', { bytes: warm });

  for (const [name, type] of [['chromium', chromium], ['firefox', firefox]]) {
    const browser = await type.launch({ headless: true, executablePath: executable(name, type) });
    results.engines.push({ name, version: browser.version() });
    try {
      const noJs = await browser.newContext({ javaScriptEnabled: false });
      const plain = await noJs.newPage(); await plain.goto(`${origin}/graph-customers`);
      assert.equal(await plain.locator('#graph-grand').textContent(), '4100'); await noJs.close();
      check(`${name}: complete graph SSR works without JavaScript`);
      const page = await browser.newPage({ viewport: { width: 1100, height: 1100 } });
      const errors = []; page.on('pageerror', error => errors.push(error.message));
      let activate; const gate = new Promise(resolve => { activate = resolve; });
      await page.route('**/graph-bridge.js', async route => { await gate; await route.continue(); });
      await page.goto(`${origin}/graph-customers`, { waitUntil: 'commit' });
      await page.waitForFunction(() => document.getElementById('graph-state'));
      await page.locator('#graph-note').fill('Before activation'); await page.locator('#graph-note').focus();
      await page.evaluate(() => {
        const view = document.getElementById('graph-view');
        globalThis.beforeGraph = { view, html: view.outerHTML, mutations: [] };
        new MutationObserver(records => beforeGraph.mutations.push(...records)).observe(view, { subtree: true, childList: true, attributes: true, characterData: true });
      });
      activate(); await page.waitForFunction(() => globalThis.gooseGraph || globalThis.gooseGraphError);
      const restored = await page.evaluate(() => ({ accepted: gooseGraph.accepted, writes: gooseGraph.metrics.writes, calls: gooseGraph.trace.length, same: beforeGraph.view === document.getElementById('graph-view') && beforeGraph.html === beforeGraph.view.outerHTML, mutations: beforeGraph.mutations.length, note: document.getElementById('graph-note').value, focus: document.activeElement.id }));
      assert.deepEqual(restored, { accepted: true, writes: 0, calls: 0, same: true, mutations: 0, note: 'Before activation', focus: 'graph-note' });
      check(`${name}: graph resumption preserves DOM/input/focus without re-evaluation`);
      let releaseProfile; const profileGate = new Promise(resolve => { releaseProfile = resolve; });
      await page.route('**/customer-api/profile/2', async route => { await profileGate; await route.continue(); });
      await page.selectOption('#graph-selection', '2');
      await page.waitForFunction(() => gooseGraph.trace.some(t => t.scope === 1 && t.node === 3 && t.finished));
      assert.equal(await page.locator('#graph-grand').textContent(), '4100');
      assert(await page.evaluate(() => gooseGraph.exports.pending()));
      releaseProfile(); await page.waitForFunction(() => !gooseGraph.exports.pending());
      assert.equal(await page.locator('#graph-grand').textContent(), '4600');
      await page.unroute('**/customer-api/profile/2');
      check(`${name}: real dependent HTTP request runs before held sibling and commits coherently`);
      await page.selectOption('#graph-selection', '3');
      await page.waitForFunction(() => !gooseGraph.exports.pending() && gooseGraph.exports.error() === 500);
      assert.equal(await page.locator('#graph-grand').textContent(), '4600');
      assert(!((await page.evaluate(() => gooseGraph.trace)).some(t => t.url.startsWith('/graph-api/quote/3/'))));
      await page.selectOption('#graph-selection', '2'); await page.waitForFunction(() => !gooseGraph.exports.pending() && gooseGraph.exports.error() === 0);
      check(`${name}: failed dependencies skip quote requests and subsequent selection heals`);
      if (name === 'chromium') await page.screenshot({ path: path.join(root, 'results/async-graph.png'), fullPage: true });
      await page.selectOption('#graph-selection', '1'); await page.click('#graph-probe-start');
      await page.click('#graph-remove');
      await page.waitForFunction(() => !gooseGraph.exports.probe_pending() && gooseGraph.pending() === 0);
      assert.equal(await page.locator('#graph-view').count(), 0);
      const probeTrace = await page.evaluate(() => gooseGraph.trace.filter(t => t.scope === 2));
      assert.equal(probeTrace.at(-1).status, 200); assert(!probeTrace.at(-1).error);
      assert.deepEqual(errors, []); assert.deepEqual(await page.evaluate(() => gooseGraph.metrics.errors), []);
      check(`${name}: removing one component preserves the other resource's real request`);
      await page.close();
    } finally { await browser.close(); }
  }
  for (let i = 0; i < 80; i++) {
    results.finalStats = await (await fetch(`${origin}/stats`)).json();
    if (results.finalStats.active_ops === 0) break;
    await new Promise(resolve => setTimeout(resolve, 30));
  }
  assert.equal(results.finalStats.active_ops, 0);
  check('native scoped graph operations drain after requests and browser disposal');
} finally {
  if (server.exitCode === null) { server.kill('SIGTERM'); await once(server, 'exit'); }
  assert.equal(server.exitCode, 0, log);
  assert.doesNotMatch(log, /AddressSanitizer|LeakSanitizer|UndefinedBehaviorSanitizer|runtime error:/, log);
}
writeFileSync(path.join(root, binary.endsWith('-asan') ? 'results/graph-sanitizer-checks.json' : 'results/graph-checks.json'), JSON.stringify(results, null, 2) + '\n');
console.log(`${results.checks.length} graph checks passed.`);

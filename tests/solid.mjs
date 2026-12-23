import {ports} from './ports.mjs';
import assert from 'node:assert/strict';
import { spawn, execFileSync } from 'node:child_process';
import { once } from 'node:events';
import { readFileSync, writeFileSync, readdirSync, existsSync } from 'node:fs';
import { fileURLToPath } from 'node:url';
import { createHash } from 'node:crypto';
import { gzipSync } from 'node:zlib';
import path from 'node:path';
import os from 'node:os';
import { chromium, firefox } from 'playwright';
import { createSolid } from '../packages/browser/solid-bridge.js';
import { framePayload } from './frame_capture.mjs';

const root = fileURLToPath(new URL('../', import.meta.url));
const binary = process.argv[2] ? path.resolve(process.argv[2]) : path.join(root, 'build/reactor');
const origin = `http://127.0.0.1:${ports.solid}`;
const manifest = JSON.parse(readFileSync(path.join(root, 'build/solid_app/manifest.json')));
const wasm = readFileSync(path.join(root, 'build/public/solid.wasm'));
const module = new WebAssembly.Module(wasm);
const results = { checks: [], engines: [], wasmBytes: wasm.length, gzipBytes: gzipSync(wasm).length };
const hash = data => createHash('sha256').update(data).digest('hex');
results.wasmSha256 = hash(wasm);
results.sourcesSha256 = Object.fromEntries(['examples/reactivity/Counter.gsx', 'packages/compiler/gsxc.goose', 'packages/compiler/common.goose', 'packages/compiler/parser.goose', 'packages/compiler/lower.goose', 'packages/compiler/emit.goose', 'packages/compiler/sha256.goose', 'packages/browser/solid-bridge.js', 'build/solid_app/solid_model.goose'].map(name => [name, hash(readFileSync(path.join(root, name)))]));
const check = (name, evidence = {}) => { console.log(`PASS ${name}`); results.checks.push({ name, ...evidence }); };
const values = app => manifest.fields.map(field => Number(app.exports.read(field.id)));
const native = events => JSON.parse(execFileSync(path.join(root, 'build/solid-fixture'), events.map(String), { cwd: root, encoding: 'utf8' })).slice(0, manifest.fields.length);
function mockDom() {
  const targets = new Map();
  return { targets, querySelector(selector) {
    if (!targets.has(selector)) targets.set(selector, { textContent: '', attributes: new Map(), removed: false,
      getAttribute(name) { return this.attributes.get(name) ?? null; }, setAttribute(name, value) { this.attributes.set(name, value); }, removeAttribute(name) { this.attributes.delete(name); },
      remove() { this.removed = true; } });
    return targets.get(selector);
  } };
}
function executable(name, type) {
  const explicit = process.env[`PROTOTYPE_${name.toUpperCase()}_EXECUTABLE`];
  if (explicit) return explicit;
  if (existsSync(type.executablePath())) return type.executablePath();
  const cache = path.join(os.homedir(), '.cache/ms-playwright');
  for (const dir of readdirSync(cache).filter(d => d.startsWith(name === 'chromium' ? 'chromium_headless_shell-' : 'firefox-')).sort((a,b) => b.localeCompare(a, undefined, { numeric: true }))) {
    const file = path.join(cache, dir, name === 'chromium' ? 'chrome-headless-shell-linux64/chrome-headless-shell' : 'firefox/firefox');
    if (existsSync(file)) return file;
  }
}

// A separately named program checks lowering is not a counter-specific template.
const variant = path.join(root, 'build/solid-variant');
const alternate = await createSolid(new WebAssembly.Module(readFileSync(path.join(variant, 'app.wasm'))), readFileSync(path.join(variant, 'state.bin')), { document: mockDom() });
assert(alternate.accepted); alternate.exports.event(0); alternate.exports.flush();
const expected = JSON.parse(readFileSync(path.join(variant, 'expected.json')));
assert.deepEqual([0,1,2].map(i => Number(alternate.exports.read(i))), expected);
check('independent GSX program has identical native/Wasm committed-read and conditional semantics', { values: expected });

const minimal = path.join(root, 'build/solid-minimal');
const minimalApp = await createSolid(new WebAssembly.Module(readFileSync(path.join(minimal, 'app.wasm'))), readFileSync(path.join(minimal, 'state.bin')), { document: mockDom() });
assert(minimalApp.accepted);
assert.deepEqual([0, 1].map(i => Number(minimalApp.exports.read(i))), [2, 4]);
minimalApp.exports.event(0); minimalApp.exports.flush();
assert.deepEqual([0, 1].map(i => Number(minimalApp.exports.read(i))), JSON.parse(readFileSync(path.join(minimal, 'expected.json'))));
assert.equal(minimalApp.metrics.textWrites.length, 2);
check('the exact proposed bare-read component updates count and derived text in Wasm');

const server = spawn(binary, [String(ports.solid)], { cwd: root, stdio: ['ignore', 'pipe', 'pipe'] });
let log = ''; server.stdout.on('data', data => { log += data; }); server.stderr.on('data', data => { log += data; });
try {
  let ready = false;
  for (let i = 0; i < 100; i++) {
    if (server.exitCode !== null) throw Error(log);
    try { ready = (await fetch(`${origin}/health`)).ok; } catch {}
    if (ready) break;
    await new Promise(resolve => setTimeout(resolve, 30));
  }
  assert(ready, log);
  const response = await fetch(`${origin}/solid`);
  assert.equal(response.status, 200);
  const html = await response.text();
  const image = Buffer.from(html.match(/id="solid-state"[^>]*>([^<]+)</)[1], 'base64');
  assert.equal(framePayload(image).length, 104);
  const app = await createSolid(module, image, { document: mockDom() });
  assert(app.accepted); assert.equal(app.metrics.textWrites.length, 0);
  assert.deepEqual(values(app), native([]));
  check('generated native HTML/state resumes in Wasm without initial writes', { snapshotBytes: image.length });
  for (const [name, mutate] of [
    ['truncated', b => b.subarray(0, -1)],
    ['schema', b => { framePayload(b)[8] ^= 1; return b; }],
    ['version', b => { framePayload(b).writeUInt32LE(9, 4); return b; }],
    ['inactive', b => { framePayload(b).writeBigInt64LE(0n, 16); return b; }],
  ]) {
    const bad = await createSolid(module, mutate(Buffer.from(image)), { document: mockDom() });
    assert.equal(bad.accepted, false); assert.equal(bad.exports.event(0), 0n);
    check(`reject incompatible generated snapshot: ${name}`);
  }
  const sequence = [0, 2, 0, 3, 5, 7, 5];
  const visited = [];
  for (const id of sequence) {
    app.exports.event(id); app.exports.flush(); visited.push(id);
    assert.deepEqual(values(app), native(visited));
  }
check('signal assignments, chained memos and multiple instances agree across targets');
  const writes = app.metrics.textWrites.length + app.metrics.attributeWrites.length;
  assert.equal(app.exports.event(4), 0n);
  assert.equal(app.exports.event(999), 0n);
  assert.equal(app.metrics.textWrites.length + app.metrics.attributeWrites.length, writes);
  check('equal signal writes and unknown event IDs produce no updates');
  const warm = app.memory.buffer.byteLength;
  for (let i = 0; i < 100; i++) { app.exports.event(0); app.exports.flush(); app.exports.event(3); app.exports.flush(); }
  assert.equal(app.memory.buffer.byteLength, warm);
  app.dispose(); assert.equal(app.exports.event(0), 0n);
  check('generated event temporaries reuse memory and disposal disables mutations');

  for (const [name, type] of [['chromium', chromium], ['firefox', firefox]]) {
    const browser = await type.launch({ headless: true, executablePath: executable(name, type) });
    results.engines.push({ name, version: browser.version() });
    try {
      const noJs = await browser.newContext({ javaScriptEnabled: false });
      const plain = await noJs.newPage(); await plain.goto(`${origin}/solid`);
      assert.equal(await plain.locator('section:has(> h2)').count(), 2);
      assert((await plain.locator('section:has(> h2)').first().textContent()).includes('Doubled: 4'));
      assert((await plain.locator('section:has(> h2)').last().textContent()).includes('Doubled: 20'));
      await noJs.close(); check(`${name}: generated components render complete native HTML without JavaScript`);
      const page = await browser.newPage({ viewport: { width: 1150, height: 1100 } });
      const errors = []; page.on('pageerror', error => errors.push(error.message));
      let release; const gate = new Promise(resolve => { release = resolve; });
      await page.route('**/solid-bridge.js', async route => { await gate; await route.continue(); });
      await page.goto(`${origin}/solid`, { waitUntil: 'commit' });
      await page.waitForFunction(() => document.getElementById('solid-state'));
      await page.locator('#solid-note').fill('Typed before compiler output loaded'); await page.locator('#solid-note').focus();
      await page.evaluate(() => {
        const view = document.getElementById('solid-view');
        globalThis.beforeSolid = { view, html: view.outerHTML, mutations: [], cards: [...document.querySelectorAll('section:has(> h2)')] };
        new MutationObserver(records => beforeSolid.mutations.push(...records)).observe(view, { subtree: true, childList: true, characterData: true, attributes: true });
      });
      release(); await page.waitForFunction(() => globalThis.gooseSolid || globalThis.gooseSolidError);
      const activation = await page.evaluate(() => ({ same: beforeSolid.view === document.getElementById('solid-view') && beforeSolid.html === beforeSolid.view.outerHTML,
        writes: gooseSolid.metrics.textWrites.length + gooseSolid.metrics.attributeWrites.length, mutations: beforeSolid.mutations.length, copies: gooseSolid.metrics.copies,
        note: document.getElementById('solid-note').value, focus: document.activeElement.id }));
      assert.deepEqual(activation, { same: true, writes: 0, mutations: 0, copies: 1, note: 'Typed before compiler output loaded', focus: 'solid-note' });
      check(`${name}: generated bindings resume without rendering or losing input/focus`);
      const first = page.locator('section:has(> h2)').first(), second = page.locator('section:has(> h2)').last();
      const secondHtml = await second.innerHTML();
      await first.getByRole('button', { name: 'Increment', exact: true }).click();
      assert((await first.textContent()).includes('Count: 3'));
      assert((await first.textContent()).includes('Doubled: 6'));
      assert((await first.textContent()).includes('Score: 7'));
      assert.equal(await second.innerHTML(), secondHtml);
      assert(await page.evaluate(() => beforeSolid.cards.every((node,i) => node === document.querySelectorAll('section:has(> h2)')[i])));
      check(`${name}: compiler-generated events update chained memos without touching sibling instance`);
      const beforeNoop = await page.evaluate(() => gooseSolid.metrics.textWrites.length);
      await first.getByRole('button', { name: 'Same value', exact: true }).click();
      assert.equal(await page.evaluate(() => gooseSolid.metrics.textWrites.length), beforeNoop);
      await first.getByRole('button', { name: 'Increase step', exact: true }).click();
      assert((await first.textContent()).includes('Score: 8'));
      assert((await first.textContent()).includes('Doubled: 6'));
      await first.getByRole('button', { name: 'Reset together', exact: true }).click();
      assert((await first.textContent()).includes('Count: 0'));
      assert((await first.textContent()).includes('Score: 1'));
      assert(await first.getByRole('button', { name: 'Decrement', exact: true }).isDisabled());
      check(`${name}: no-op writes, selective dependencies, batched DOM flush and boolean attributes work`);
      const turn = await page.evaluate(async () => {
        const app = gooseSolid, api = app.exports;
        const card = document.querySelector('section:has(> h2)');
        const html = card.innerHTML, scheduled = app.metrics.scheduledFlushes, flushed = app.metrics.microtaskFlushes;
        api.event(0); api.event(0);
        const before = { committed: Number(api.read(0)), latest: Number(api.read_latest(0)), sameDom: html === card.innerHTML };
        await Promise.resolve();
        return { before, after: Number(api.read(0)), scheduled: app.metrics.scheduledFlushes-scheduled,
          flushed: app.metrics.microtaskFlushes-flushed, updated: card.textContent.includes('Count: 2') };
      });
      assert.deepEqual(turn, { before: { committed: 0, latest: 2, sameDom: true }, after: 2, scheduled: 1, flushed: 1, updated: true });
      check(`${name}: same-turn dispatches retain committed DOM then share one real microtask flush`);
      if (name === 'chromium') await page.screenshot({ path: path.join(root, (process.env.GANDR_TEST_RESULTS_DIR||'results')+'/solid-components.png'), fullPage: true });
      await page.click('#solid-dispose'); assert.equal(await page.locator('#solid-view').count(), 0);
      assert.equal(await page.evaluate(() => gooseSolid.exports.event(0).toString()), '0');
      assert.deepEqual(errors, []);
      check(`${name}: generated app disposal removes bindings and disables events`);
    } finally { await browser.close(); }
  }
} finally {
  if (server.exitCode === null) { server.kill('SIGTERM'); await once(server, 'exit'); }
  assert.equal(server.exitCode, 0, log);
  assert.doesNotMatch(log, /AddressSanitizer|LeakSanitizer|UndefinedBehaviorSanitizer|runtime error:/, log);
}
writeFileSync(path.join(root, binary.endsWith('-asan') ? (process.env.GANDR_TEST_RESULTS_DIR||'results')+'/solid-sanitizer-checks.json' : (process.env.GANDR_TEST_RESULTS_DIR||'results')+'/solid-checks.json'), JSON.stringify(results, null, 2) + '\n');
console.log(`${results.checks.length} generated-component checks passed.`);

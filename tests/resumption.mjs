import {ports, testPort} from './ports.mjs';
import assert from 'node:assert/strict';
import { execFileSync, spawn } from 'node:child_process';
import { once } from 'node:events';
import { existsSync, mkdirSync, readFileSync, readdirSync, statSync, writeFileSync } from 'node:fs';
import os from 'node:os';
import path from 'node:path';
import { fileURLToPath } from 'node:url';
import { gzipSync } from 'node:zlib';
import { chromium, firefox } from 'playwright';
import { restoreGoose } from '../packages/browser/resume-bridge.js';

const root = fileURLToPath(new URL('../', import.meta.url));
const build = path.join(root, 'build');
const port = testPort(process.env.RESUME_TEST_PORT, ports.resumption);
const origin = `http://127.0.0.1:${port}`;
const results = { checks: [], engines: [], notes: [
  'Fixed transfer schema only: integers, 16 fixed record slots, and 64-byte UTF-8 label arrays.',
  'One JS-to-Wasm copy into final state, followed by Goose validation. Base64 decoding allocates a separate JS byte array.',
  'No claim of arbitrary native/Wasm layout compatibility or general component resumability.',
] };
const check = (name, details = {}) => { results.checks.push({ name, ...details }); console.log(`PASS ${name}`); };
const fixture = path.join(build, 'resume-native.bin');
execFileSync(path.join(build, 'resume-fixture'), ['write', fixture], { cwd: root });
const image = readFileSync(fixture);
const wasm = readFileSync(path.join(root, 'build/public/resume.wasm'));
const module = new WebAssembly.Module(wasm);
const noDom = { querySelector() { throw Error('Initial resumption must not touch the DOM'); }, createElement() { throw Error('Initial resumption must not build DOM'); } };
const app = await restoreGoose(module, image, { document: noDom });
assert(app.accepted);
assert.equal(Number(app.exports.snapshot_size()), image.length);
assert.equal(app.exports.current_count(), 41n);
assert.equal(app.exports.current_item_count(), 3n);
assert.equal(app.exports.item_id(1n), 102n);
assert.equal(app.exports.item_quantity(1n), 5n);
assert.equal(app.exports.client_seed_calls(), 0);
assert.equal(app.metrics.copies, 1);
assert.equal(app.metrics.domWrites, 0);
assert.deepEqual(Buffer.from(app.exportState()), image);
check('Native bytes become final Wasm state and export identically', { imageBytes: image.length, copies: app.metrics.copies, domWrites: 0, clientSeedCalls: 0 });

// These offsets are the version-1 schema contract. Native/Wasm decoding above
// and independent native verification below check actual compiler agreement.
const cases = {
  'truncated image': image.subarray(0, -1),
  'extended image': Buffer.concat([image, Buffer.from([0])]),
  'wrong magic': (() => { const b = Buffer.from(image); b.writeUInt32LE(0, 0); return b; })(),
  'unknown schema version': (() => { const b = Buffer.from(image); b.writeUInt32LE(99, 4); return b; })(),
  'item count outside capacity': (() => { const b = Buffer.from(image); b.writeUInt32LE(17, 16); return b; })(),
  'label length outside capacity': (() => { const b = Buffer.from(image); b.writeUInt32LE(65, 24 + 12); return b; })(),
  'duplicate item ID': (() => { const b = Buffer.from(image); b.writeUInt32LE(101, 24 + 80); return b; })(),
};
for (const [name, bytes] of Object.entries(cases)) {
  const bad = await restoreGoose(module, bytes, { document: noDom });
  assert.equal(bad.accepted, false, name);
  assert.equal(bad.metrics.domWrites, 0);
  check(`Reject ${name} before activation`);
}
const exact = Buffer.from(image);
exact.writeBigInt64LE(9007199254740993n, 8);
const big = await restoreGoose(module, exact, { document: { querySelector: () => ({ textContent: '' }) } });
assert(big.accepted);
assert.equal(big.exports.current_count(), 9007199254740993n);
assert.equal(big.exports.increment(), 9007199254740994n);
const largeFile = path.join(build, 'resume-large-integer.bin');
writeFileSync(largeFile, big.exportState());
const nativeLarge = execFileSync(path.join(build, 'resume-fixture'), ['verify', largeFile], { cwd: root, encoding: 'utf8' });
assert(nativeLarge.includes('"count":9007199254740994'));
check('64-bit state survives beyond JavaScript Number precision and round-trips natively');

function executable(name, type) {
  const explicit = process.env[`PROTOTYPE_${name.toUpperCase()}_EXECUTABLE`];
  if (explicit) return explicit;
  if (existsSync(type.executablePath())) return type.executablePath();
  const cache = path.join(os.homedir(), '.cache/ms-playwright');
  if (!existsSync(cache)) return undefined;
  const prefix = name === 'chromium' ? 'chromium_headless_shell-' : 'firefox-';
  for (const dir of readdirSync(cache).filter(d => d.startsWith(prefix)).sort((a, b) => b.localeCompare(a, undefined, { numeric: true }))) {
    const file = path.join(cache, dir, name === 'chromium' ? 'chrome-headless-shell-linux64/chrome-headless-shell' : 'firefox/firefox');
    if (existsSync(file)) return file;
  }
}
const server = spawn(path.join(build, 'server'), [String(port)], { cwd: root, stdio: ['ignore', 'pipe', 'pipe'] });
let log = '';
server.stdout.on('data', b => { log += b; });
server.stderr.on('data', b => { log += b; });
try {
  let ready = false;
  for (let i = 0; i < 80; i++) {
    if (server.exitCode !== null) throw Error(log);
    try { ready = (await fetch(`${origin}/health`)).ok; } catch {}
    if (ready) break;
    await new Promise(r => setTimeout(r, 50));
  }
  assert(ready, log);
  const binary = await fetch(`${origin}/resume/state.bin`);
  assert.equal(binary.headers.get('content-type'), 'application/octet-stream');
  const binaryApp = await restoreGoose(module, new Uint8Array(await binary.arrayBuffer()), { document: noDom });
  assert(binaryApp.accepted);
  check('Native HTTP endpoint serves a compatible raw binary image');

  for (const [name, type] of [['chromium', chromium], ['firefox', firefox]]) {
    const browser = await type.launch({ headless: true, executablePath: executable(name, type) });
    try {
      results.engines.push({ name, version: browser.version() });
      const staticContext = await browser.newContext({ javaScriptEnabled: false });
      const staticPage = await staticContext.newPage();
      await staticPage.goto(`${origin}/resume`);
      assert.equal(await staticPage.locator('#resume-count').textContent(), '41');
      assert.equal(await staticPage.locator('#resume-items li').count(), 3);
      assert.deepEqual(await staticPage.locator('#resume-items li span').allTextContents(), ['Coffee & tea', 'Café <special>', 'Goose 🪿']);
      check(`${name}: native HTML is complete with JavaScript disabled`);
      await staticContext.close();

      const page = await browser.newPage({ viewport: { width: 1200, height: 1000 } });
      const errors = [];
      page.on('pageerror', e => errors.push(e.message));
      let release;
      const gate = new Promise(resolve => { release = resolve; });
      await page.route('**/resume-bridge.js', async route => { await gate; await route.continue(); });
      await page.goto(`${origin}/resume`, { waitUntil: 'commit' });
      await page.waitForFunction(() => document.getElementById('goose-state')?.textContent.length > 0);
      await page.locator('#resume-note').fill('Typed before Wasm loaded');
      await page.locator('#resume-note').focus();
      await page.evaluate(() => {
        const root = document.getElementById('resume-view');
        globalThis.beforeResume = {
          root, html: root.outerHTML,
          counter: document.getElementById('resume-count'),
          counterText: document.getElementById('resume-count').firstChild,
          list: document.getElementById('resume-items'),
          items: [...document.querySelectorAll('#resume-items li')],
          initialImage: Uint8Array.from(atob(document.getElementById('goose-state').textContent.trim()), c => c.charCodeAt(0)),
          mutations: [], jsonParses: 0, treeWalks: 0,
        };
        new MutationObserver(records => beforeResume.mutations.push(...records)).observe(root, { subtree: true, childList: true, attributes: true, characterData: true });
        const parse = JSON.parse;
        JSON.parse = function (...args) { beforeResume.jsonParses++; return parse.apply(this, args); };
        const walk = document.createTreeWalker;
        document.createTreeWalker = function (...args) { beforeResume.treeWalks++; return walk.apply(this, args); };
      });
      release();
      await page.waitForFunction(() => globalThis.gooseResume || globalThis.gooseResumeError);
      const restored = await page.evaluate(() => {
        const before = beforeResume, app = gooseResume;
        const output = app.exportState();
        return {
          accepted: app.accepted, sameRoot: before.root === document.getElementById('resume-view'),
          sameCounter: before.counter === document.getElementById('resume-count'),
          sameTextNode: before.counterText === document.getElementById('resume-count').firstChild,
          sameList: before.list === document.getElementById('resume-items'),
          sameItems: before.items.every((node, i) => node === document.querySelectorAll('#resume-items li')[i]),
          sameHtml: before.html === document.getElementById('resume-view').outerHTML,
          mutations: before.mutations.length, jsonParses: before.jsonParses, treeWalks: before.treeWalks,
          sameBytes: output.length === before.initialImage.length && output.every((byte, i) => byte === before.initialImage[i]),
          clientSeedCalls: app.exports.client_seed_calls(), count: app.exports.current_count().toString(),
          typedValue: document.getElementById('resume-note').value,
          focusPreserved: document.activeElement.id === 'resume-note', metrics: app.metrics,
        };
      });
      for (const key of ['accepted', 'sameRoot', 'sameCounter', 'sameTextNode', 'sameList', 'sameItems', 'sameHtml', 'sameBytes', 'focusPreserved']) assert(restored[key], `${name}: ${key}`);
      for (const key of ['mutations', 'jsonParses', 'treeWalks', 'clientSeedCalls']) assert.equal(restored[key], 0, `${name}: ${key}`);
      assert.equal(restored.count, '41');
      assert.equal(restored.typedValue, 'Typed before Wasm loaded');
      assert.equal(restored.metrics.copies, 1);
      assert.equal(restored.metrics.domWrites, 0);
      check(`${name}: binary resumption preserves existing DOM and exact bytes`, restored);

      await page.locator('#resume-increment').click();
      assert.equal(await page.locator('#resume-count').textContent(), '42');
      await page.locator('#resume-add').click();
      assert.equal(await page.locator('#resume-items li').count(), 4);
      assert.equal(await page.locator('#resume-items li').last().textContent(), 'Added item 4 × 1');
      assert(await page.evaluate(() => beforeResume.items.every((node, i) => node === document.querySelectorAll('#resume-items li')[i])));
      check(`${name}: resumed counter and list mutate from server state`);

      const returned = new Uint8Array(await page.evaluate(() => Array.from(gooseResume.exportState())));
      const file = path.join(build, `resume-${name}-returned.bin`);
      writeFileSync(file, returned);
      const native = JSON.parse(execFileSync(path.join(build, 'resume-fixture'), ['verify', file], { cwd: root, encoding: 'utf8' }));
      assert.equal(native.count, 42);
      assert.equal(native.items, 4);
      check(`${name}: browser-mutated state is accepted by native Goose`, native);

      const capacity = await page.evaluate(() => {
        let added = 0;
        while (gooseResume.exports.add_item()) added++;
        return { added, count: Number(gooseResume.exports.current_item_count()), copies: gooseResume.metrics.copies };
      });
      assert.equal(capacity.count, 16);
      assert.equal(capacity.added, 12);
      assert.equal(capacity.copies, 1);
      check(`${name}: bounded list capacity is enforced without restoring again`);
      assert.deepEqual(errors, []);
      if (name === 'chromium') {
        mkdirSync(path.join(root, 'results'), { recursive: true });
        await page.screenshot({ path: path.join(root, 'results/resumption-desktop.png'), fullPage: true });
      }
    } finally { await browser.close(); }
  }
  results.snapshotBytes = image.length;
  results.embeddedBase64Characters = image.toString('base64').length;
  results.wasmBytes = wasm.length;
  results.wasmGzipBytes = gzipSync(wasm, { level: 9 }).length;
  results.bridgeBytes = statSync(path.join(root, 'packages/browser/resume-bridge.js')).size;
  results.node = process.version;
  writeFileSync(path.join(root, 'results/resumption-checks.json'), JSON.stringify(results, null, 2) + '\n');
  console.log(`${results.checks.length} resumption checks passed.`);
} finally {
  server.kill('SIGTERM');
  if (server.exitCode === null) await once(server, 'exit');
}

import {ports, testPort} from './ports.mjs';
import assert from 'node:assert/strict';
import { spawn, execFileSync } from 'node:child_process';
import { once } from 'node:events';
import { readFileSync, writeFileSync, mkdirSync, statSync, existsSync, readdirSync } from 'node:fs';
import os from 'node:os';
import { fileURLToPath } from 'node:url';
import path from 'node:path';
import { gzipSync } from 'node:zlib';
import { chromium, firefox } from 'playwright';
import { createBridge } from '../packages/browser/bridge.js';

const root = fileURLToPath(new URL('../', import.meta.url));
const port = testPort(process.env.PROTOTYPE_TEST_PORT, ports.browser);
const origin = `http://127.0.0.1:${port}`;
const results = { node: process.version, checks: [], engines: [], files: {} };
function browserExecutable(name, type) {
  const explicit = process.env[`PROTOTYPE_${name.toUpperCase()}_EXECUTABLE`];
  if (explicit) return explicit;
  if (existsSync(type.executablePath())) return type.executablePath();
  // Reuse host-installed test browsers when the npm package revision differs.
  // Report the actual engine version in the test evidence.
  const cache = path.join(os.homedir(), '.cache/ms-playwright');
  if (!existsSync(cache)) return undefined;
  const prefix = name === 'chromium' ? 'chromium_headless_shell-' : 'firefox-';
  const dirs = readdirSync(cache).filter(d => d.startsWith(prefix)).sort((a, b) => b.localeCompare(a, undefined, { numeric: true }));
  for (const dir of dirs) {
    const binary = path.join(cache, dir, name === 'chromium' ? 'chrome-headless-shell-linux64/chrome-headless-shell' : 'firefox/firefox');
    if (existsSync(binary)) return binary;
  }
}
const check = (name, detail = {}) => { results.checks.push({ name, ...detail }); console.log(`PASS ${name}`); };
const server = spawn(path.join(root, 'build/server'), [String(port)], { cwd: root, stdio: ['ignore', 'pipe', 'pipe'] });
let serverLog = '';
server.stdout.on('data', b => { serverLog += b; });
server.stderr.on('data', b => { serverLog += b; });
try {
  let ready = false;
  for (let attempt = 0; attempt < 80; attempt++) {
    if (server.exitCode !== null) throw Error(`Server exited: ${serverLog}`);
    try { ready = (await fetch(`${origin}/health`)).ok; } catch {}
    if (ready) break;
    await new Promise(resolve => setTimeout(resolve, 50));
  }
  assert(ready, serverLog);
  check('Native Goose server starts');
  const native = JSON.parse(execFileSync(path.join(root, 'build/native-join'), [String(port)], { cwd: root, encoding: 'utf8', timeout: 15000 }));
  assert.equal(native.total, 42);
  assert(native.source_start_gap_ms < 250, JSON.stringify(native));
  check('Native Goose requests overlap and join', native);

  // Use a fresh instance for a deliberate bounds abort; abort is not a resumable exception.
  const module = new WebAssembly.Module(readFileSync(path.join(root, 'build/public/app.wasm')));
  const fakeDocument = { querySelector: () => ({ textContent: '' }) };
  const probe = await createBridge(module, { document: fakeDocument });
  assert.equal(probe.exports.bounds_probe(2n), 30n);
  assert.throws(() => probe.exports.bounds_probe(3n), /bound|index/i);
  check('Out-of-bounds access fails explicitly');
  const capacity = await createBridge(module, { document: fakeDocument });
  assert.throws(() => capacity.exports.growth_probe(1000000n), /region|stack|overflow|capacity|memory/i);
  check('Data-region overflow fails explicitly at the configured memory budget');

  for (const [name, type] of [['chromium', chromium], ['firefox', firefox]]) {
    const executablePath = browserExecutable(name, type);
    const browser = await type.launch({ headless: true, ...(executablePath && { executablePath }) });
    try {
      results.engines.push({ name, version: browser.version() });
      const page = await browser.newPage({ viewport: { width: 1200, height: 900 } });
      const errors = [];
      page.on('pageerror', e => errors.push(e.message));
      await page.goto(origin);
      await page.waitForFunction(() => !!globalThis.goosePrototype);
      await page.getByRole('button', { name: 'Increment', exact: true }).click({ clickCount: 3 });
      assert.equal(await page.locator('#count').textContent(), '3');
      check(`${name}: state persists across DOM events`);

      const responses = [page.waitForResponse(r => r.url().includes('/api/a?mode=0')), page.waitForResponse(r => r.url().includes('/api/b?mode=0'))];
      await page.getByRole('button', { name: 'Load both sources', exact: true }).click();
      await page.waitForFunction(() => document.querySelector('#total').textContent === '42');
      const data = await Promise.all((await Promise.all(responses)).map(r => r.json()));
      const gapMs = Math.abs(data[0].entered_ns - data[1].entered_ns) / 1e6;
      assert(gapMs < 250, `Sources did not overlap: ${gapMs} ms`);
      const timing = await page.evaluate(() => {
        const [a, b] = goosePrototype.trace.slice(-2);
        return { elapsedMs: Number(document.querySelector('#elapsed').textContent),
          dispatchGapMs: Math.abs(a.started - b.started), overlap: Math.max(a.started, b.started) < Math.min(a.finished, b.finished) };
      });
      assert(timing.overlap);
      check(`${name}: real HTTP reads overlap and join in Wasm`, { ...timing, sourceStartGapMs: gapMs });

      const oldGeneration = await page.evaluate(() => goosePrototype.exports.current_generation());
      const ignored = await page.evaluate(() => {
        const p = goosePrototype;
        p.deliver(p.exports.current_generation() - 1, 0, 200, new TextEncoder().encode('{}'));
        p.deliver(p.exports.current_generation(), 0, 200, new TextEncoder().encode('{}'));
        return { ignored: Number(p.exports.ignored_completions()), total: Number(p.exports.joined_total()) };
      });
      assert.equal(ignored.ignored, 1);
      assert.equal(ignored.total, 42);
      check(`${name}: stale and duplicate completions do not change joined state`);

      await page.evaluate(() => { goosePrototype.exports.start(2); goosePrototype.exports.start(0); });
      await page.waitForFunction(() => document.querySelector('#total').textContent === '42');
      assert((await page.evaluate(() => goosePrototype.exports.current_generation())) > oldGeneration);
      check(`${name}: restarting cancels obsolete requests`);

      await page.evaluate(() => { goosePrototype.exports.start(0); goosePrototype.exports.cancel(); });
      await page.waitForFunction(() => goosePrototype.pending() === 0);
      assert.equal(await page.locator('#status').textContent(), 'Cancelled');
      assert.equal(await page.evaluate(() => goosePrototype.exports.completed_mask()), 0);
      check(`${name}: cancellation drains host operations`);

      for (const [mode, label, message] of [[1, 'HTTP failure', 'Request failed'], [3, 'malformed JSON', 'Invalid JSON'], [4, 'wrong schema', 'schema mismatch'], [5, 'oversized payload', '128 KiB']]) {
        await page.evaluate(m => goosePrototype.exports.start(m), mode);
        await page.waitForFunction(() => goosePrototype.exports.completed_mask() === 3);
        assert(await page.evaluate(() => goosePrototype.exports.has_error()));
        assert.equal(await page.locator('#total').textContent(), 'Unavailable');
        assert((await page.locator('#second').textContent()).includes(message));
        check(`${name}: ${label} is handled in Goose`);
      }

      await page.evaluate(() => goosePrototype.exports.start(2));
      await page.waitForFunction(() => document.querySelector('#total').textContent === '42');
      const retention = await page.evaluate(() => ({ retained: Number(goosePrototype.exports.retained_bytes()), received: Number(goosePrototype.exports.received_bytes()) }));
      assert(retention.retained > 64000);
      assert.equal(retention.retained, retention.received);
      check(`${name}: variable-size responses persist after callbacks`, retention);

      const memory = await page.evaluate(() => {
        const p = goosePrototype;
        p.exports.growth_probe(100000n);
        const warm = p.memory.buffer.byteLength;
        for (let i = 0; i < 20; i++) {
          if (p.exports.growth_probe(100000n) !== 100000n) throw Error('bad growth result');
        }
        return { warmBytes: warm, finalBytes: p.memory.buffer.byteLength };
      });
      assert.equal(memory.finalBytes, memory.warmBytes);
      check(`${name}: repeated growable temporaries reuse linear memory`, memory);

      // Warm the largest normal payload, then repeat complete real network cycles.
      const warmBytes = await page.evaluate(() => goosePrototype.memory.buffer.byteLength);
      for (let round = 0; round < 8; round++) {
        await page.evaluate(() => goosePrototype.exports.start(2));
        await page.waitForFunction(() => goosePrototype.exports.completed_mask() === 3);
        assert.equal(await page.evaluate(() => goosePrototype.exports.joined_total().toString()), '42');
      }
      const finalBytes = await page.evaluate(() => goosePrototype.memory.buffer.byteLength);
      assert.equal(finalBytes, warmBytes);
      check(`${name}: repeated network cycles reuse memory`, { rounds: 8, warmBytes, finalBytes });
      assert.deepEqual(errors, []);
      check(`${name}: no unhandled browser errors`);
      if (name === 'chromium') {
        mkdirSync(path.join(root, 'results'), { recursive: true });
        await page.screenshot({ path: path.join(root, 'results/prototype-desktop.png'), fullPage: true });
        await page.setViewportSize({ width: 390, height: 844 });
        await page.screenshot({ path: path.join(root, 'results/prototype-mobile.png'), fullPage: true });
      }
    } finally { await browser.close(); }
  }
  const scripts = ['bridge.js', 'vendor/runtime.js', 'vendor/memory.js', 'vendor/float.js', 'vendor/math.js'];
  for (const file of ['app.wasm', ...scripts]) {
    const data = readFileSync(path.join(root, 'build/public', file));
    results.files[file] = { bytes: statSync(path.join(root, 'build/public', file)).size, gzipBytes: gzipSync(data, { level: 9 }).length };
  }
  results.nativeServerBytes = statSync(path.join(root, 'build/server')).size;
  results.goosewVersion = execFileSync(path.join(root, '.tools/goose-to-wasm-v2026.6-10-linux-x64/bin/goosew'), ['--version'], { encoding: 'utf8' }).trim();
  writeFileSync(path.join(root, 'results/prototype-checks.json'), JSON.stringify(results, null, 2) + '\n');
  console.log(`${results.checks.length} checks passed. Results: results/prototype-checks.json`);
} finally {
  server.kill('SIGTERM');
  if (server.exitCode === null) await once(server, 'exit');
}

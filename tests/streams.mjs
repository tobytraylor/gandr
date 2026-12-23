import {ports} from './ports.mjs';
import assert from 'node:assert/strict';
import { spawn, execFileSync } from 'node:child_process';
import { once } from 'node:events';
import { readFileSync, writeFileSync, existsSync, readdirSync, mkdirSync } from 'node:fs';
import { fileURLToPath } from 'node:url';
import { createHash } from 'node:crypto';
import { gzipSync } from 'node:zlib';
import path from 'node:path';
import os from 'node:os';
import { chromium, firefox } from 'playwright';
import { createGooseImports } from '../packages/browser/vendor/runtime.js';
import { createMemoryAccess } from '../packages/browser/vendor/memory.js';
import { createStreamClock } from '../packages/browser/stream-clock.js';

const root = fileURLToPath(new URL('../', import.meta.url));
const results = { checks: [], engines: [] };
const check = (name, target = 'host') => { results.checks.push({ name, target }); console.log(`PASS ${target}: ${name}`); };
const native = execFileSync(path.join(root, 'build/streams-conformance'), { encoding: 'utf8' });
const nativeChecks = native.split('\n').filter(line => line.startsWith('PASS '));
for (const line of nativeChecks) check(line.slice(5), 'native');

const state = { memory: null, memory64: false, reserve: null };
let stdout = '';
const imports = createGooseImports(createMemoryAccess(state), {
  writeStdout: b => { stdout += new TextDecoder().decode(b); },
  writeStderr: b => { throw Error(new TextDecoder().decode(b)); },
});
const bytes = readFileSync(path.join(root, 'build/streams-conformance.wasm'));
const { instance } = await WebAssembly.instantiate(bytes, { goose: imports });
const api = instance.exports;
state.memory = api.memory; state.reserve = api['goose.reserve'];
api._start();
assert.equal(stdout, native);
for (const line of nativeChecks) check(line.slice(5), 'wasm');
check('native and Wasm execute identical operator conformance cases and output');
stdout = ''; assert.equal(Number(api.run()), nativeChecks.length);
const warm = api.memory.buffer.byteLength;
for (let i = 0; i < 10; i++) { stdout = ''; assert.equal(Number(api.run()), nativeChecks.length); }
assert.equal(api.memory.buffer.byteLength, warm);
check('repeated independent stream scopes reuse warmed Wasm memory');

if (process.argv.includes('--conformance-only')) {
  const output = path.join(root, 'build/streams');
  mkdirSync(output, {recursive: true});
  writeFileSync(path.join(output, 'conformance-report.json'), JSON.stringify({
    nativeChecks: nativeChecks.length,
    wasmChecks: nativeChecks.length,
    stdoutEqual: true,
    repeatedMemoryStable: true,
    wasmSha256: createHash('sha256').update(bytes).digest('hex'),
    sources: Object.fromEntries(['packages/runtime/streams/streams.goose', 'packages/runtime/streams/conformance.goose'].map(name => [name, createHash('sha256').update(readFileSync(path.join(root,name))).digest('hex')])),
    browserRun: false,
  }, null, 2)+'\n');
  process.exit(0);
}

// Exercise the host wakeup with stale callbacks, without wall-clock sleeps.
let time = 1000, due = 50n, advances = [], disposed = 0;
let sequence = 0;
const callbacks = new Map(), cancelled = [];
const clock = createStreamClock({ advance(t) { advances.push(t); if (t >= due) due = -1n; return true; },
  deadline() { return due; }, dispose() { disposed++; } }, {
  now: () => time,
  setTimer(fn, ms) { const id = ++sequence; callbacks.set(id, { fn, ms }); return id; },
  clearTimer(id) { cancelled.push(id); },
});
assert.equal(callbacks.get(1).ms, 50);
time += 10; clock.run(() => { due = 30n; });
assert.deepEqual(cancelled, [1]); assert.equal(callbacks.get(2).ms, 20);
const count = advances.length; callbacks.get(1).fn(); assert.equal(advances.length, count);
time += 20; callbacks.get(2).fn(); assert.equal(advances.at(-1), 30n);
check('single host wakeup rearms and ignores cancelled callbacks');
clock.dispose(); clock.dispose(); callbacks.get(2).fn(); assert.equal(disposed, 1);
assert.equal(clock.run(() => { throw Error('closed'); }), false);
check('host disposal is idempotent and prevents later callbacks');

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
const server = spawn(path.join(root, 'build/reactor'), [String(ports.streams)], { cwd: root, stdio: ['ignore','pipe','pipe'] });
let log = '';
server.stdout.on('data', b => { log += b; }); server.stderr.on('data', b => { log += b; });
try {
  let ready = false;
  for (let i = 0; i < 100; i++) {
    if (server.exitCode !== null) throw Error(log);
    try { ready = (await fetch(`http://127.0.0.1:${ports.streams}/health`)).ok; } catch {}
    if (ready) break;
    await new Promise(resolve => setTimeout(resolve, 30));
  }
  assert(ready, log);
  for (const [name, type] of [['chromium',chromium],['firefox',firefox]]) {
    const browser = await type.launch({ headless: true, executablePath: executable(name,type) });
    results.engines.push({ name, version: browser.version() });
    try {
      const page = await browser.newPage(); const errors = [];
      page.on('pageerror', e => errors.push(e.message));
      await page.goto(`http://127.0.0.1:${ports.streams}/streams`);
      await page.waitForFunction(() => globalThis.gooseStreams);
      await page.click('#send-a'); await page.click('#send-a'); await page.click('#send-b');
      const text = await page.locator('#events').textContent();
      assert(text.includes('latest: (2, 101)') && text.includes('zip: (1, 101)'));
      check('real browser sources demonstrate latest joins versus queued zip',name);
      await page.waitForFunction(() => document.getElementById('events').textContent.includes('debounce: 2'));
      await page.waitForFunction(() => document.getElementById('events').textContent.includes('sample: 2'));
      check('Goose debounce and interval sampling run on the real browser clock',name);
      await page.waitForFunction(() => {
        const text = document.getElementById('events').textContent;
        return text.includes('delay: 1') && text.includes('delay: 2');
      });
      check('Goose delay retains both browser events while debounce retains only the latest',name);
      await page.click('#burst-a'); await page.click('#send-a'); await page.click('#send-b');
      const overflow = await page.locator('#events').textContent();
      assert(overflow.includes('zip ERROR 3') && overflow.includes('latest: (6, 102)'));
      await page.click('#dispose');
      const frozen = await page.locator('#events').textContent();
      await page.waitForTimeout(350);
      assert.equal(await page.locator('#events').textContent(), frozen);
      assert.equal(await page.evaluate(() => gooseStreams.api.deadline()), -1n);
      assert.deepEqual(errors, []);
      check('bounded zip failure leaves siblings alive and disposal stops pending timers',name);
    } finally { await browser.close(); }
  }
} finally {
  if (server.exitCode === null) { const stopped = once(server,'exit'); server.kill('SIGTERM'); await stopped; }
}
results.wasmBytes = bytes.length;
const demo = readFileSync(path.join(root,'build/public/streams.wasm'));
results.demoWasmBytes = demo.length;
results.demoGzipBytes = gzipSync(demo).length;
results.sourceHashes = Object.fromEntries(['packages/runtime/streams/streams.goose','packages/runtime/streams/conformance.goose','packages/runtime/streams/demo.goose','packages/browser/stream-clock.js'].map(name => [name, createHash('sha256').update(readFileSync(path.join(root,name))).digest('hex')]));
const reportDirectory = path.resolve(root, process.env.GANDR_TEST_RESULTS_DIR || 'build');
if (reportDirectory === path.join(root, 'results') || reportDirectory.startsWith(path.join(root, 'results')+path.sep)) throw Error('Historical results/ are immutable; use build/ for fresh stream evidence.');
mkdirSync(reportDirectory, {recursive: true});
writeFileSync(path.join(reportDirectory,'streams-checks.json'), JSON.stringify(results,null,2)+'\n');
console.log(`${results.checks.length} stream checks passed.`);

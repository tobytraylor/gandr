import {ports} from './ports.mjs';
import assert from 'node:assert/strict';
import { spawn, execFileSync } from 'node:child_process';
import { once } from 'node:events';
import { readFileSync, writeFileSync, existsSync, readdirSync, mkdirSync } from 'node:fs';
import { fileURLToPath } from 'node:url';
import { createHash } from 'node:crypto';
import path from 'node:path';
import os from 'node:os';
import { chromium, firefox } from 'playwright';
import { createSolid } from '../packages/browser/solid-bridge.js';
import {framePayload} from './frame_capture.mjs';
import {profilePlan,writeProfileEvidence} from './profile_evidence.mjs';

const root = fileURLToPath(new URL('../', import.meta.url));
const argv=process.argv.slice(2),publication=argv.includes('--publication');
const positional=argv.filter(arg=>!arg.startsWith('--'));
const binary=positional[0]?path.resolve(positional[0]):path.join(root,'build/reactor');
const origin=process.env.GANDR_EXAMPLES_ORIGIN||`http://127.0.0.1:${ports.examples}`;
const output=path.join(root,'build/solid-examples-review');mkdirSync(output,{recursive:true});
const cases = [
  { slug: 'shipping', source: 'ShippingEstimate', initial: [1,12,5,17], events: [1,1,1,1], expected: [5,60,0,60], text: 'Free shipping' },
  { slug: 'cart', source: 'DerivedCart', initial: [1,0,20,20], events: [1,0], expected: [2,1,40,36], text: 'Discount applied' },
  { slug: 'props', source: 'ReactiveProps', initial: [1,12,10], events: [0], expected: [2,24,15], text: 'Line total: $24' },
];
const captures=new Map(publication?cases.map(c=>[c.slug,profilePlan(root,c.slug)]):[]);
const passed=new Map(cases.map(c=>[c.slug,new Set()]));
const results = { checks: [], engines: [], sourcesSha256: {}, fullSuiteRun:false, benchmarksRun:false };
const hash = data => createHash('sha256').update(data).digest('hex');
for (const name of ['packages/compiler/gsxc.goose', 'packages/compiler/common.goose', 'packages/compiler/parser.goose', 'packages/compiler/lower.goose', 'packages/compiler/emit.goose', 'packages/compiler/sha256.goose', 'packages/browser/solid-bridge.js', ...cases.map(c => `examples/reactivity/examples/${c.source}.gsx`)]) results.sourcesSha256[name] = hash(readFileSync(path.join(root, name)));
const check = (name, evidence = {}) => { results.checks.push({ name, ...evidence }); console.log(`PASS ${name}`); };
const mock = () => ({ querySelector() { return { textContent: '', setAttribute() {}, removeAttribute() {}, remove() {} }; } });
const native = (slug, events) => JSON.parse(execFileSync(path.join(root, 'build/solid_examples', slug, 'fixture'), events.map(String), { cwd: root, encoding: 'utf8' }));
const server = process.env.GANDR_EXAMPLES_ORIGIN?null:spawn(binary, [String(ports.examples)], { cwd: root, stdio: ['ignore', 'pipe', 'pipe'] });
let log = ''; if(server){server.stdout.on('data', b => { log += b; }); server.stderr.on('data', b => { log += b; });}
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
try {
  let ready = false;
  for (let i = 0; i < 100; i++) {
    if (server && server.exitCode !== null) throw Error(log);
    try { ready = (await fetch(`${origin}/health`)).ok; } catch {}
    if (ready) break;
    await new Promise(resolve => setTimeout(resolve, 30));
  }
  assert(ready, log);
  assert.equal((await fetch(`${origin}/solid/examples`)).status, 404);
  for (const c of cases) {
    const response = await fetch(`${origin}/solid/examples/${c.slug}`);
    assert.equal(response.status, 200);
    const html = await response.text();
    assert(html.includes(`/learn/examples/${c.slug}`), "preview links back to its Learn walkthrough");
    const image = Buffer.from(html.match(/id="solid-state"[^>]*>([^<]+)</)[1], 'base64');
    const wasm = readFileSync(path.join(root, `build/public/solid-${c.slug}.wasm`));
    assert.deepEqual(Buffer.from(await(await fetch(`${origin}/solid-${c.slug}.wasm`)).arrayBuffer()),wasm);
    passed.get(c.slug).add('served-model-match');
    const module = new WebAssembly.Module(wasm);
    const app = await createSolid(module, image, { document: mock() });
    assert(app.accepted); assert.equal(app.metrics.textWrites.length, 0);
    const values = () => c.initial.map((_, i) => Number(app.exports.read(i)));
    assert.deepEqual(values(), c.initial); assert.deepEqual(native(c.slug, []), c.initial);
    const visited = [];
    for (const event of c.events) {
      app.exports.event(event); app.exports.flush(); visited.push(event);
      assert.deepEqual(values(), native(c.slug, visited));
    }
    assert.deepEqual(values(), c.expected);
    check(`${c.slug}: translated example matches native/Wasm initial and updated values`, { initial: c.initial, final: c.expected, wasmBytes: wasm.length, snapshotBytes: image.length });
    passed.get(c.slug).add('native-wasm-parity');passed.get(c.slug).add('completed-resumption');
    if (!publication && c.slug === 'cart') {
      const bad = Buffer.from(image); framePayload(bad).writeBigInt64LE(2n, 32);
      assert.equal((await createSolid(module, bad, { document: mock() })).accepted, false);
      check('boolean snapshot fields reject noncanonical values');
    }
  }
  if(!publication){
  const escaped = path.join(root, 'build/solid-escaped');
  const escapedApp = await createSolid(new WebAssembly.Module(readFileSync(path.join(escaped, 'app.wasm'))), readFileSync(path.join(escaped, 'state.bin')), { document: mock() });
  assert(escapedApp.accepted); escapedApp.exports.event(0); escapedApp.exports.flush();
  assert.equal(escapedApp.exports.read(0), 0n);
  assert(escapedApp.metrics.textWrites.some(w => w.text === 'Off'));
  assert(escapedApp.metrics.attributeWrites.some(w => w.value === 'Off'));
  check('conditional strings update both text and attributes after boolean writes');
  }

  for (const [name, type] of [['chromium', chromium], ['firefox', firefox]]) {
    const browser = await type.launch({ headless: true, executablePath: executable(name, type) });
    results.engines.push({ name, version: browser.version() });
    try {
      for (const c of cases) {
        const context = await browser.newContext({ javaScriptEnabled: false });
        const plain = await context.newPage(); await plain.goto(`${origin}/solid/examples/${c.slug}`);
        assert((await plain.locator('#solid-view').textContent()).trim().length > 20);
        await context.close();
        const page = await browser.newPage({ viewport: { width: 1100, height: 1000 } });
        const errors = []; page.on('pageerror', e => errors.push(e.message));
        await page.goto(`${origin}/solid/examples/${c.slug}`);
        await page.waitForFunction(() => globalThis.gooseSolid || globalThis.gooseSolidError);
        assert(await page.evaluate(() => gooseSolid.accepted));
        assert.equal(await page.evaluate(() => gooseSolid.metrics.textWrites.length), 0);
        await page.evaluate(() => { globalThis.originalExample = document.querySelector('#solid-view section'); });
        for (const event of c.events) await page.locator(`[data-gs-click="${event}"]`).click();
        const actual = await page.evaluate(n => Array.from({ length: n }, (_, i) => Number(gooseSolid.exports.read(i))), c.initial.length);
        assert.deepEqual(actual, c.expected);
        assert((await page.locator('#solid-view').textContent()).includes(c.text));
        assert(await page.evaluate(() => originalExample === document.querySelector('#solid-view section')));
        assert.deepEqual(errors, []);
        check(`${name}/${c.slug}: SSR, resumption and translated interactions work without remounting`);
        if (c.slug === 'props') {
          const text = await page.locator('#solid-view').textContent();
          assert(text.includes('Line total: $24') && text.includes('Line total: $15'));
          check(`${name}: props stay live through two component boundaries and expression props`);
        }
        if (c.slug === 'shipping') {
          await page.getByRole('button', { name: 'Less', exact: true }).click();
          assert((await page.locator('#solid-view').textContent()).includes('Add more for free shipping'));
          assert.equal(await page.evaluate(() => gooseSolid.exports.read(3).toString()), '53');
          check(`${name}: conditional shipping text and memo chain recover across the threshold`);
        }
        if (name === 'chromium') await page.screenshot({ path: path.join(output, `solid-example-${c.slug}.png`), fullPage: true });
        await page.click('#solid-dispose'); assert.equal(await page.locator('#solid-view').count(), 0);
        passed.get(c.slug).add(name+'-teaching-controls');
        if(publication){
          await page.goto(`${origin}/examples/${c.slug}`);await page.waitForFunction(()=>globalThis.gooseSolid?.accepted===true);
          assert.equal(await page.locator('.example-code-panel pre code').textContent(),readFileSync(path.join(root,`examples/reactivity/examples/${c.source}.gsx`),'utf8'));
          passed.get(c.slug).add('source-publication');check(`${name}/${c.slug}: displayed Source exactly matches the compiled authoring file`);
        }
        await page.close();
      }
    } finally { await browser.close(); }
  }
} finally {
  if(server){if (server.exitCode === null) { server.kill('SIGTERM'); await once(server, 'exit'); }
  assert.equal(server.exitCode, 0, log);}
  assert.doesNotMatch(log, /AddressSanitizer|LeakSanitizer|UndefinedBehaviorSanitizer|runtime error:/, log);
}
if(publication)for(const c of cases)writeProfileEvidence(root,captures.get(c.slug),[...passed.get(c.slug)],[`build/solid_examples/${c.slug}/fixture.goose`,`build/solid_examples/${c.slug}/fixture`]);
writeFileSync(path.join(output, binary.endsWith('-asan') ? 'sanitizer-checks.json' : 'checks.json'), JSON.stringify(results, null, 2) + '\n');
console.log(`${results.checks.length} Solid-to-GSX example checks passed.`);

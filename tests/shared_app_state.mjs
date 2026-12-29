import assert from 'node:assert/strict';
import { readFileSync } from 'node:fs';
import path from 'node:path';
import { fileURLToPath } from 'node:url';
import { createRequire } from 'node:module';

const root = process.env.GANDR_REPO_ROOT || path.resolve(path.dirname(fileURLToPath(import.meta.url)), '..');
const require = createRequire(import.meta.url);
const { chromium } = require(path.join(root, 'node_modules/playwright'));
const out = process.env.GANDR_SHARED_APP_STATE_OUT || path.join(root, 'build/shared-app-state');
const plan = JSON.parse(readFileSync(path.join(out, 'plan.json'), 'utf8'));
const wasm = readFileSync(path.join(out, 'app.wasm'));
const frame = readFileSync(path.join(out, 'state.frame'));
const html = readFileSync(path.join(out, 'state.html'), 'utf8');
const byComponent = name => plan.instances.find(item => item.component === name).id;
const event = (instance, callback) => plan.events.find(item => item.instance === instance &&
  item.instructions.some(instruction => instruction.code.includes('callback_next') === callback)).id;
const rootId = byComponent('App');
const routeAId = byComponent('RouteA');
const routeBId = byComponent('RouteB');
const active = plan.fields.find(item => item.instance === rootId && item.name === 'active').field;
const switchEvent = plan.events.find(item => item.instance === rootId &&
  item.instructions.some(instruction => instruction.field === active)).id;
const sharedA = event(routeAId, true);
const sharedB = event(routeBId, true);
const localB = event(routeBId, false);

const browser = await chromium.launch({ headless: true });
try {
  const page = await browser.newPage();
  const errors = [];
  let wasmFetches = 0;
  let asyncRequests = 0;
  page.on('pageerror', error => errors.push(String(error)));
  page.on('console', message => { if (message.type() === 'error') errors.push(message.text()); });
  await page.route('http://127.0.0.1:5589/**', async route => {
    const url = new URL(route.request().url());
    if (url.pathname === '/') return route.fulfill({ contentType: 'text/html', body: `<!doctype html><div id="solid-view">${html}</div><script type="module">
      const OriginalInstance = WebAssembly.Instance;
      let instances = 0;
      WebAssembly.Instance = function(...args) { instances++; return new OriginalInstance(...args); };
      WebAssembly.Instance.prototype = OriginalInstance.prototype;
      window.wasmInstances = () => instances;
      import { createSolid } from '/packages/browser/solid-bridge.js';
      const image = new Uint8Array(await (await fetch('/state.frame')).arrayBuffer());
      window.app = await createSolid('/app.wasm', image); window.app.bind(); window.ready = true;
    </script>` });
    if (url.pathname === '/app.wasm') { wasmFetches++; return route.fulfill({ contentType: 'application/wasm', body: wasm }); }
    if (url.pathname === '/state.frame') return route.fulfill({ contentType: 'application/octet-stream', body: frame });
    if (url.pathname.startsWith('/packages/browser/')) return route.fulfill({ contentType: 'text/javascript', path: path.join(root, url.pathname) });
    if (url.pathname.startsWith('/compiled-async/')) { asyncRequests++; return route.fulfill({ status: 500, body: 'unexpected resume fetch' }); }
    if (url.pathname === '/favicon.ico') return route.fulfill({ status: 204, body: '' });
    return route.abort();
  });
  await page.goto('http://127.0.0.1:5589/');
  await page.waitForFunction(() => window.ready === true);
  assert.equal(wasmFetches, 1);
  assert.equal(asyncRequests, 0);
  assert.equal(await page.evaluate(() => window.wasmInstances()), 1);
  assert.equal(await page.locator('section#view-a p').textContent(), '0');
  const oldGeneration = await page.locator('section#view-a').getAttribute('data-gs-component-generation');
  await page.locator(`[data-gs-click="${sharedA}"]`).click();
  await page.waitForFunction(() => document.querySelector('main > button span')?.textContent === '1');
  assert.equal(await page.locator('section#view-a p').textContent(), '1');
  await page.locator('section#view-a button:last-of-type').click();
  await page.waitForFunction(() => document.querySelector('section#view-a button:last-of-type span')?.textContent === '1');
  await page.locator(`[data-gs-click="${switchEvent}"]`).click();
  await page.waitForFunction(() => document.querySelector('section#view-b') !== null);
  assert.equal(await page.locator('section#view-a').count(), 0);
  assert.equal(await page.evaluate(({ id, generation }) => Number(window.app.exports.event_component(id, BigInt(generation))), { id: sharedA, generation: oldGeneration }), 0);
  await page.locator(`[data-gs-click="${sharedB}"]`).click();
  await page.waitForFunction(() => document.querySelector('main > button span')?.textContent === '2');
  await page.locator(`[data-gs-click="${localB}"]`).click();
  await page.waitForFunction(() => document.querySelector('section#view-b button:last-of-type span')?.textContent === '1');
  await page.locator(`[data-gs-click="${switchEvent}"]`).click();
  await page.waitForFunction(() => document.querySelector('section#view-a') !== null);
  assert.equal(await page.locator('section#view-a p').textContent(), '2');
  assert.equal(await page.locator('section#view-a button:last-of-type span').textContent(), '0');
  assert.equal(await page.evaluate(() => window.wasmInstances()), 1);
  assert.equal(wasmFetches, 1);
  assert.equal(asyncRequests, 0);
  assert.deepEqual(errors, []);
  await page.evaluate(() => window.app.dispose());
  assert.equal(await page.locator('#solid-view').count(), 0);
  console.log('PASS shared app state Chromium SSR resume, callbacks, remount reset, stale rejection and one Wasm instance');
} finally {
  await browser.close();
}

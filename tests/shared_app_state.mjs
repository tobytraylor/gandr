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
const syncOwned = plan.profile === 'sync-owned-view';
const wasm = readFileSync(path.join(out, 'app.wasm'));
const frame = readFileSync(path.join(out, 'state.frame'));
let activeFrame = frame;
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
  let receiveRefresh;
  const refresh = new Promise(resolve => { receiveRefresh = resolve; });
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
      let traceBuffer = '';
      window.effectTrace = [];
      const options = ${syncOwned ? `{
        writeStdout(bytes) {
          traceBuffer += new TextDecoder().decode(bytes);
          let newline;
          while ((newline = traceBuffer.indexOf('\\n')) >= 0) {
            const line = traceBuffer.slice(0, newline).trim(); traceBuffer = traceBuffer.slice(newline + 1);
            const match = /^(ACQUIRE|RELEASE) (-?\\d+) (-?\\d+) (-?\\d+)$/.exec(line);
            if (!match) continue;
            window.effectTrace.push({kind: match[1], handle: Number(match[2]), view: Number(match[3]), value: Number(match[4]),
              a: document.querySelector('section#view-a button:last-of-type span')?.textContent ?? null,
              b: document.querySelector('section#view-b button:last-of-type span')?.textContent ?? null});
          }
        }
      }` : '{}'};
      window.app = await createSolid('/app.wasm', image, options); window.app.bind(); window.ready = true;
    </script>` });
    if (url.pathname === '/app.wasm') { wasmFetches++; return route.fulfill({ contentType: 'application/wasm', body: wasm }); }
    if (url.pathname === '/state.frame') return route.fulfill({ contentType: 'application/octet-stream', body: activeFrame });
    if (url.pathname.startsWith('/packages/browser/')) return route.fulfill({ contentType: 'text/javascript', path: path.join(root, url.pathname) });
    if (url.pathname.startsWith('/compiled-async/')) {
      asyncRequests++;
      if (!syncOwned && url.pathname === '/compiled-async/input/1') { receiveRefresh(route); return; }
      return route.fulfill({ status: 500, body: 'unexpected resume fetch' });
    }
    if (url.pathname === '/favicon.ico') return route.fulfill({ status: 204, body: '' });
    return route.abort();
  });
  await page.goto('http://127.0.0.1:5589/');
  await page.waitForFunction(() => window.ready === true);
  const trace = () => page.evaluate(() => window.effectTrace ?? []);
  const traceCount = () => page.evaluate(() => (window.effectTrace ?? []).length);
  const waitForTrace = async (predicate) => page.waitForFunction(predicate);
  assert.equal(wasmFetches, 1);
  assert.equal(asyncRequests, 0);
  assert.equal(await page.evaluate(() => window.wasmInstances()), 1);
  assert.equal(await page.locator('section#view-a p').textContent(), '0');
  const remoteValue = page.locator('[data-remote-value="true"]');
  assert.equal(await remoteValue.textContent(), syncOwned ? '0' : '10');
  assert.equal(await remoteValue.getAttribute('class'), 'initial');
  if (syncOwned) {
    assert.equal(await page.locator('section#view-a .seeded').textContent(), '0', 'RouteA should seed from its initial prop');
    await waitForTrace(() => (window.effectTrace ?? []).some(item => item.kind === 'ACQUIRE' && item.view === 1 && item.value === 0));
    const initial = (await trace()).find(item => item.kind === 'ACQUIRE' && item.view === 1 && item.value === 0);
    assert.equal(initial?.a, '0', 'initial effect must observe the published DOM');
  }
  const oldGeneration = await page.locator('section#view-a').getAttribute('data-gs-component-generation');
  await page.locator(`[data-gs-click="${sharedA}"]`).click();
  await page.waitForFunction(() => document.querySelector('main > button span')?.textContent === '1');
  assert.equal(await page.locator('section#view-a p').textContent(), '1');
  assert.equal(await remoteValue.getAttribute('class'), 'updated', 'inherited boolean follows its provider');
  if (syncOwned) assert.equal(await page.locator('section#view-a .seeded').textContent(), '0', 'shared updates must not rewrite untracked RouteA seed');
  await page.locator('section#view-a button:last-of-type').click();
  await page.waitForFunction(() => document.querySelector('section#view-a button:last-of-type span')?.textContent === '1');
  if (syncOwned) {
    await waitForTrace(() => (window.effectTrace ?? []).some(item => item.kind === 'ACQUIRE' && item.view === 1 && item.value === 1));
    const updated = (await trace()).find(item => item.kind === 'ACQUIRE' && item.view === 1 && item.value === 1);
    assert.equal(updated?.a, '1', 'effect must observe the updated DOM');
  }
  const beforeStale = syncOwned ? await traceCount() : 0;
  await page.locator(`[data-gs-click="${switchEvent}"]`).click();
  await page.waitForFunction(() => document.querySelector('section#view-b') !== null);
  assert.equal(await page.locator('section#view-a').count(), 0);
  if (syncOwned) {
    assert.equal(await page.locator('section#view-b .seeded').textContent(), '1', 'RouteB should seed from the first mounted prop');
    await waitForTrace(() => (window.effectTrace ?? []).some(item => item.kind === 'ACQUIRE' && item.view === 2 && item.value === 0));
    const switched = await trace();
    const releaseA = switched.find(item => item.kind === 'RELEASE' && item.view === 1 && item.value === 1);
    assert.equal(releaseA?.a, '1', 'branch cleanup must run before branch removal');
  }
  assert.equal(await page.evaluate(({ id, generation }) => Number(window.app.exports.event_component(id, BigInt(generation))), { id: sharedA, generation: oldGeneration }), 0);
  if (syncOwned) assert.equal(await traceCount(), beforeStale + 2, 'stale removed-branch event must not acquire');
  await page.locator(`[data-gs-click="${sharedB}"]`).click();
  await page.waitForFunction(() => document.querySelector('main > button span')?.textContent === '2');
  if (syncOwned) assert.equal(await page.locator('section#view-b .seeded').textContent(), '1', 'shared updates must not rewrite untracked RouteB seed');
  await page.locator(`[data-gs-click="${localB}"]`).click();
  await page.waitForFunction(() => document.querySelector('section#view-b button:last-of-type span')?.textContent === '1');
  if (syncOwned) {
    await waitForTrace(() => (window.effectTrace ?? []).some(item => item.kind === 'ACQUIRE' && item.view === 2 && item.value === 1));
    const updated = (await trace()).find(item => item.kind === 'ACQUIRE' && item.view === 2 && item.value === 1);
    assert.equal(updated?.b, '1', 'second branch effect must observe the updated DOM');
  }
  await page.locator(`[data-gs-click="${switchEvent}"]`).click();
  await page.waitForFunction(() => document.querySelector('section#view-a') !== null);
  assert.equal(await page.locator('section#view-a p').textContent(), '2');
  assert.equal(await remoteValue.textContent(), syncOwned ? '2' : '10', 'remount reads the current provider value');
  assert.equal(await remoteValue.getAttribute('class'), 'updated');
  assert.equal(await page.locator('section#view-b').count(), 0, 'retired view B must leave the published DOM');
  assert.equal(await page.locator('section#view-a button:last-of-type span').textContent(), '0');
  if (syncOwned) {
    assert.equal(await page.locator('section#view-a .seeded').textContent(), '2', 'remounted RouteA should seed from the current prop');
    await waitForTrace(() => (window.effectTrace ?? []).filter(item => item.kind === 'ACQUIRE' && item.view === 1 && item.value === 0).length >= 2);
    const remount = (await trace()).filter(item => item.kind === 'ACQUIRE' && item.view === 1 && item.value === 0);
    assert.equal(remount.length, 2, 'remount must acquire a fresh effect handle');
    const all = await trace();
    assert.deepEqual(all.map(item => [item.kind, item.view, item.value]), [
      ['ACQUIRE', 1, 0], ['RELEASE', 1, 0], ['ACQUIRE', 1, 1],
      ['RELEASE', 1, 1], ['ACQUIRE', 2, 0], ['RELEASE', 2, 0],
      ['ACQUIRE', 2, 1], ['RELEASE', 2, 1], ['ACQUIRE', 1, 0],
    ], 'effect cleanup/publication order changed');
    assert.equal(all.find(item => item.kind === 'RELEASE' && item.view === 2 && item.value === 1)?.b, '1', 'second branch cleanup precedes removal');
    const acquired = all.filter(item => item.kind === 'ACQUIRE');
    const released = all.filter(item => item.kind === 'RELEASE');
    assert.equal(new Set(acquired.map(item => item.handle)).size, acquired.length, 'effect handles must be unique');
    assert.equal(released.length, acquired.length - 1, 'only the mounted branch remains acquired');
    assert.deepEqual(released.map(item => [item.handle, item.view, item.value]), acquired.slice(0, -1).map(item => [item.handle, item.view, item.value]));
  }
  assert.equal(await page.evaluate(() => window.wasmInstances()), 1);
  assert.equal(wasmFetches, 1);
  assert.equal(asyncRequests, 0);
  if (!syncOwned) {
    const rootValue = page.locator('.loaded-root');
    const requestStarted = page.waitForRequest('**/compiled-async/input/1');
    await page.getByRole('button', {name:'Refresh value'}).click();
    await requestStarted;
    const pending = await refresh;
    assert.equal(await remoteValue.textContent(), '10');
    assert.equal(await rootValue.textContent(), '10');
    await pending.fulfill({status: 200, body: '17'});
    await page.waitForFunction(() => document.querySelector('[data-remote-value]')?.textContent === '17');
    assert.equal(await rootValue.textContent(), '17');
  }
  assert.deepEqual(errors, []);
  await page.evaluate(() => window.app.dispose());
  assert.equal(await page.locator('#solid-view').count(), 0);
  if (syncOwned) {
    const afterDispose = await trace();
    assert.deepEqual(afterDispose.filter(item => item.kind === 'RELEASE').map(({handle,view,value}) => [handle,view,value]),
      afterDispose.filter(item => item.kind === 'ACQUIRE').map(({handle,view,value}) => [handle,view,value]));
    await page.evaluate(() => window.app.dispose());
    assert.deepEqual(await trace(), afterDispose, 'dispose must be idempotent and suppress late cleanup');
    activeFrame = readFileSync(path.join(out, 'failure.frame'));
    for (const inline of [false, true]) {
      await page.goto('http://127.0.0.1:5589/');
      await page.waitForFunction(() => window.ready === true);
      assert.equal(await page.locator('section#view-a').count(), 1);
      assert.equal(await page.locator('section#view-b').count(), 0);
      await waitForTrace(() => (window.effectTrace ?? []).some(item => item.kind === 'ACQUIRE' && item.view === 1 && item.value === 0));
      const failureBefore = await traceCount();
      if (inline) {
        const generation = await page.locator('section#view-a').getAttribute('data-gs-component-generation');
        const results = await page.evaluate(({switchId, sharedId, generation}) => [
          Number(window.app.exports.event(switchId)),
          Number(window.app.exports.event_component(sharedId, BigInt(generation))),
        ], {switchId: switchEvent, sharedId: sharedA, generation});
        assert.notEqual(results[0], 0, 'switch must stage before the inline callback flush');
        assert.equal(results[1], 0, 'failed inline publication must abort the child event');
      } else {
        await page.locator(`[data-gs-click="${switchEvent}"]`).click();
      }
      await page.waitForFunction(() => document.querySelector('#solid-view') === null);
      const failureTrace = await trace();
      assert.equal(failureTrace.filter(item => item.kind === 'RELEASE' && item.view === 1 && item.value === 0).length, 1);
      assert.equal(failureTrace.filter(item => item.kind === 'ACQUIRE' && item.view === 2).length, 0);
      assert.equal(await page.evaluate(id => Number(window.app.exports.event(id)), switchEvent), 0);
      assert.equal(await traceCount(), failureBefore + 1, 'failed mount must not leave follow-up work');
      await page.evaluate(() => window.app.dispose());
      assert.deepEqual(await trace(), failureTrace, 'failed mount dispose must be idempotent');
    }
  }
  assert.deepEqual(errors, []);
  assert.equal(asyncRequests, syncOwned ? 0 : 1);
  console.log('PASS shared app state Chromium SSR resume, callbacks, remount reset, stale rejection and one Wasm instance');
} finally {
  await browser.close();
}

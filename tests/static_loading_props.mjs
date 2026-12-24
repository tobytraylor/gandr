import assert from 'node:assert/strict';
import {existsSync, readFileSync, readdirSync} from 'node:fs';
import os from 'node:os';
import {join} from 'node:path';
import {chromium, firefox} from 'playwright';

// Real generated Wasm and canonical bridge, served through an intercepted
// reserved origin. This test starts no listener.
const root = process.cwd();
const out = process.env.GANDR_STATIC_PROPS_OUT || join(root, 'build/static-loading-props');
const folder = join(out, 'component');
const wasm = readFileSync(join(folder, 'client.wasm'));
function executable(name, type) {
  if (existsSync(type.executablePath())) return type.executablePath();
  const cache = join(os.homedir(), '.cache/ms-playwright');
  for (const directory of readdirSync(cache).filter(x => x.startsWith(name === 'chromium' ? 'chromium_headless_shell-' : 'firefox-')).sort().reverse()) {
    const file = join(cache, directory, name === 'chromium' ? 'chrome-headless-shell-linux64/chrome-headless-shell' : 'firefox/firefox');
    if (existsSync(file)) return file;
  }
  throw Error(`missing ${name}`);
}
function documentFor(checkpoint) {
  const html = readFileSync(join(folder, `${checkpoint}.html`), 'utf8');
  const frame = readFileSync(join(folder, `${checkpoint}.bin`)).toString('base64');
  return `<!doctype html><body><div id="solid-view">${html}</div><script type="module">
    import {createSolid} from '/packages/browser/solid-bridge.js';
    globalThis.pending = [];
    try {
      const state = Uint8Array.from(atob('${frame}'), c => c.charCodeAt(0));
      const wasm = await WebAssembly.compile(await (await fetch('/client.wasm')).arrayBuffer());
      globalThis.app = await createSolid(wasm, state, {
        fetch: (url, options) => new Promise((resolve, reject) => pending.push({url, options, resolve, reject}))
      });
      app.bind(); globalThis.ready = true;
    } catch (error) { globalThis.readyError = String(error.stack || error); }
  </script></body>`;
}
async function open(browser, checkpoint) {
  const page = await browser.newPage();
  const errors = [];
  page.on('pageerror', error => errors.push(String(error)));
  page.on('console', message => { if (message.type() === 'error') errors.push(message.text()); });
  await page.route('**/*', async route => {
    const url = new URL(route.request().url());
    if (url.pathname === '/') return route.fulfill({contentType: 'text/html', body: documentFor(checkpoint)});
    if (url.pathname === '/client.wasm') return route.fulfill({contentType: 'application/wasm', body: wasm});
    assert(url.pathname.startsWith('/packages/browser/'), url.pathname);
    const file = join(root, url.pathname.slice(1));
    return route.fulfill({contentType: 'text/javascript', body: readFileSync(file)});
  });
  await page.goto('http://127.0.0.1:5589/');
  await page.waitForFunction(() => globalThis.ready || globalThis.readyError);
  assert.equal(await page.evaluate(() => globalThis.readyError || ''), '');
  assert.equal(await page.evaluate(() => app.accepted), true);
  assert.equal(await page.evaluate(() => pending.length), 0, 'SSR resume must not refetch');
  assert.deepEqual(await writes(page), {text: [], attribute: [], branch: []}, 'SSR resume must not rewrite DOM');
  return {page, errors};
}
async function writes(page) {
  return page.evaluate(() => ({text: app.metrics.textWrites, attribute: app.metrics.attributeWrites, branch: app.metrics.branchWrites}));
}
async function settle(page) { await page.evaluate(() => new Promise(resolve => setTimeout(resolve, 30))); }
async function check(name, type) {
  const browser = await type.launch({headless: true, executablePath: executable(name, type)});
  try {
    const {page, errors} = await open(browser, 'hidden');
    assert.equal(await page.getByRole('status').count(), 0);
    await page.getByRole('button', {name: 'Show details', exact: true}).click();
    await page.waitForFunction(() => pending.length === 2);
    assert.equal(await page.locator('[role="status"] .pending-mark').textContent(), 'Please & hold…:-3:true');
    assert.equal(await page.locator('[role="status"] .badge').textContent(), 'static badge');
    await page.evaluate(() => pending[0].resolve(new Response('3')));
    await settle(page);
    assert.equal(await page.getByRole('status').count(), 1, 'one completion must retain the fallback');
    await page.evaluate(() => pending[1].resolve(new Response('4')));
    await page.getByText('Ready result: 14', {exact: true}).waitFor();
    assert.equal(await page.getByRole('status').count(), 0);
    await page.getByRole('button', {name: 'Show normal', exact: true}).click();
    await page.getByText('Normal:1:false', {exact: true}).waitFor();
    assert.equal(await page.locator('.badge').count(), 1, 'ordinary component AST remains intact');
    await page.getByRole('button', {name: 'Hide details', exact: true}).click();
    await page.getByRole('button', {name: 'Show details', exact: true}).click();
    await page.waitForFunction(() => pending.length === 4);
    assert.equal(await page.getByRole('status').count(), 2); // normal component also has role=status
    await page.getByRole('button', {name: 'Hide details', exact: true}).click();
    await page.waitForFunction(() => pending.slice(2).every(item => item.options.signal.aborted));
    await page.getByRole('button', {name: 'Show details', exact: true}).click();
    await page.waitForFunction(() => pending.length === 6);
    await page.evaluate(() => app.dispose());
    await page.waitForFunction(() => pending.slice(4).every(item => item.options.signal.aborted));
    const afterDispose = await writes(page);
    await page.evaluate(() => pending.slice(2).forEach(item => item.resolve(new Response('99'))));
    await settle(page);
    assert.equal(await page.locator('#solid-view').count(), 0);
    assert.deepEqual(await writes(page), afterDispose, 'late retired completions must not write');
    assert.deepEqual(errors, []);
    const resumed = await open(browser, 'ready');
    assert.equal(await resumed.page.getByText('Ready result: 14', {exact: true}).count(), 1);
    assert.equal(await resumed.page.getByRole('status').count(), 0);
    assert.deepEqual(resumed.errors, []);
    console.log(`PASS ${name} literal Loading props: escaped/forwarded values, static attributes, ordinary reuse, partial completion, cancellation, disposal and SSR resume`);
  } finally { await browser.close(); }
}
for (const [name, type] of [['chromium', chromium], ['firefox', firefox]]) await check(name, type);

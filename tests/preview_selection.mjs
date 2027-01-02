// Focused publication check against the caller's running local website.
import assert from 'node:assert/strict';
import {existsSync, readFileSync, readdirSync, mkdirSync, writeFileSync} from 'node:fs';
import path from 'node:path';
import os from 'node:os';
import {chromium} from 'playwright';

const origin = process.env.GANDR_SITE_ORIGIN || 'http://127.0.0.1:5575';
const manifest = JSON.parse(readFileSync('build/website-source/build/gandr/manifest.json'));
assert.equal(manifest.routes.filter(route => route.path.startsWith('/demos/')).length, 24);
assert(existsSync('website/routes/demos/keyed-checkbox.gsx'));
assert(!existsSync('website/routes/demos/modules.gsx'));
const isolated = JSON.parse(readFileSync('build/isolated-previews/manifest.json'));
assert.equal(isolated.previews.length, 1);
const selection = {kept: [...manifest.routes.filter(route => route.path.startsWith('/demos/')).map(route => route.path),
  ...isolated.previews.map(preview => preview.url)]};
assert.equal(selection.kept.length, 25);
const catalog = JSON.parse(readFileSync('build/site-examples/manifest.json'));
const supporting = catalog.examples.filter(entry => entry.chapter);
assert.equal(supporting.length, 25);
assert(supporting.every(entry => !manifest.routes.some(route => route.path === entry.path)));
assert.equal(catalog.examples.find(entry => entry.path === '/learn/examples/intro-counter')?.preview, '/demos/intro-counter');
assert.equal(catalog.examples.find(entry => entry.path === '/learn/examples/async-animation')?.preview, '');
let executablePath = chromium.executablePath();
if (!existsSync(executablePath)) {
  const cache = path.join(os.homedir(), '.cache/ms-playwright');
  executablePath = readdirSync(cache).filter(name => name.startsWith('chromium_headless_shell-')).sort().reverse()
    .map(name => path.join(cache, name, 'chrome-headless-shell-linux64/chrome-headless-shell')).find(existsSync);
  assert(executablePath, 'Chromium must be installed');
}
const browser = await chromium.launch({headless: true, executablePath});
try {
  const page = await browser.newPage(), errors = [];
  page.on('pageerror', error => errors.push(error.message));
  await page.addInitScript(() => {globalThis.copied = null; Object.defineProperty(navigator, 'clipboard', {configurable: true, value: {writeText: async text => {globalThis.copied = text;}}});});
  for (const entry of supporting.slice(0, 2)) {
    assert.equal((await page.request.get(origin + entry.path)).status(), 200);
    assert.equal((await page.request.get(origin + '/source/page' + entry.path)).status(), 200);
  }
  for (const route of ['/demos/counter', '/demos/modules', '/demos/enum-callback', '/demos/async-execution']) {
    assert.equal((await page.request.get(origin + route)).status(), 404, route);
  }
  for (const route of selection.kept) assert.equal((await page.request.get(origin + route)).status(), 200, route);
  assert.equal((await page.goto(origin + '/')).status(), 200);
  await page.waitForFunction(() => globalThis.gooseSolid?.accepted);
  const counter = page.locator('.showcase .live-preview');
  await counter.getByRole('button', {name: '+1', exact: true}).click();
  await counter.locator('strong').getByText('2', {exact: true}).waitFor();

  await page.goto(origin + '/learn/concepts/reactivity');
  const code = page.locator('[data-example-player="ExampleIntroCounterSource"]');
  await code.getByRole('button', {name: 'Add a Memo', exact: true}).click();
  assert.equal(await code.locator('pre[data-code-revision]:visible code').textContent(), readFileSync('website/snippets/Counter.gsx', 'utf8'));
  assert.equal(await code.locator('iframe[src="/demos/intro-counter"]').getAttribute('src'), '/demos/intro-counter');
  assert.equal(await code.locator('.example-filename').count(), 0);
  assert(await code.locator('[class^="syntax-"]').count() > 0);
  await code.getByRole('button', {name: 'Copy code', exact: true}).focus();
  await code.getByRole('button', {name: 'Copy code', exact: true}).press('Enter');
  await page.waitForFunction(() => globalThis.copied !== null);
  assert.equal(await page.evaluate(() => copied), readFileSync('website/snippets/Counter.gsx', 'utf8'));

  await page.goto(origin + '/learn/concepts/async-dispatch');
  assert.equal(await page.title(), 'How async requests start / Gandr');
  await page.waitForFunction(() => globalThis.gooseSolid?.accepted);
  const animation = page.locator('.async-illustration-player .execution-demo');
  assert.equal(await animation.count(), 1);
  assert.equal(await page.locator('.async-illustration-player iframe').count(), 0);
  const before = await animation.textContent();
  await animation.getByRole('button', {name: 'Step', exact: true}).click();
  await page.waitForFunction(old => document.querySelector('.execution-demo').textContent !== old, before);

  await page.goto(origin + '/learn/examples/keyed-checkbox');
  await page.waitForFunction(() => globalThis.gooseSolid?.accepted);
  await page.getByRole('button', {name: 'Preview', exact: true}).click();
  const frame = page.frameLocator('.example-preview-panel iframe');
  await frame.getByLabel('Write example', {exact: true}).check();
  await frame.getByRole('button', {name: 'Reverse', exact: true}).click();
  assert(await frame.getByLabel('Write example', {exact: true}).isChecked());

  await page.goto(origin + '/demos/i18n');
  await page.waitForFunction(() => globalThis.gooseSolid?.accepted);
  await page.getByRole('button', {name: 'Español', exact: true}).click();
  await page.getByText('¡Hola, Ada!', {exact: true}).waitFor();
  await page.goto(origin + '/learn/building/layouts');
  assert.equal(await page.locator('[data-example-player="ExampleRouteLayoutsSource"] pre code').count(), 4);
  assert.equal(await page.locator('iframe[src="/demos/route-layouts/details"]').count(), 1);
  assert.deepEqual(errors, []);
  mkdirSync('build/demo-retirement', {recursive: true});
  writeFileSync('build/demo-retirement/browser-checks.json', JSON.stringify({passed: true, routes: manifest.routes.length,
    landingCounter: true, learnCounterPreview: true, inlineAnimation: true, omittedRoutes404: true, selectedPreviews: selection.kept.length, keyedPreview: true, i18nPreview: true}, null, 2) + '\n');
  console.log('PASS selected Learn previews, landing counter and inline animation');
} finally {
  await browser.close();
}

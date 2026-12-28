// B096 focused proof: route source links follow compiler-captured imported
// GSX definitions while preserving exact authored source bytes.
import assert from 'node:assert/strict';
import { chromium, firefox } from 'playwright';
import { readFileSync, readdirSync, existsSync } from 'node:fs';
import path from 'node:path';
import os from 'node:os';

const root = process.cwd();
const origin = process.env.GANDR_SITE_ORIGIN || process.env.GANDR_SITE_URL || 'http://127.0.0.1:5575';
const checks = [];
function executable(name, type) {
  if (existsSync(type.executablePath())) return type.executablePath();
  const cache = path.join(os.homedir(), '.cache/ms-playwright');
  for (const entry of readdirSync(cache).sort().reverse()) {
    if (!entry.startsWith(name === 'chromium' ? 'chromium_headless_shell-' : 'firefox-')) continue;
    const candidate = path.join(cache, entry, name === 'chromium'
      ? 'chrome-headless-shell-linux64/chrome-headless-shell' : 'firefox/firefox');
    if (existsSync(candidate)) return candidate;
  }
  throw new Error(`missing ${name}`);
}
const manifest = JSON.parse(readFileSync(path.join(root, 'build/website-source/build/gandr/manifest.json')));
const route = manifest.routes.find(item => item.path === '/demos/modules');
assert(route, 'modules route provenance is required');
const expected = route.sources.filter(item => !['website/components.gsx', 'website/site.css'].includes(item.path))
  .map(item => readFileSync(path.join(root, item.path), 'utf8'));
const appIndex = route.sources.findIndex(item => item.path === "examples/modules/app.gsx");
const cardIndex = route.sources.findIndex(item => item.path === "examples/modules/shared/card.gsx");
assert(appIndex >= 0 && cardIndex >= 0);

for (const [name, type] of [['chromium', chromium], ['firefox', firefox]]) {
  const browser = await type.launch({ headless: true, executablePath: executable(name, type) });
  try {
    const page = await browser.newPage();
    const errors = [];
    page.on('pageerror', error => errors.push(String(error)));
    await page.goto(`${origin}/source/page/demos/modules`);
    assert.deepEqual(await page.locator('.source-input pre code').allTextContents(), expected);
    const imported = page.locator(`a.source-component-link[href="/source/page/demos/modules#component-file${appIndex}-App"]`);
    assert.equal(await imported.count(), 1, `${name}: route links imported App definition`);
    await imported.click();
    await page.waitForURL(`**/source/page/demos/modules#component-file${appIndex}-App`);
    assert.equal(await page.locator(`#component-file${appIndex}-App`).count(), 1);
    const nested = page.locator(`a.source-component-link[href*="#component-file${cardIndex}-Card"]`);
    assert.equal(await nested.count(), 1, `${name}: imported App links its imported Card`);
    await page.goBack();
    await page.waitForURL('**/source/page/demos/modules');
    assert.deepEqual(await page.locator('.source-input pre code').allTextContents(), expected);
    assert.deepEqual(errors, []);
    await page.goto(`${origin}/source/components`);
    for (const alias of ['Counter', 'DocCounterSource']) {
      const shared = page.locator(`a.source-component-link[href="/source/example/Counter#component-generated-${alias}"]`);
      assert.equal(await shared.count(), 1, `${name}: shared ${alias} is source-backed`);
    }
    await page.goto(`${origin}/source/page/learn/examples/counter`);
    const generated = page.locator('a.source-component-link[href="/source/example/ExampleCounter#component-generated-ExampleCounter"]');
    assert.equal(await generated.count(), 1, `${name}: generated catalog alias is source-backed`);
    await generated.click();
    await page.waitForURL('**/source/example/ExampleCounter#component-generated-ExampleCounter');
    assert.equal(await page.locator('#component-generated-ExampleCounter').count(), 1);
    assert.match(await page.locator('.source-input pre code').last().textContent(), /signal/);
    await page.goto(`${origin}/source/example/ExampleApplicationModules`);
    assert.equal(await page.locator('.source-input pre code').count(), 3, `${name}: multi-file example renders its captured group`);
    const child = page.locator('a.source-component-link[href="/source/example/ExampleApplicationModules#component-file1-Card"]');
    assert.equal(await child.count(), 1, `${name}: multi-file child follows its captured definition`);
    await child.click();
    await page.waitForURL('**/source/example/ExampleApplicationModules#component-file1-Card');
    assert.equal(await page.locator('#component-file1-Card').count(), 1);
    checks.push({ engine: name, exactSource: true, importedDefinition: true, nestedDefinition: true, backNavigation: true });
  } finally {
    await browser.close();
  }
}
console.log(`PASS B096 imported source navigation (${checks.length} browser checks)`);

// Focused publication checks; reuse an existing reserved-port listener.
import assert from 'node:assert/strict';
import {chromium, firefox} from 'playwright';
import {existsSync, readdirSync, readFileSync, mkdirSync, writeFileSync} from 'node:fs';
import path from 'node:path';
import os from 'node:os';

const origin = process.env.GANDR_SITE_ORIGIN ?? 'http://127.0.0.1:5575';
const port = Number(new URL(origin).port);
assert(port >= 5575 && port <= 5599, 'Use a reserved Gandr port');
function executable(name, type) {
  if (existsSync(type.executablePath())) return type.executablePath();
  const cache = path.join(os.homedir(), '.cache/ms-playwright');
  for (const entry of readdirSync(cache).filter(x => x.startsWith(name === 'chromium' ? 'chromium_headless_shell-' : 'firefox-')).sort().reverse()) {
    const file = path.join(cache, entry, name === 'chromium' ? 'chrome-headless-shell-linux64/chrome-headless-shell' : 'firefox/firefox');
    if (existsSync(file)) return file;
  }
  throw Error(`Missing ${name}`);
}
const observations = [];
const controlFlow = readFileSync('docs/learn/concepts/control-flow.md', 'utf8');
function authoredFence(id) {
  const marker = `"id":"${id}"`;
  const start = controlFlow.indexOf('```gsx\n', controlFlow.indexOf(marker));
  assert(start >= 0);
  const body = start + '```gsx\n'.length;
  return controlFlow.slice(body, controlFlow.indexOf('```', body));
}
for (const [engine, type] of [['chromium', chromium], ['firefox', firefox]]) {
  const browser = await type.launch({headless: true, executablePath: executable(engine, type)});
  try {
    const page = await browser.newPage({viewport: {width: 1360, height: 900}, reducedMotion: 'reduce'});
    assert.equal((await page.goto(origin + '/community', {waitUntil: 'domcontentloaded'})).status(), 200);
    assert.equal(await page.locator('a[href="https://discord.gg/Nm4duM7B4Q"]').count(), 1);
    assert.equal((await page.request.get(origin + '/discord.svg')).status(), 200);
    assert(await page.locator('.discord-mark').evaluate(el => getComputedStyle(el).maskImage.includes('discord.svg')));

    const sitemap = await page.request.get(origin + '/sitemap.xml');
    assert.equal(sitemap.status(), 200);
    assert.match(sitemap.headers()['content-type'], /application\/xml/);
    const xml = await sitemap.text();
    const urls = await page.evaluate(value => {
      const doc = new DOMParser().parseFromString(value, 'application/xml');
      if (doc.querySelector('parsererror')) throw Error('Malformed sitemap');
      return [...doc.getElementsByTagNameNS('http://www.sitemaps.org/schemas/sitemap/0.9', 'loc')].map(el => el.textContent);
    }, xml);
    assert(urls.includes('https://gandr.dev/community'));
    assert(urls.includes('https://gandr.dev/learn/routing/setup'));
    assert(urls.every(url => url.startsWith('https://gandr.dev/')));
    assert.equal(new Set(urls).size, urls.length);
    const robots = await page.request.get(origin + '/robots.txt');
    assert.equal(robots.status(), 200);
    assert.match(await robots.text(), /Sitemap: https:\/\/gandr\.dev\/sitemap\.xml/);

    for (const route of ['/learn/routing', '/learn/routing/setup', '/learn/routing/route-definitions', '/learn/routing/navigation', '/learn/routing/data', '/learn/building/configuration']) {
      const response = await page.request.get(origin + route);
      assert.equal(response.status(), 200, route);
      assert.match(await response.text(), /<h1/);
    }
    await page.goto(origin + '/features', {waitUntil: 'domcontentloaded'});
    assert(await page.locator('.feature-doc-link').first().evaluate(el => parseFloat(getComputedStyle(el).marginInlineStart) >= 8));

    await page.goto(origin + '/learn/concepts/control-flow', {waitUntil: 'domcontentloaded'});
    await page.waitForFunction(() => globalThis.gooseSolid?.accepted);
    const condition = page.locator('.docs-example-player[data-example-player="DocBlock_control_flow_conditionSource"]');
    assert.equal(await condition.locator('.example-code-panel pre').textContent(), authoredFence('control-flow-condition'));
    await condition.getByRole('button', {name: 'Preview', exact: true}).click();
    const conditionFrame = condition.frameLocator('iframe');
    await conditionFrame.getByRole('button', {name: 'Enabled', exact: true}).click();
    await conditionFrame.getByRole('button', {name: 'Disabled', exact: true}).waitFor();
    const list = page.locator('.docs-example-player[data-example-player="DocBlock_control_flow_forSource"]');
    assert.equal(await list.locator('.example-code-panel pre').textContent(), authoredFence('control-flow-for'));
    await list.getByRole('button', {name: 'Preview', exact: true}).click();
    const listFrame = list.frameLocator('iframe');
    await listFrame.getByRole('button', {name: 'Reverse', exact: true}).waitFor();
    assert.deepEqual(await listFrame.locator('li').allTextContents(), ['Ada', 'Grace']);
    await listFrame.getByRole('button', {name: 'Reverse', exact: true}).click();
    await page.waitForFunction(() => {
      const frame = document.querySelector('[data-example-player="DocBlock_control_flow_forSource"] iframe');
      return frame?.contentDocument?.querySelector('li')?.textContent === 'Grace';
    });
    assert.deepEqual(await listFrame.locator('li').allTextContents(), ['Grace', 'Ada']);
    await page.goto(origin + '/demos/ancestor-context', {waitUntil: 'domcontentloaded'});
    await page.waitForFunction(() => globalThis.gooseSolid?.accepted);
    await page.getByRole('button', {name: 'Inner', exact: true}).click();
    await page.waitForFunction(() => [...document.querySelectorAll('p')].some(el => el.textContent === 'Locale: 3'));
    await page.getByRole('button', {name: 'Outer', exact: true}).click();
    await page.evaluate(() => new Promise(resolve => requestAnimationFrame(() => requestAnimationFrame(resolve))));
    assert.equal(await page.locator('p').filter({hasText: /^Locale: /}).textContent(), 'Locale: 3');
    await page.getByRole('button', {name: 'Record', exact: true}).click();
    await page.waitForFunction(() => [...document.querySelectorAll('p')].some(el => el.textContent === 'Record locale: 9'));
    observations.push({engine, community: true, sitemapUrls: urls.length, routerPages: 6, exactMarkdownSource: true, liveConditional: true, liveKeyedList: true, nearestContext: true, liveRecordContext: true});
  } finally {
    await browser.close();
  }
}
mkdirSync('build/dec20-batch', {recursive: true});
writeFileSync('build/dec20-batch/community-routing-site.json', JSON.stringify({origin, observations, listenerStarted: false, fullSuiteRun: false}, null, 2) + '\n');
console.log('PASS Community, sitemap, router docs and Markdown-native previews in Chromium/Firefox');

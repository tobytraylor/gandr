import assert from 'node:assert/strict';
import {readFileSync, readdirSync, existsSync, mkdirSync, writeFileSync} from 'node:fs';
import {createHash} from 'node:crypto';
import {fileURLToPath} from 'node:url';
import path from 'node:path';
import os from 'node:os';
import {chromium, firefox} from 'playwright';
import {testPort} from './ports.mjs';

const root = fileURLToPath(new URL('../', import.meta.url));
const origin = process.env.GANDR_SITE_ORIGIN ?? 'http://127.0.0.1:5575';
testPort(new URL(origin).port, 5575);
const output = path.resolve(root, process.env.GANDR_ROADMAP_ARTICLES_OUTPUT ?? 'build/roadmap-articles-review');
mkdirSync(output, {recursive: true});
const manifest = JSON.parse(readFileSync(path.join(root, 'build/site-capabilities/manifest.json'), 'utf8'));
const items = manifest.roadmapPages;
assert(Array.isArray(items) && items.length > 0, 'Missing generated article provenance');
function executable(name, type) {
  if (existsSync(type.executablePath())) return type.executablePath();
  const cache = path.join(os.homedir(), '.cache/ms-playwright');
  for (const entry of readdirSync(cache).filter(x => x.startsWith(name === 'chromium' ? 'chromium_headless_shell-' : 'firefox-')).sort().reverse()) {
    const candidate = path.join(cache, entry, name === 'chromium' ? 'chrome-headless-shell-linux64/chrome-headless-shell' : 'firefox/firefox');
    if (existsSync(candidate)) return candidate;
  }
  throw Error('Missing browser ' + name);
}
function fences(source) {
  const result = [];
  let marker = null, code = [];
  for (const line of source.split('\n')) {
    const match = /^\s*(`{3,}|~{3,})(.*)$/.exec(line);
    if (!marker && match) { marker = match[1]; code = []; }
    else if (marker && match && match[1][0] === marker[0] && match[1].length >= marker.length && !match[2].trim()) {
      result.push(code.join('\n')); marker = null;
    } else if (marker) code.push(line);
  }
  assert.equal(marker, null, 'Unclosed authored fence');
  return result;
}
const checks = [];
for (const [engine, type] of [['chromium', chromium], ['firefox', firefox]]) {
  const browser = await type.launch({headless: true, executablePath: executable(engine, type)});
  try {
    const page = await browser.newPage({viewport: {width: 1360, height: 900}, reducedMotion: 'reduce'});
    for (const item of items) {
      const source = readFileSync(path.resolve(root, item.source));
      assert.equal(createHash('sha256').update(source).digest('hex'), item.sourceSha256, item.id);
      const response = await page.request.get(origin + item.url);
      assert.equal(response.status(), 200, item.url);
      assert((await response.text()).includes(item.id), item.id);
    }
    for (const asset of manifest.roadmapAssets) {
      const response = await page.request.get(origin + asset.url);
      assert.equal(response.status(), 200, asset.url);
      assert(response.headers()['content-type'].startsWith('text/plain'), asset.url);
      assert.equal(createHash('sha256').update(await response.body()).digest('hex'), asset.sha256, asset.url);
    }
    for (const id of ['B010', 'B261', 'B349']) {
      const item = items.find(x => x.id === id); assert(item, id);
      assert.equal((await page.goto(origin + item.url)).status(), 200);
      assert((await page.locator('article h1').textContent()).includes(id));
      const expected = fences(readFileSync(path.resolve(root, item.source), 'utf8'));
      assert(expected.length > 0, id + ' must have a useful example');
      const actual = await page.locator('article pre code').allTextContents();
      assert.deepEqual(actual.map(x => x.replace(/\n$/, '')), expected, id + ' code differs from authored Markdown');
      assert.equal(await page.locator('.capability-card').count(), 0);
      await page.getByRole('link', {name: '← Back to the roadmap', exact: true}).click();
      await page.waitForURL(origin + '/roadmap');
    }
    await page.goto(origin + '/roadmap/B010');
    const article = await page.locator('article').boundingBox();
    assert(article.width >= 650, 'Desktop article is squeezed into a sidebar grid');
    await page.setViewportSize({width: 375, height: 844});
    assert(await page.evaluate(() => document.documentElement.scrollWidth <= innerWidth + 1), 'Mobile article overflow');
    await page.screenshot({path: path.join(output, engine + '-article-mobile.png')});
    assert.equal((await page.request.get(origin + '/roadmap/details')).status(), 404);
    assert.equal((await page.request.get(origin + '/roadmap/B297')).status(), 404);
    assert.equal((await page.request.get(origin + '/roadmap/B352')).status(), 404);
    assert.equal((await page.request.get(origin + '/roadmap/design/burndown.md')).status(), 404);
    const context = await browser.newContext({javaScriptEnabled: false});
    const plain = await context.newPage();
    await plain.goto(origin + '/roadmap/B261');
    assert((await plain.locator('article').textContent()).includes('loadTheme'));
    await plain.getByRole('link', {name: '← Back to the roadmap', exact: true}).click();
    assert.equal(await plain.locator('.roadmap-items > li').count(), items.length);
    await context.close();
    checks.push({engine, articleCount: items.length, sourceExamplesExact: true, mobile: true, noJavaScriptNavigation: true, retiredPages404: true});
    console.log('PASS', engine, items.length, 'roadmap articles, exact examples, mobile and no-JS navigation');
  } finally { await browser.close(); }
}
writeFileSync(path.join(output, 'report.json'), JSON.stringify({origin, checks, fullSuiteRun: false}, null, 2) + '\n');

import assert from 'node:assert/strict';
import {existsSync, mkdirSync, readdirSync, readFileSync, writeFileSync} from 'node:fs';
import os from 'node:os';
import path from 'node:path';
import {chromium, firefox} from 'playwright';
import {testPort} from './ports.mjs';

const origin = process.env.GANDR_SITE_ORIGIN ?? 'http://127.0.0.1:5575';
testPort(new URL(origin).port, 5575);
const output = 'build/readme-render';
mkdirSync(output, {recursive: true});
function executable(name, type) {
  if (existsSync(type.executablePath())) return type.executablePath();
  const cache = path.join(os.homedir(), '.cache/ms-playwright');
  for (const entry of readdirSync(cache).filter(x => x.startsWith(name === 'chromium' ? 'chromium_headless_shell-' : 'firefox-')).sort().reverse()) {
    const file = path.join(cache, entry, name === 'chromium' ? 'chrome-headless-shell-linux64/chrome-headless-shell' : 'firefox/firefox');
    if (existsSync(file)) return file;
  }
  throw Error(`Missing browser: ${name}`);
}
const reports = [];
for (const [name, type] of [['chromium', chromium], ['firefox', firefox]]) {
  const browser = await type.launch({headless: true, executablePath: executable(name, type)});
  try {
    const page = await browser.newPage({viewport: {width: 1440, height: 1000}, reducedMotion: 'reduce'});
    const errors = [];
    page.on('pageerror', error => errors.push(error.message));
    await page.goto(origin + '/learn/first-component');
    await page.waitForFunction(() => globalThis.gooseSolid?.accepted);
    const article = await page.locator('.docs-content').textContent();
    assert(article.includes('updates the button text'));
    assert(!article.includes('written here in Markdown'));
    assert(!article.includes('An HTML comment marks'));
    const footer = page.locator('footer').getByRole('link', {name: 'Project README', exact: true});
    assert.equal(await footer.getAttribute('href'), '/readme');
    await footer.click();
    await page.waitForURL(origin + '/readme');
    assert.equal(await page.title(), 'Gandr / Project README');
    assert.equal(await page.locator('article table').count(), 5);
    assert.equal(await page.locator('article th').count(), 11);
    assert.equal(await page.locator('article tr').count(), 92);
    assert.equal(await page.locator('article table').first().locator('th').first().innerText(), 'Reference');
    const runtime = page.locator('article table').filter({hasText: 'Signal'}).filter({hasText: 'Stream'}).first();
    assert(await runtime.getByRole('cell', {name: 'Signal', exact: true}).isVisible());
    assert(await page.locator('article a[href="/learn/installation"]').count() > 0);
    for (const width of [1440, 390]) {
      await page.setViewportSize({width, height: 1000});
      assert(await page.evaluate(() => document.documentElement.scrollWidth <= innerWidth + 1));
    }
    await page.screenshot({path: `${output}/${name}-readme.png`, fullPage: false});
    await page.getByRole('link', {name: 'View Markdown source', exact: true}).click();
    const source = page.locator('.source-input').first().locator('pre code');
    assert.equal(await source.textContent(), readFileSync('README.md', 'utf8'));
    assert.deepEqual(errors, []);
    reports.push({engine: name, tables: 5, responsive: true, exactSource: true, readerCopy: true});
  } finally { await browser.close(); }
}
writeFileSync(`${output}/browser-proof.json`, JSON.stringify({reports, listenerStarted: false, fullSuiteRun: false}, null, 2) + '\n');
console.log('PASS readable README and source navigation in Chromium and Firefox');

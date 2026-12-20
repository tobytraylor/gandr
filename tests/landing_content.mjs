import assert from 'node:assert/strict';
import {existsSync, mkdirSync, readdirSync, writeFileSync} from 'node:fs';
import os from 'node:os';
import path from 'node:path';
import {chromium, firefox} from 'playwright';
import {testPort} from './ports.mjs';

const origin = process.env.GANDR_SITE_ORIGIN ?? 'http://127.0.0.1:5575';
testPort(new URL(origin).port, 5575);
const output = 'build/landing-refresh';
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
let destinations;
for (const [name, type] of [['chromium', chromium], ['firefox', firefox]]) {
  const browser = await type.launch({headless: true, executablePath: executable(name, type)});
  try {
    const page = await browser.newPage({viewport: {width: 1440, height: 1000}, reducedMotion: 'reduce'});
    const errors = [];
    page.on('pageerror', error => errors.push(error.message));
    await page.goto(origin + '/');
    await page.waitForFunction(() => globalThis.gooseSolid?.accepted);
    const samples = page.locator('.hero-actions').getByRole('link', {name: 'Explore samples'});
    assert.equal(await samples.getAttribute('href'), '/samples/todo');
    assert.deepEqual(await page.locator('#explore .progress-list > a').evaluateAll(nodes => nodes.map(node => node.getAttribute('href'))), ['/learn', '/reference', '/samples/todo', '/extensions']);
    assert.deepEqual(await page.locator('.influence-links strong').allTextContents(), ['Goose', 'SolidJS 2', 'Leptos', 'Qwik', 'Par']);
    assert.equal(await page.locator('.get-started a').getAttribute('href'), '/learn/quick-start');
    const copy = await page.locator('main').textContent();
    for (const stale of ['See it run', 'the next compiler step', 'Full async GSX, production HTTP', 'Working prototype', 'Runtime prototype', 'Honest edges.']) {
      assert(!copy.includes(stale), stale);
    }
    const links = await page.locator('.foundation-strip').evaluate(strip => {
      const links = new Set();
      for (let node = strip.nextElementSibling; node; node = node.nextElementSibling) {
        for (const link of node.querySelectorAll('a[href^="/"]')) links.add(link.getAttribute('href'));
      }
      return [...links];
    });
    if (!destinations) {
      destinations = [];
      for (const href of links) {
        assert(!href.includes('#'), `use a current page destination: ${href}`);
        const response = await fetch(origin + href);
        assert.equal(response.status, 200, href);
        destinations.push(href);
        await response.arrayBuffer();
      }
    }
    await samples.click();
    await page.waitForURL(origin + '/samples/todo');
    assert.match(await page.title(), /todo/i);
    await page.goBack();
    await page.waitForURL(origin + '/');
    await page.waitForFunction(() => globalThis.gooseSolid?.accepted);
    const counter = page.locator('.showcase .live-preview');
    await counter.getByRole('button', {name: '+1', exact: true}).click();
    assert.match((await counter.textContent()).replace(/\s/g, ''), /1×2=2/);
    for (const width of [1440, 1024, 390]) {
      await page.setViewportSize({width, height: 1000});
      assert(await page.evaluate(() => document.documentElement.scrollWidth <= innerWidth + 1), `${name}: ${width}`);
    }
    await page.setViewportSize({width: 1440, height: 1000});
    await page.locator('#explore').scrollIntoViewIfNeeded();
    await page.screenshot({path: `${output}/${name}-explore.png`});
    assert.deepEqual(errors, []);
    reports.push({engine: name, samplesNavigation: true, backAndCounter: true, currentContent: true, responsiveWidths: [1440, 1024, 390]});
  } finally { await browser.close(); }
}
writeFileSync(`${output}/browser-proof.json`, JSON.stringify({reports, destinations, listenerStarted: false, fullSuiteRun: false}, null, 2) + '\n');
console.log(`PASS landing content in Chromium and Firefox; ${destinations.length} internal destinations resolve`);

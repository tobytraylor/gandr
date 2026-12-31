// Focused landing feature-block and scroll presentation check.
import assert from 'node:assert/strict';
import {chromium, firefox} from 'playwright';
import {existsSync, mkdirSync, readFileSync, readdirSync, writeFileSync} from 'node:fs';
import os from 'node:os';
import path from 'node:path';
import {testPort} from './ports.mjs';

const origin = process.env.GANDR_SITE_ORIGIN ?? 'http://127.0.0.1:5575';
testPort(new URL(origin).port, 5575);
const out = 'build/landing-scroll';
mkdirSync(out, {recursive: true});
function executable(name, type) {
  if (existsSync(type.executablePath())) return type.executablePath();
  const cache = path.join(os.homedir(), '.cache/ms-playwright');
  for (const entry of readdirSync(cache).filter(x => x.startsWith(name === 'chromium' ? 'chromium_headless_shell-' : 'firefox-')).sort().reverse()) {
    const file = path.join(cache, entry, name === 'chromium' ? 'chrome-headless-shell-linux64/chrome-headless-shell' : 'firefox/firefox');
    if (existsSync(file)) return file;
  }
  throw Error('Missing browser: ' + name);
}
const reports = [];
for (const [name, type] of [['chromium', chromium], ['firefox', firefox]]) {
  const browser = await type.launch({headless: true, executablePath: executable(name, type)});
  try {
    const page = await browser.newPage({viewport: {width: 1440, height: 1000}});
    const errors = [];
    page.on('pageerror', error => errors.push(error.message));
    await page.goto(origin + '/');
    await page.waitForFunction(() => globalThis.gooseSolid?.accepted);
    const hero = page.locator('.hero-features');
    const blocks = hero.locator('.hero-feature-block');
    assert.equal(await hero.locator('.hero-feature-slide').count(), 0);
    assert.equal(await hero.locator('.hero-feature-controls').count(), 0);
    assert.equal(await blocks.count(), 8);
    assert.equal(await hero.locator('#feature-memory-visual').count(), 1);
    for (let index = 0; index < await blocks.count(); index++) {
      await blocks.nth(index).scrollIntoViewIfNeeded();
      await page.waitForFunction(i => document.querySelectorAll('.hero-feature-block')[i].dataset.featureState === 'visible', index);
    }
    assert.equal(await page.locator('h1').count(), 1);
    assert.equal(await page.locator('script[src="/document-clock.js"]').count(), 0);
    assert.equal(await hero.locator('#doc-derived-example').textContent(), readFileSync('website/snippets/Derived.gsx', 'utf8'));
    assert.equal(await hero.locator('#doc-async-memo-effect').textContent(), readFileSync('website/snippets/AsyncMemoEffect.gsx', 'utf8'));
    const memory = hero.locator('#feature-memory-visual');
    await memory.scrollIntoViewIfNeeded();
    await page.waitForFunction(() => document.querySelector('#feature-memory-visual').dataset.graphicsState === 'ready');
    assert.equal(await memory.locator('svg').count(), 1);
    assert((await memory.boundingBox()).height >= 420);
    if (name === 'chromium') await page.screenshot({path: out + '/memory-desktop.png'});
    assert(await page.evaluate(() => document.documentElement.scrollWidth <= innerWidth + 1));
    assert.match(await hero.textContent(), /Designed for LLM coding agents/);
    const counter = page.locator('.showcase .live-preview');
    await counter.getByRole('button', {name: '+1', exact: true}).click();
    await counter.getByRole('button', {name: '+1', exact: true}).click();
    assert.match((await counter.textContent()).replace(/\s/g, ''), /2×2=4/);
    assert.deepEqual(errors, []);
    const reduced = await browser.newContext({reducedMotion: 'reduce', viewport: {width: 390, height: 844}});
    try {
      const quiet = await reduced.newPage();
      await quiet.goto(origin + '/');
      await quiet.waitForFunction(() => globalThis.gooseSolid?.accepted);
      assert.equal(await quiet.locator('.hero-feature-block').first().evaluate(node => getComputedStyle(node).opacity), '1');
      assert(await quiet.evaluate(() => document.documentElement.scrollWidth <= innerWidth + 1));
      await quiet.locator('#feature-memory-visual').scrollIntoViewIfNeeded();
      await quiet.waitForFunction(() => document.querySelector('#feature-memory-visual').dataset.graphicsState === 'ready');
      const scene = quiet.locator('#feature-memory-visual [data-arena="0"]');
      const still = await scene.innerHTML();
      await quiet.waitForTimeout(100);
      assert.equal(await scene.innerHTML(), still, 'reduced-motion memory scene remains static');
      if (name === 'chromium') await quiet.screenshot({path: out + '/memory-mobile.png'});
    } finally { await reduced.close(); }
    const staticContext = await browser.newContext({javaScriptEnabled: false});
    try {
      const staticPage = await staticContext.newPage();
      await staticPage.goto(origin + '/');
      assert.equal(await staticPage.locator('.hero-feature-block').count(), 8);
      assert.equal(await staticPage.locator('.hero-feature-block').last().evaluate(node => getComputedStyle(node).opacity), '1');
    } finally { await staticContext.close(); }
    reports.push({engine: name, noJavaScriptReading: true, memoryIllustration: true, sourceFidelity: true, blocks: await blocks.count(), carousel: false, scrollReveal: true, reducedMotion: true, counterRetained: true});
  } finally { await browser.close(); }
}
console.log(JSON.stringify({reports}));

writeFileSync(out + '/browser-proof.json', JSON.stringify({reports, fullSuiteRun: false}, null, 2) + '\n');

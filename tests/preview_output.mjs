import assert from 'node:assert/strict';
import {existsSync, mkdirSync, readdirSync, writeFileSync} from 'node:fs';
import os from 'node:os';
import path from 'node:path';
import {chromium, firefox} from 'playwright';
import {testPort} from './ports.mjs';

const origin = process.env.GANDR_SITE_ORIGIN ?? 'http://127.0.0.1:5575';
testPort(new URL(origin).port, 5575);
const output = 'build/preview-output';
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
    page.on('pageerror', error => {
      errors.push(error.message);
      console.error(`${name} ${page.url()}\n${error.stack}`);
    });
    assert.equal((await page.goto(origin + '/reference/effect')).status(), 200);
    const player = page.locator('[data-example-player="ExampleStringEffectsSource"]');
    await player.getByRole('button', {name: 'Preview', exact: true}).click();
    const frame = player.frameLocator('iframe');
    const code = player.locator('.example-live-output code');
    const waitOutput = text => page.waitForFunction(text => document.querySelector('[data-example-player="ExampleStringEffectsSource"] .example-live-output code')?.textContent === text, text);
    await waitOutput('topic=alpha\n');
    assert.equal(await player.locator('iframe').getAttribute('data-gandr-capture-output'), 'true');
    assert.equal(await player.getByRole('heading', {name: 'Output', exact: true}).count(), 1);
    assert.equal(await player.locator('.example-preview-host > .example-live-output').count(), 0);
    assert.equal(await player.locator('.example-preview-host + .example-live-output').count(), 1);
    await frame.getByRole('button', {name: 'Set beta', exact: true}).click();
    await waitOutput('topic=alpha\ntopic=beta\n');
    await frame.getByRole('button', {name: 'Set beta', exact: true}).click();
    await frame.locator('p').evaluate(() => new Promise(resolve => requestAnimationFrame(resolve)));
    assert.equal(await code.textContent(), 'topic=alpha\ntopic=beta\n');
    await player.getByRole('button', {name: 'Clear', exact: true}).click();
    assert.equal(await code.textContent(), '');
    assert.equal(await frame.locator('p').innerText(), 'beta');
    await frame.getByRole('button', {name: 'Set alpha', exact: true}).click();
    await waitOutput('topic=alpha\n');
    await player.getByRole('button', {name: 'Code', exact: true}).click();
    await player.getByRole('button', {name: 'Preview', exact: true}).click();
    assert.equal(await code.textContent(), 'topic=alpha\n');
    assert.equal(await player.locator('.example-live-output').count(), 1);
    await player.locator('.example-live-output').scrollIntoViewIfNeeded();
    await page.screenshot({path: `${output}/${name}-output.png`});
    await page.setViewportSize({width: 390, height: 900});
    assert(await page.evaluate(() => document.documentElement.scrollWidth <= innerWidth + 1));

    await page.goto(origin + '/learn/by-example');
    const introCounter = page.locator('[data-example-player="ExampleIntroCounterSource"]');
    await introCounter.getByRole('button', {name: 'Preview', exact: true}).click();
    await introCounter.frameLocator('iframe').getByRole('button', {name: '+1', exact: true}).waitFor();
    assert.equal(await introCounter.locator('.example-live-output').count(), 0);
    await page.goto(origin + '/learn/first-component');
    const quiet = page.locator('[data-example-player="DocBlock_first_counterSource"]');
    await quiet.getByRole('button', {name: 'Preview', exact: true}).click();
    await quiet.frameLocator('iframe').getByRole('button', {name: 'Clicked 0 times', exact: true}).click();
    await quiet.frameLocator('iframe').getByRole('button', {name: 'Clicked 1 times', exact: true}).waitFor();
    assert.equal(await quiet.locator('.example-live-output').count(), 0);
    assert.equal(await quiet.locator('.example-preview-host > iframe[data-gandr-capture-output="true"]').count(), 1);
    assert.deepEqual(errors, []);
    reports.push({engine: name, initialEffect: true, liveOutput: true, unchangedSuppression: true,
      clearPreservesState: true, tabRetention: true, quietPreview: true, markdownPreview: true, mobile: true});
  } finally { await browser.close(); }
}
writeFileSync(`${output}/browser-proof.json`, JSON.stringify({reports, listenerStarted: false, fullSuiteRun: false}, null, 2) + '\n');
console.log('PASS initial/live effect output, Clear, retained tabs and quiet previews in Chromium and Firefox');

import assert from 'node:assert/strict';
import {mkdirSync, writeFileSync} from 'node:fs';
import {chromium, firefox} from 'playwright';

// B274's browser proof is intentionally separate from the native/Wasm build:
// the route is supplied by the reactor once the example is registered.
const origin = process.env.GANDR_SITE_URL || 'http://127.0.0.1:5575';
const reports = [];

for (const [engine, type] of [['chromium', chromium], ['firefox', firefox]]) {
  const browser = await type.launch({headless: true});
  try {
    const page = await browser.newPage();
    const errors = [];
    page.on('pageerror', error => errors.push(error.message));
    await page.goto(`${origin}/async-choice`);
    await page.waitForFunction(() => globalThis.gooseSolid?.accepted === true);

    // Completed SSR must hydrate from the supplied state rather than issue a
    // second confirmation request.
    assert.equal(await page.evaluate(() => gooseSolid.tasks.trace.length), 0,
      'completed choice SSR must not refetch during hydration');
    const message = page.locator('main p').first();
    assert.equal(await message.textContent(), 'basic');

    const select = page.locator('select').first();
    assert.equal(await select.count(), 1, 'choice example must expose a select');
    const radios = page.locator('input[type=radio]');
    assert.equal(await radios.count(), 2, 'choice example must expose two radio options');
    assert.equal(await radios.first().isChecked(), true, 'basic choice starts selected');
    assert.equal(await radios.last().isChecked(), false, 'pro choice starts unselected');
    await select.selectOption('pro');
    await page.waitForFunction(() => document.querySelector('main p')?.textContent === 'pro');
    assert.equal(await message.textContent(), 'pro');
    assert.equal(await radios.last().isChecked(), true, 'select updates the radio group');
    await radios.first().check();
    await page.waitForFunction(() => document.querySelector('main p')?.textContent === 'basic');
    assert.equal(await select.inputValue(), 'basic', 'radio updates the select');
    assert.deepEqual(errors, []);
    reports.push({engine, ssrNoRefetch: true, selectUpdate: true,
      radioOrSelectUpdate: true, errors: errors.length});
    console.log(`B274 ${engine} async choice browser checks passed`);
  } finally {
    await browser.close();
  }
}

mkdirSync('build/away-dec16', {recursive: true});
writeFileSync('build/away-dec16/async-choice-browser.json',
  JSON.stringify({origin, reports, fullSuiteRun: false}, null, 2) + '\n');

// Focused browser check for the package preview. The parent site supplies the
// route; this test intentionally does not create a second JavaScript app.
import assert from 'node:assert/strict';
import {existsSync, readdirSync,readFileSync,writeFileSync} from 'node:fs';
import {createHash} from 'node:crypto';
import os from 'node:os';
import path from 'node:path';
import {chromium, firefox} from 'playwright';

const url = process.env.GANDR_UI_URL || 'http://127.0.0.1:5575/ui-primitives';
const hash=data=>createHash('sha256').update(data).digest('hex');
const manifestBytes=readFileSync('build/packages/ui/build-manifest.json'),manifest=JSON.parse(manifestBytes),reports=[];
for(const[file,digest]of Object.entries(manifest.source))assert.equal(hash(readFileSync(file)),digest,'UI source changed after build: '+file);
function executable(name, type) {
  if (existsSync(type.executablePath())) return type.executablePath();
  const cache = path.join(os.homedir(), '.cache/ms-playwright');
  const prefix = name === 'chromium' ? 'chromium_headless_shell-' : 'firefox-';
  const suffix = name === 'chromium' ? 'chrome-headless-shell-linux64/chrome-headless-shell' : 'firefox/firefox';
  for (const dir of readdirSync(cache).filter(d => d.startsWith(prefix)).sort().reverse()) {
    const candidate = path.join(cache, dir, suffix);
    if (existsSync(candidate)) return candidate;
  }
  throw new Error(`Missing ${name} executable`);
}

for (const [name, type] of [['chromium', chromium], ['firefox', firefox]]) {
  const browser = await type.launch({headless: true, executablePath: executable(name, type)});
  try {
    const page = await browser.newPage();
    await page.goto(url, {waitUntil: 'networkidle'});
    await page.waitForFunction(()=>globalThis.gooseSolid?.accepted);
    assert.equal(await page.evaluate(()=>gooseSolid.metrics.textWrites.length),0);
    const delivered=await page.request.get(new URL('/ui-primitives.wasm',url).href);
    assert.equal(hash(await delivered.body()),manifest.outputs['build/public/ui-primitives.wasm']);
  const buttons = page.locator('button.gandr-button');
  assert.equal(await buttons.count(), 2);
  assert.equal(await buttons.nth(1).isDisabled(), true);
  assert.equal(await page.locator('button[aria-label="Remove"]').count(), 1);
  const progress = page.locator('progress.gandr-progress');
  assert.equal(await progress.count(), 1);
  assert.equal(await progress.getAttribute('value'), '0');
  assert.equal(await progress.getAttribute('max'), '100');
  assert.equal(await progress.getAttribute('aria-label'), 'Activation progress');
  const fields=page.locator('label.gandr-text-field input');
  assert.equal(await fields.count(),2);
  assert.equal(await fields.nth(0).isDisabled(),false);
  assert.equal(await fields.nth(1).isDisabled(),true);
  assert.equal(await fields.nth(0).inputValue(),'Ada');
  await fields.nth(0).fill('東京');
  await page.waitForFunction(() => document.body.textContent.includes('Draft: 東京'));
  assert.equal(await fields.nth(1).inputValue(),'東京');
  assert.equal(await fields.nth(1).isDisabled(),true);
    assert.equal(await page.locator('link[href="/ui-primitives.css"]').count(), 1);
    assert.equal(await page.locator('button.gandr-button').first().evaluate(node => getComputedStyle(node).borderRadius), '7.2px');
    assert.ok(await page.evaluate(async () => (await fetch('/ui-primitives.wasm')).headers.get('content-type')?.includes('application/wasm')));

  await buttons.nth(0).focus();
  await page.keyboard.press('Enter');
  await page.waitForFunction(() => document.body.textContent.includes('Activations: 1'));
  await page.waitForFunction(() => document.querySelector('progress.gandr-progress')?.getAttribute('value') === '10');
  await buttons.nth(0).focus();
  await page.keyboard.press('Space');
  await page.waitForFunction(() => document.body.textContent.includes('Activations: 2'));
    await buttons.nth(1).evaluate(node => node.click());
    assert.equal(await page.locator('text=Activations: 2').count(), 1);
  await page.locator('button[aria-label="Remove"]').click();
  await page.waitForFunction(() => document.body.textContent.includes('Activations: 3'));

  const toggles = page.locator('button.gandr-toggle-button');
  assert.equal(await toggles.count(), 2);
  assert.equal(await toggles.nth(1).isDisabled(), true);
  assert.equal(await toggles.nth(1).getAttribute('aria-pressed'), 'false');
  await toggles.nth(1).evaluate(node => node.click());
  assert.equal(await toggles.nth(1).getAttribute('aria-pressed'), 'false');
  await toggles.nth(0).press('Enter');
  await page.waitForFunction(() => document.querySelector('button.gandr-toggle-button')?.getAttribute('aria-pressed') === 'true');

  const toggleSwitch = page.locator('button.gandr-switch');
  assert.equal(await toggleSwitch.count(), 2);
  assert.equal(await toggleSwitch.nth(1).isDisabled(), true);
  // The shared caller signal was toggled above; disabled state follows props,
  // but its own activation must not change the current checked value.
  assert.equal(await toggleSwitch.nth(1).getAttribute('aria-checked'), 'true');
  await toggleSwitch.nth(1).evaluate(node => node.click());
  assert.equal(await toggleSwitch.nth(1).getAttribute('aria-checked'), 'true');
  assert.equal(await toggleSwitch.nth(0).getAttribute('role'), 'switch');
  assert.equal(await toggleSwitch.nth(0).getAttribute('aria-label'), 'Notifications');
  assert.equal(await toggleSwitch.nth(0).getAttribute('aria-checked'), 'true');
  await toggleSwitch.nth(0).press('Space');
  await page.waitForFunction(() => document.querySelector('button.gandr-switch')?.getAttribute('aria-checked') === 'false');

  const checks = page.locator('label.gandr-checkbox input');
  assert.equal(await checks.count(), 2);
  assert.equal(await checks.nth(0).isChecked(), false);
  assert.equal(await checks.nth(1).isDisabled(), true);
  await checks.nth(0).check();
  await page.waitForFunction(() => document.body.textContent.includes('Accepted: true'));
  assert.equal(await checks.nth(0).isChecked(), true);
  await checks.nth(1).evaluate(node => node.click());
  assert.equal(await checks.nth(1).isChecked(), true);

  const details = page.locator('details.gandr-accordion');
  assert.equal(await details.count(), 1);
  assert.equal(await details.locator('summary').textContent(), 'Details');
  assert.equal(await details.getAttribute('open'), null);
  await details.locator('summary').click();
  assert.notEqual(await details.getAttribute('open'), null);
  await details.locator('summary').press('Enter');
  assert.equal(await details.getAttribute('open'), null);
    const report={engine: name, url, checks: ['keyboard Enter/Space', 'disabled button', 'typed callback update', 'accessible icon label', 'native accordion disclosure', 'typed ToggleButton bool callback', 'disabled toggle suppression', 'Switch role/aria-checked', 'native Checkbox bool callback/checked state', 'disabled Checkbox suppression', 'determinate Progress value/max/label and owner update', 'controlled TextField Unicode input/update/disabled behavior', 'CSS and Wasm content types','exact served Wasm and completed resumption']};reports.push(report);console.log(JSON.stringify(report));
  } finally {
    await browser.close();
  }
}
writeFileSync('build/packages/ui/browser-checks.json',JSON.stringify({checks:reports,manifestSha256:hash(manifestBytes),harnessSha256:hash(readFileSync('extensions/ui/tests/browser.mjs')),fullSuiteRun:false},null,2)+'\n');

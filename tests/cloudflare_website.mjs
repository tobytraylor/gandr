import assert from 'node:assert/strict';
import fs from 'node:fs';
import os from 'node:os';
import path from 'node:path';
import { chromium, firefox } from 'playwright';
const origin = process.env.GANDR_CLOUDFLARE_ORIGIN || 'http://127.0.0.1:5590';
function executable(name, type) {
  if (fs.existsSync(type.executablePath())) return type.executablePath();
  const cache = path.join(os.homedir(), '.cache/ms-playwright');
  for (const entry of fs.readdirSync(cache).filter(x => x.startsWith(name === 'chromium' ? 'chromium_headless_shell-' : 'firefox-')).sort().reverse()) {
    const file = path.join(cache, entry, name === 'chromium' ? 'chrome-headless-shell-linux64/chrome-headless-shell' : 'firefox/firefox');
    if (fs.existsSync(file)) return file;
  }
  throw Error('Browser not installed');
}
const checks = [];
for (const [engine, type] of [['chromium', chromium], ['firefox', firefox]]) {
  const browser = await type.launch({ headless: true, executablePath: executable(engine, type) });
  try {
    const page = await browser.newPage({ reducedMotion: 'reduce' });
    const staticResponse = await page.goto(origin + '/learn/concepts/reactivity');
    assert.equal(staticResponse.status(), 200);
    assert.equal(staticResponse.headers()['x-gandr-execution'], undefined, 'static pages bypass the server Worker');
    await page.waitForFunction(() => globalThis.gooseSolid?.accepted);
    checks.push(engine + ': static documentation and browser resumption');
    await page.goto(origin + '/reference/latest');
    assert.equal(await page.getByRole('heading', { name: 'Inspect a pending replacement', exact: true }).count(), 1);
    await page.goto(origin + '/demos/reactive-counter');
    await page.waitForFunction(() => globalThis.gooseSolid?.accepted);
    await page.getByRole('button', { name: 'Increment', exact: true }).click();
    await page.waitForFunction(() => /x = 1/.test(document.getElementById('solid-view').textContent)
      && /x \* 2 = 2/.test(document.getElementById('solid-view').textContent));
    checks.push(engine + ': updated pending reference and live cross-component counter');
    await page.goto(origin + '/learn/examples/auth-application');
    await page.waitForFunction(() => globalThis.gooseSolid?.accepted);
    assert(await page.locator('#example-preview').isDisabled());
    assert.equal(await page.locator('#example-preview').textContent(), 'Code only');
    assert((await page.locator('main').textContent()).includes('Code-only on this deployment'));
    assert(await page.locator('#example-code').isEnabled());
    checks.push(engine + ': native-only auth clearly Code-only, source retained');
    await page.goto(origin + '/server-functions');
    await page.waitForFunction(() => globalThis.gooseSolid?.accepted);
    assert.equal(await page.evaluate(() => gooseSolid.tasks.trace.length), 0, 'static snapshot resumes without refetch');
    const rpc = page.waitForResponse(r => r.url().includes('/_gsx/rpc/') && r.request().method() === 'POST');
    await page.getByRole('button', { name: 'Next input', exact: true }).click();
    const response = await rpc;
    assert.equal(response.status(), 200);
    assert.equal(response.headers()['x-gandr-execution'], 'server-wasm');
    await page.waitForFunction(() => gooseSolid.exports.read(0) === 18n && gooseSolid.tasks.pending() === 0);
    checks.push(engine + ': resumed browser invokes actual server-Wasm typed RPC');
    await page.goto(origin + '/server-actions');
    await page.waitForFunction(() => globalThis.gooseSolid?.accepted);
    await page.getByLabel('Name', { exact: true }).fill('Cloudflare preview');
    await page.getByRole('button', { name: 'Save on server', exact: true }).click();
    await page.waitForFunction(() => /Last confirmed revision:\s*[1-9]/.test(document.getElementById('solid-view').textContent));
    checks.push(engine + ': real generated server action, ephemeral Goose backend');
    await page.goto(origin + '/apps/dashboard');
    await page.waitForFunction(() => globalThis.gooseSolid?.accepted);
    await page.getByRole('button', { name: 'Update other panels', exact: true }).click();
    await page.waitForFunction(() => gooseSolid.tasks.trace.length >= 6 && gooseSolid.tasks.pending() === 0);
    assert(await page.evaluate(() => gooseSolid.tasks.trace.every(t => t.accepted === true)));
    assert.equal(await page.getByRole('alert').count(), 0);
    checks.push(engine + ': six concurrent dashboard calls finish in actual Wasm');
    await page.goto(origin + '/demos/compiler-streaming');
    await page.waitForFunction(() => globalThis.gooseSolid?.accepted);
    assert.equal(await page.locator('template[data-region]').count(), 0);
    assert.equal(await page.evaluate(() => gooseSolid.tasks.trace.length), 0);
    checks.push(engine + ': streamed patches complete and the client resumes without refetch');
  } finally { await browser.close(); }
}
fs.mkdirSync('build/cloudflare', { recursive: true });
fs.writeFileSync('build/cloudflare/website-proof.json', JSON.stringify({ origin, checks, passed: true }, null, 2) + '\n');
console.log('PASS Cloudflare website:', checks.length, 'browser observations');

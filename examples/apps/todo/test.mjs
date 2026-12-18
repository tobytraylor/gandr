import { chromium } from 'playwright';
import { spawn } from 'node:child_process';
import assert from 'node:assert/strict';

const server = spawn('python3', ['examples/apps/todo/serve.py'], { stdio: 'ignore' });
const browser = await chromium.launch({ headless: true, executablePath: process.env.PLAYWRIGHT_CHROMIUM || chromium.executablePath() });
try {
  const context = await browser.newContext();
  const page = await context.newPage();
  await page.goto('http://127.0.0.1:5590/', { waitUntil: 'networkidle' });
  await page.locator('#new-title').fill('first task');
  await page.getByRole('button', { name: 'Add' }).click();
  await assertEventually(async () => (await page.locator('li').count()) === 1);
  assert.equal(await page.locator('li input').first().inputValue(), 'first task');
  await page.locator('li button').first().click();
  await page.getByRole('button', { name: 'Completed', exact: true }).click();
  await assertEventually(async () => (await page.locator('li').first().isVisible()));
  const second = await context.newPage();
  await second.goto('http://127.0.0.1:5590/', { waitUntil: 'networkidle' });
  await assertEventually(async () => (await second.locator('li').count()) === 1);
  assert.equal(await second.locator('li input').first().inputValue(), 'first task');
  await second.getByRole('button', { name: 'Delete' }).click();
  await assertEventually(async () => (await second.locator('li').count()) === 0);
  console.log('todo browser interaction/persistence: ok');
} finally {
  await browser.close();
  server.kill('SIGTERM');
}

async function assertEventually(check) {
  const deadline = Date.now() + 3000;
  while (Date.now() < deadline) { if (await check()) return; await new Promise(resolve => setTimeout(resolve, 25)); }
  assert.fail('condition did not become true');
}

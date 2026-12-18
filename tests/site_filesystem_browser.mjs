import { chromium } from 'playwright';
import { existsSync, readdirSync } from 'node:fs';
import { homedir } from 'node:os';
import { join } from 'node:path';

function executable() {
  const cache = join(homedir(), '.cache/ms-playwright');
  const dirs = readdirSync(cache).filter(d => d.startsWith('chromium_headless_shell-')).sort().reverse();
  for (const d of dirs) {
    const file = join(cache, d, 'chrome-headless-shell-linux64/chrome-headless-shell');
    if (existsSync(file)) return file;
  }
  throw new Error('Chromium headless shell not installed');
}
const browser = await chromium.launch({ headless: true, executablePath: executable() });
const page = await browser.newPage();
await page.goto('http://127.0.0.1:5590/counter', { waitUntil: 'networkidle' });
if (await page.locator('[data-count]').innerText() !== '0') throw new Error('initial counter mismatch');
await page.getByRole('button', { name: 'Increment' }).click();
await page.waitForFunction(() => document.querySelector('[data-count]')?.innerText === '1');
console.log('filesystem-site counter browser proof passed');
await browser.close();

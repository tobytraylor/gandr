import assert from 'node:assert/strict';
import {existsSync, readdirSync, writeFileSync} from 'node:fs';
import {spawn} from 'node:child_process';
import os from 'node:os';
import path from 'node:path';
import {fileURLToPath} from 'node:url';
import {chromium, firefox} from 'playwright';

const root = fileURLToPath(new URL('../', import.meta.url));
const proof = path.join(root, 'build/consumer-build-review/proof-app');
const checks = [];

function executable(name, type) {
  if (existsSync(type.executablePath())) return type.executablePath();
  const cache = path.join(os.homedir(), '.cache/ms-playwright');
  if (!existsSync(cache)) return undefined;
  for (const directory of readdirSync(cache).filter(item => item.startsWith(name === 'chromium' ? 'chromium_headless_shell-' : 'firefox-')).sort().reverse()) {
    const candidate = path.join(cache, directory, name === 'chromium' ? 'chrome-headless-shell-linux64/chrome-headless-shell' : 'firefox/firefox');
    if (existsSync(candidate)) return candidate;
  }
  return undefined;
}

assert(existsSync(path.join(proof, 'native')), 'run tests/consumer_build.py first');
const server = spawn(path.join(proof, 'native'), ['5590'], {cwd: proof, stdio: ['ignore', 'pipe', 'pipe']});
try {
  for (const [name, type] of [['chromium', chromium], ['firefox', firefox]]) {
    const browser = await type.launch({headless: true, executablePath: executable(name, type)});
    try {
      const page = await browser.newPage();
      let response;
      for (let attempt = 0; attempt < 40; attempt++) {
        try { response = await page.goto('http://127.0.0.1:5590/', {waitUntil: 'domcontentloaded', timeout: 300}); break; }
        catch { await new Promise(resolve => setTimeout(resolve, 50)); }
      }
      assert(response && response.status() === 200);
      const button = page.getByRole('button');
      assert.match(await button.innerText(), /Count:\s*2/);
      assert.match(await button.innerText(), /Doubled:\s*4/);
      await button.click();
      await page.waitForFunction(() => document.querySelector('button')?.textContent.includes('Count: 3'));
      assert.match(await button.innerText(), /Doubled:\s*6/);
      checks.push({browser: name, status: 'passed', behavior: 'Counter 2→3 and doubled 4→6'});
    } finally {
      await browser.close();
    }
  }
} finally {
  server.kill('SIGTERM');
  await new Promise(resolve => server.once('exit', resolve));
}
const report = {version: 1, profile: 'resumable', proofApp: 'build/consumer-build-review/proof-app', checks};
writeFileSync(path.join(root, 'build/consumer-build-review/browser-checks.json'), JSON.stringify(report, null, 2) + '\n');
console.log(`${checks.length} consumer build browser checks passed`);

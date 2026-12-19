// Focused B120 proof: restart the native dev host on the same port after a
// formula edit and retain the live scalar source value in Chromium/Firefox.
import assert from 'node:assert/strict';
import { spawn } from 'node:child_process';
import { readFile, writeFile } from 'node:fs/promises';
import { chromium, firefox } from 'playwright';

const root = new URL('../build/away-dec16/dev-consumer/', import.meta.url).pathname;
const repo = new URL('../', import.meta.url).pathname;
const port = 5582;
const env = { ...process.env, GOOSE_HOME: `${repo}.goose-home`, GANDR_DEV_MODE: '1', GANDR_DEV_STATE: '1', GANDR_DEV_CSS: `${root}app.css` };
const nativePath = `${root}build/gandr/native`;
const sourcePath = `${root}src/App.gsx`;
const original = await readFile(sourcePath, 'utf8');
let server;
let serverLog = '';
const start = () => {
  serverLog = '';
  server = spawn(nativePath, [String(port)], { cwd: `${root}build/gandr`, env, stdio: ['ignore', 'pipe', 'pipe'] });
  for (const stream of [server.stdout, server.stderr]) { stream.setEncoding('utf8'); stream.on('data', chunk => { serverLog += chunk; }); }
  server.on('error', error => { serverLog += `spawn-error:${error}\n`; });
};
const stop = async () => {
  if (!server || server.exitCode !== null || server.signalCode !== null) return;
  server.kill('SIGTERM');
  await new Promise(resolve => { const timer = setTimeout(resolve, 3000); server.once('exit', () => { clearTimeout(timer); resolve(); }); });
};
const waitReady = async () => {
  for (let i = 0; i < 100; i++) {
    if (server.exitCode !== null || server.signalCode !== null) throw new Error(`dev host exited code=${server.exitCode} signal=${server.signalCode}: ${serverLog}`);
    if (serverLog.includes('Gandr application on http://127.0.0.1:')) return;
    await new Promise(resolve => setTimeout(resolve, 50));
  }
  throw new Error(`dev host did not announce startup code=${server.exitCode} signal=${server.signalCode}: ${serverLog}`);
};
const revision = async () => (await (await fetch(`http://127.0.0.1:${port}/__gandr_dev/app-revision`)).text()).trim();
const build = async () => { const child = spawn(`${repo}build/gandr`, ['build-goose'], { cwd: repo, env: { ...env, GANDR_PROJECT_ROOT: root, GANDR_REPO_ROOT: repo, GANDR_GSXC: `${repo}build/gsxc`, GANDR_GOOSE: `${repo}.tools/goose-v2026.6-linux-x64/goose`, GANDR_WASM: `${repo}.tools/goose-to-wasm-v2026.6-10-linux-x64/bin/goosew`, GANDR_NATIVE_STDLIB: `${repo}.tools/goose-v2026.6-linux-x64/stdlib`, GANDR_WASM_STDLIB: `${repo}.tools/goose-to-wasm-v2026.6-10-linux-x64/stdlib-web`, GANDR_CC: '/usr/bin/gcc' }, stdio: 'ignore' }); await new Promise((resolve, reject) => { child.once('exit', code => code === 0 ? resolve() : reject(new Error(`build failed: ${code}`))); }); };
try {
  await writeFile(sourcePath, original); await build(); start(); await waitReady(); console.log(`initial revision=${await revision()}`);
  for (const [name, engine, multiplier] of [['chromium', chromium, 3], ['firefox', firefox, 4]]) {
    const browser = await engine.launch({ headless: true });
    try {
      const page = await browser.newPage(); const pageErrors = []; const consoleErrors = []; page.on('pageerror', error => pageErrors.push(String(error))); page.on('console', message => { if (message.type() === 'error') consoleErrors.push(message.text()); }); await page.goto(`http://127.0.0.1:${port}/`, { waitUntil: 'domcontentloaded' });
      for (let i = 0; i < 7; i++) await page.locator('[data-gs-click]').click();
      assert.match(await page.locator('#solid-view').innerText(), /Count: 7/);
      await stop();
      await writeFile(sourcePath, original.replace('count * 2', `count * ${multiplier}`));
      await build(); await new Promise(resolve => setTimeout(resolve, 300)); start(); await waitReady(); console.log(`replacement revision=${await revision()}`);
      try { await page.waitForFunction(expected => document.querySelector('#solid-view')?.textContent.includes(String(expected)), 7 * multiplier, { timeout: 10000 }); } catch (error) { console.error(`${name}: ${error}; text=${await page.locator('#solid-view').innerText()}; errors=${pageErrors.join('|')}; console=${consoleErrors.join('|')}; child=${server.exitCode}/${server.signalCode}; log=${serverLog}`); throw error; }
      assert.match(await page.locator('#solid-view').innerText(), /Count: 7/);
      assert.match(await page.locator('#solid-view').innerText(), new RegExp(String(7 * multiplier)));
      await page.locator('[data-gs-click]').click();
      assert.match(await page.locator('#solid-view').innerText(), /Count: 8/);
      assert.match(await page.locator('#solid-view').innerText(), new RegExp(String(8 * multiplier)));
      console.log(`${name}: state-preserving replacement passed`);
    } finally { await browser.close(); if (server?.exitCode === null) await stop(); }
    // Rebuild the original before the next engine.
    await writeFile(sourcePath, original); await build(); await new Promise(resolve => setTimeout(resolve, 300)); start(); await waitReady();
  }
} finally { await writeFile(sourcePath, original); if (server?.exitCode === null) await stop(); }

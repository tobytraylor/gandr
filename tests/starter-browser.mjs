// B082 browser receipt: run the generated native host and verify SSR/resumption.
import { spawn } from 'node:child_process';
import { readFile, writeFile, mkdir, copyFile } from 'node:fs/promises';
import { existsSync, readdirSync } from 'node:fs';
import os from 'node:os';
import path from 'node:path';
import { createHash } from 'node:crypto';
import { chromium, firefox } from 'playwright';

const project = process.argv[2];
if (!project) throw new Error('usage: node tests/starter-browser.mjs PROJECT');
const repo = new URL('../', import.meta.url);
const native = `${project}/build/gandr/native`;
const ports = JSON.parse(await readFile(new URL('../config/ports.json', import.meta.url)));
const port = ports.development?.alternate;
if (!Number.isInteger(port) || port < 5575 || port > 5599) throw new Error('configured alternate development port is outside the Gandr block');
try {
  if ((await fetch(`http://127.0.0.1:${port}/health`)).ok) throw new Error(`reserved test port ${port} is already serving a host`);
} catch (error) {
  if (error?.message?.includes('already serving')) throw error;
}
const child = spawn(native, [String(port)], { cwd: `${project}/build/gandr`, stdio: ['ignore', 'pipe', 'pipe'] });
let childError = '';
child.stderr.setEncoding('utf8');
child.stderr.on('data', chunk => { childError += chunk; });
const digest = async path => createHash('sha256').update(await readFile(path)).digest('hex');
const stop = async () => {
  if (child.exitCode !== null || child.signalCode !== null) return;
  child.kill('SIGTERM');
  await Promise.race([
    new Promise(resolve => child.once('exit', resolve)),
    new Promise(resolve => setTimeout(() => { if (child.exitCode === null) child.kill('SIGKILL'); resolve(); }, 1500)),
  ]);
};
try {
  let ready = false; for (let i = 0; i < 80; i++) { try { if ((await fetch(`http://127.0.0.1:${port}/health`)).ok) { ready = true; break; } } catch {} if (child.exitCode !== null) break; await new Promise(r => setTimeout(r, 50)); }
  if (!ready || child.exitCode !== null) throw new Error(`native host did not become ready${childError ? `: ${childError}` : ''}`);
  // The response must contain the completed SSR view before any browser code runs.
  const ssr = await (await fetch(`http://127.0.0.1:${port}/`)).text();
  const ssrText = ssr.replace(/<[^>]*>/g, ' ').replace(/\s+/g, ' ');
  if (!ssrText.includes('Count: 2') || !ssrText.includes('Doubled: 4') || !ssr.includes('id="solid-view"')) throw new Error('SSR response did not contain the completed starter view');
  const checks = [];
  function executable(name, type) {
    if (existsSync(type.executablePath())) return type.executablePath();
    const cache = path.join(os.homedir(), '.cache/ms-playwright');
    for (const entry of readdirSync(cache).filter(x => x.startsWith(name === 'chromium' ? 'chromium_headless_shell-' : 'firefox-')).sort().reverse()) {
      const file = path.join(cache, entry, name === 'chromium' ? 'chrome-headless-shell-linux64/chrome-headless-shell' : 'firefox/firefox');
      if (existsSync(file)) return file;
    }
    throw new Error('Missing browser ' + name);
  }
  for (const [engine, type] of [['chromium', chromium], ['firefox', firefox]]) {
    const browser = await type.launch({ headless: true, executablePath: executable(engine, type) });
    try { const page = await browser.newPage(); const pageErrors = []; page.on('pageerror', error => pageErrors.push(String(error))); await page.goto(`http://127.0.0.1:${port}/`, { waitUntil: 'networkidle' });
      await page.locator('#solid-view button').evaluate(n => { n.__gandrToken = 'retained'; });
      const before = await page.locator('#solid-view').innerText(); if (!before.includes('Count: 2') || !before.includes('Doubled: 4') || !before.includes('Helper: 8')) throw new Error(`${engine}: browser did not begin from SSR state`);
      await page.locator('[data-gs-click]').click();
      const after = await page.locator('#solid-view').innerText(); const sameNode = await page.locator('#solid-view button').evaluate(n => n.__gandrToken === 'retained');
      if (before === after || !after.includes('Count: 3') || !after.includes('Doubled: 6') || !after.includes('Helper: 12') || !sameNode || pageErrors.length) throw new Error(`${engine}: resumption did not retain DOM${pageErrors.length ? ` (${pageErrors.join('; ')})` : ''}`);
      checks.push({ engine, ssr: true, resumed: true, retained_node: true, changed_text: true, page_errors: 0 });
    } finally { await browser.close(); }
  }
  const sourcePath = 'templates/minimal/src/App.gsx';
  const canonical = new URL('../' + sourcePath, import.meta.url);
  const sourceBytes = await readFile(`${project}/src/App.gsx`); const canonicalBytes = await readFile(canonical);
  if (!sourceBytes.equals(canonicalBytes)) throw new Error('starter source differs from canonical scaffold');
  for (const file of ['build.goose', 'src/helpers/math.goose']) {
    if (!(await readFile(`${project}/${file}`)).equals(await readFile(new URL('../templates/minimal/' + file, import.meta.url)))) throw new Error('starter scaffold input differs: ' + file);
  }
  const proof = new URL('../build/example-verification/starter/', import.meta.url); await mkdir(proof, { recursive: true });
  const copies = [['build/gandr/app.wasm', 'app.wasm'], ['build/gandr/application-bridge.js', 'application-bridge.js'], ['build/gandr/vendor/runtime.js', 'vendor-runtime.js'], ['build/gandr/vendor/memory.js', 'vendor-memory.js'], ['build/gandr/vendor/float.js', 'vendor-float.js'], ['build/gandr/vendor/math.js', 'vendor-math.js'], ['build/gandr/vendor/LICENSE', 'vendor-LICENSE'], ['build/gandr/native', 'native']];
  for (const [from, to] of copies) await copyFile(`${project}/${from}`, new URL(to, proof));
  const sha = async path => digest(path);
  const sourceSha256 = await sha(canonical); const artifactPaths = ['app.wasm', 'application-bridge.js', 'vendor-runtime.js', 'vendor-memory.js', 'vendor-float.js', 'vendor-math.js', 'vendor-LICENSE'];
  const tests = checks.map(c => ({ id: `${c.engine}/ssr-resume`, status: 'passed', target: 'starter', profile: 'wasm-browser', sourceSha256 }));
  const artifacts = await Promise.all(artifactPaths.map(async name => ({ path: `build/example-verification/starter/${name}`, sha256: await sha(new URL(name, proof)) })));
  const receipt = { version: 1, examples: [{ id: 'starter', profile: 'wasm-browser', source: { path: sourcePath, sha256: sourceSha256 }, artifacts, host: { path: 'build/example-verification/starter/native', sha256: await sha(new URL('native', proof)) }, harness: { path: 'tests/starter-browser.mjs', sha256: await sha(new URL('./starter-browser.mjs', import.meta.url)) }, requiredTests: [{ id: 'chromium/ssr-resume' }, { id: 'firefox/ssr-resume' }], tests }] };
  await writeFile(new URL('../build/example-verification/starter.json', import.meta.url), JSON.stringify(receipt, null, 2) + '\n'); console.log(JSON.stringify(receipt));
} finally { await stop(); }

// Focused B295 UI-overlay proof. The project is produced by the installed
// tool, then its generated native/Wasm app is exercised on both engines.
import { spawn } from 'node:child_process';
import { readFile, writeFile, mkdir } from 'node:fs/promises';
import { chromium, firefox } from 'playwright';

const project = process.argv[2];
if (!project) throw new Error('usage: node tests/scaffold_ui_browser.mjs PROJECT');
const port = 5590;
const native = `${project}/build/gandr/native`;
const child = spawn(native, [String(port)], { cwd: `${project}/build/gandr`, stdio: ['ignore', 'pipe', 'pipe'] });
let errors = '';
child.stderr.setEncoding('utf8');
child.stderr.on('data', chunk => { errors += chunk; });
const stop = async () => {
  if (child.exitCode !== null) return;
  child.kill('SIGTERM');
  await new Promise(resolve => setTimeout(resolve, 250));
  if (child.exitCode === null) child.kill('SIGKILL');
};
try {
  let ready = false;
  for (let i = 0; i < 80; i++) {
    try { if ((await fetch(`http://127.0.0.1:${port}/health`)).ok) { ready = true; break; } } catch {}
    await new Promise(resolve => setTimeout(resolve, 50));
  }
  if (!ready) throw new Error(`UI scaffold host did not start${errors ? `: ${errors}` : ''}`);
  const checks = [];
  for (const [engine, type] of [['chromium', chromium], ['firefox', firefox]]) {
    const browser = await type.launch({ headless: true });
    try {
      const page = await browser.newPage();
      await page.goto(`http://127.0.0.1:${port}/`, { waitUntil: 'networkidle' });
      const before = await page.locator('#solid-view').innerText();
      await page.locator('button.gandr-button').click();
      const after = await page.locator('#solid-view').innerText();
      if (!before.includes('Activations: 0') || !after.includes('Activations: 1')) throw new Error(`${engine}: UI callback did not update signal`);
      checks.push({ id: `${engine}/button-callback`, status: 'passed', before, after });
    } finally { await browser.close(); }
  }
  const output = { version: 1, profile: 'minimal-with-ui', project, checks };
  await mkdir('build/scaffold-extensions', { recursive: true });
  await writeFile('build/scaffold-extensions/ui-browser.json', JSON.stringify(output, null, 2) + '\n');
  console.log(JSON.stringify(output));
} finally { await stop(); }

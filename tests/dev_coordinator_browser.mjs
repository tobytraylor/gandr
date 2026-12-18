// Real external-project proof for the opt-in scalar development coordinator.
import assert from 'node:assert/strict';
import {createHash} from 'node:crypto';
import {execFileSync, spawn} from 'node:child_process';
import {mkdir, readFile, rm, writeFile} from 'node:fs/promises';
import {fileURLToPath} from 'node:url';
import {chromium} from 'playwright';

const repo = fileURLToPath(new URL('../', import.meta.url));
const root = `${repo}build/b292 dev consumer`;
const source = `${root}/src/App.gsx`, helper = `${root}/helpers/scales.goose`;
const fixture = `${repo}examples/development-reload/`;
const original = await readFile(fixture + 'src/App.gsx', 'utf8');
const originalHelper = await readFile(fixture + 'helpers/scales.goose', 'utf8');
const env = {...process.env, GANDR_DEV_STATE: '1', GANDR_TEST_RESULTS_DIR: 'build'};
const launcher = process.env.GANDR_COORDINATOR_TEST_LAUNCHER || `${repo}scripts/gandr`;
await rm(root, {recursive: true, force: true});
execFileSync(launcher, ['new', root], {cwd: repo, env});
await mkdir(`${root}/helpers`, {recursive: true});
await writeFile(source, original);
await writeFile(helper, originalHelper);
await writeFile(`${root}/app.css`, 'body { color: rgb(20, 20, 20); }\n');
let log = '';
const coordinator = spawn(launcher, ['dev', root], {cwd: repo, env, stdio: ['ignore', 'pipe', 'pipe']});
for (const stream of [coordinator.stdout, coordinator.stderr]) stream.on('data', chunk => { log += chunk; });
const observations = [];
const starts = () => (log.match(/Gandr application on http:/g) || []).length;
const revision = async () => {
  try {
    const response = await fetch('http://127.0.0.1:5590/__gandr_dev/app-revision');
    return response.ok ? (await response.text()).trim() : null;
  } catch { return null; }
};
const waitFor = async (predicate, label, timeout = 45000) => {
  const end = Date.now() + timeout;
  while (Date.now() < end) {
    if (await predicate()) return;
    if (coordinator.exitCode !== null || coordinator.signalCode !== null) break;
    await new Promise(resolve => setTimeout(resolve, 100));
  }
  throw Error(`${label}; coordinator=${coordinator.exitCode}/${coordinator.signalCode}\n${log}`);
};
try {
  await waitFor(async () => starts() === 1 && Boolean(await revision()), 'initial coordinator startup');
  const browser = await chromium.launch({headless: true});
  try {
    const page = await browser.newPage(), errors = [];
    page.on('pageerror', error => errors.push(error.message));
    await page.goto('http://127.0.0.1:5590/');
    await page.waitForFunction(() => globalThis.gooseSolid?.accepted === true);
    for (let i = 0; i < 7; i++) await page.getByRole('button', {name: 'Increment', exact: true}).click();
    const values = async (count, doubled) => {
      await page.waitForFunction(([count, doubled]) => {
        const texts = [...document.querySelectorAll('#solid-view p')].map(node => node.textContent);
        return texts.includes(`Count: ${count}`) && texts.includes(`Doubled: ${doubled}`);
      }, [count, doubled]);
    };
    await values(7, 14);
    let current = await revision(), expected = 14;
    const edit = async (path, text, nextValue, succeeds = true) => {
      const previousLog = log.length;
      await writeFile(path, text);
      if (!succeeds) {
        await waitFor(() => log.slice(previousLog).includes('rebuild failed; retaining current server'), 'failed build must be observed');
        assert.equal(await revision(), current);
        await values(7, expected);
        observations.push('failed build retains backend revision and browser values');
        return;
      }
      await waitFor(async () => { const next = await revision(); return Boolean(next && next !== current); }, 'successful rebuild must restart backend');
      current = await revision(); expected = nextValue;
      await values(7, nextValue);
      observations.push('successful replacement retains count7 and recomputes the exact derived result');
    };
    await edit(source, original.replace('count * 2', 'count * 3'), 21);
    await edit(source, 'fn App() {', 0, false);
    await edit(source, original.replace('count * 2', 'count * 4'), 28);
    await edit(source, original.replace('count * 2', 'count * 5').replace('<section>', '<section><h2>Updated</h2>'), 35);
    await edit(source, 'fn App() {', 0, false);
    await edit(source, original.replace('count * 2', 'count * 6'), 42);
    await edit(helper, originalHelper.replace('return value;', 'return value + 1;'), 43);
    await edit(helper, 'namespace scales; fn identity(', 0, false);
    await edit(helper, originalHelper.replace('return value;', 'return value + 2;'), 44);
    const beforeCss = starts();
    await writeFile(`${root}/app.css`, 'body { color: rgb(1, 2, 3); }\n');
    await page.waitForFunction(() => getComputedStyle(document.body).color === 'rgb(1, 2, 3)');
    await new Promise(resolve => setTimeout(resolve, 800));
    assert.equal(starts(), beforeCss, 'CSS refresh must not restart the backend');
    assert.equal(await revision(), current);
    observations.push('CSS refresh does not restart the backend');
    await page.getByRole('button', {name: 'Increment', exact: true}).click();
    await values(8, 50);
    assert.deepEqual(errors, []);
    observations.push('one final click increments once after repeated replacements');
  } finally { await browser.close(); }
} finally {
  coordinator.kill('SIGTERM');
  await Promise.race([new Promise(resolve => coordinator.once('exit', resolve)), new Promise(resolve => setTimeout(resolve, 5000))]);
  await mkdir(`${repo}build/three-hour-dec16`, {recursive: true});
  await writeFile(`${repo}build/three-hour-dec16/dev-coordinator.log`, log);
}
const files = ['packages/cli/gandr.goose', 'packages/cli/gandr_exec.c', 'scripts/gandr', 'tests/dev_coordinator_browser.mjs', 'examples/development-reload/src/App.gsx', 'examples/development-reload/helpers/scales.goose'];
const sourceHashes = Object.fromEntries(await Promise.all(files.map(async file => [file, createHash('sha256').update(await readFile(repo + file)).digest('hex')])));
await writeFile(`${repo}build/three-hour-dec16/dev-coordinator.json`, JSON.stringify({engine: 'chromium', status: 'passed', observations, sourceHashes}, null, 2) + '\n');
console.log(`PASS scalar dev coordinator: ${observations.length} browser observations`);

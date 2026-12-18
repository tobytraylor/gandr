// Focused publication checks for the six-worker feature batch.
// This harness consumes an already-running site; it never starts a listener.
import assert from 'node:assert/strict';
import { chromium, firefox } from 'playwright';
import { existsSync, readFileSync, readdirSync, writeFileSync, mkdirSync } from 'node:fs';
import path from 'node:path';
import os from 'node:os';
import { fileURLToPath } from 'node:url';

const root = fileURLToPath(new URL('../', import.meta.url));
const origin = process.env.GANDR_SITE_ORIGIN || 'http://127.0.0.1:5575';
const checks = [];
const read = file => readFileSync(path.join(root, file), 'utf8');

function executable(name, type) {
  if (existsSync(type.executablePath())) return type.executablePath();
  const cache = path.join(os.homedir(), '.cache/ms-playwright');
  const prefix = name === 'chromium' ? 'chromium_headless_shell-' : 'firefox-';
  for (const entry of readdirSync(cache).filter(item => item.startsWith(prefix)).sort().reverse()) {
    const candidate = path.join(cache, entry, name === 'chromium'
      ? 'chrome-headless-shell-linux64/chrome-headless-shell' : 'firefox/firefox');
    if (existsSync(candidate)) return candidate;
  }
  throw new Error(`Missing browser ${name}`);
}

async function sourceCheck(page, route, files) {
  const response = await page.goto(origin + route);
  assert.equal(response.status(), 200, route);
  const href = await page.locator('.nav-source').getAttribute('href');
  assert(href, `${route} has a Source link`);
  await page.goto(origin + href);
  const source = (await page.locator('.source-input pre code').allTextContents()).join('\n');
  for (const file of files) assert(source.includes(read(file)), `${route} source includes ${file}`);
  return source;
}

async function displayedSources(page, files) {
  const blocks = await page.locator('article pre code').allTextContents();
  for (const file of files) assert(blocks.some(text => text.trim() === read(file).trim()), `displayed source matches ${file}`);
}

for (const [name, type] of [['chromium', chromium], ['firefox', firefox]]) {
  const browser = await type.launch({ headless: true, executablePath: executable(name, type) });
  try {
    const page = await browser.newPage({ viewport: { width: 1440, height: 1000 } });
    const errors = [];
    page.on('pageerror', error => errors.push(String(error)));

    let response = await page.goto(origin + '/extensions/prompts');
    assert.equal(response.status(), 200);
    const promptText = (await page.locator('article pre').allTextContents()).join('\n');
    assert(promptText.includes('Name: Ada') && promptText.includes('wasm'), 'prompt output is published');
    await displayedSources(page, ['extensions/prompts/examples/Basic.goose', 'extensions/prompts/examples/Native.goose']);
    await sourceCheck(page, '/extensions/prompts', ['docs/extensions/prompts/index.md']);
    checks.push({ engine: name, check: 'CLI prompt source and buffered terminal output' });

    response = await page.goto(origin + '/learn/building/url-query');
    assert.equal(response.status(), 200);
    assert.match(await page.locator('article').textContent(), /page=3/);
    await displayedSources(page, ['examples/routing/query/Basic.goose']);
    await sourceCheck(page, '/learn/building/url-query', ['docs/learn/building/url-query.md']);
    checks.push({ engine: name, check: 'typed URL query source and expected output' });

    response = await page.goto(origin + '/extensions/database/mutations');
    assert.equal(response.status(), 200);
    const mutationText = await page.locator('article').textContent();
    assert(mutationText.includes('async mutation proof passed'), 'database mutation output is published');
    assert.match(mutationText, /finish.*standalone|request loop.*responsive/s);
    await displayedSources(page, ['extensions/db/async/MutationExample.goose']);
    await sourceCheck(page, '/extensions/database/mutations', ['docs/extensions/database/mutations.md']);
    checks.push({ engine: name, check: 'database mutation source, output and nonblocking finish explanation' });

    response = await page.goto(origin + '/learn/building/shared-helpers');
    assert.equal(response.status(), 200);
    const sharedText = await page.locator('article').textContent();
    assert.match(sharedText, /transitive helpers|detail\.goose/);
    await displayedSources(page, [
      'examples/modules/transitive/App.gsx',
      'examples/modules/transitive/helpers/math.goose',
      'examples/modules/transitive/helpers/detail/detail.goose',
    ]);
    await sourceCheck(page, '/learn/building/shared-helpers', ['docs/learn/building/shared-helpers.md']);
    checks.push({ engine: name, check: 'shared-helper player exposes the three actual source files' });

    response = await page.goto(origin + '/learn/examples/server-enums');
    assert.equal(response.status(), 200);
    assert.match(await page.locator('article').textContent(), /source[- ]only|code[- ]only|no live browser/i);
    assert.equal(await page.locator('article iframe').count(), 0);
    await displayedSources(page, [
      'examples/server_enums/Component.gsx', 'examples/server_enums/Functions.gsx',
      'examples/server_enums/Server.gsx', 'examples/server_enums/messages.goose',
    ]);
    checks.push({ engine: name, check: 'server enum code-only label and four-file source' });

    for (const slug of ['cli-prompts', 'typed-query', 'database-mutations', 'transitive-helpers', 'server-enums']) {
      response = await page.goto(origin + '/learn/examples/' + slug);
      assert.equal(response.status(), 200, slug);
    }
    checks.push({ engine: name, check: 'five newly published examples return HTTP 200' });

    response = await page.goto(origin + '/roadmap');
    assert.equal(response.status(), 200);
    const pending = await page.locator('main').textContent();
    for (const id of ['B303', 'B304', 'B305', 'B306', 'B307', 'B308', 'B309']) assert(!pending.includes(id), `${id} remains on pending roadmap`);
    response = await page.request.get(origin + '/roadmap/implemented');
    assert.equal(response.status(), 404);
    checks.push({ engine: name, check: 'completed B303-B309 are absent from pending roadmap and the archive route is private' });
    assert.deepEqual(errors, []);
  } finally {
    await browser.close();
  }
}

const out = path.join(root, 'build/six-worker/site-report.json');
mkdirSync(path.dirname(out), { recursive: true });
writeFileSync(out, JSON.stringify({ format: 1, origin, checks, fullSuiteRun: false, listenerStarted: false }, null, 2) + '\n');
console.log(`${checks.length} focused six-worker site checks passed`);

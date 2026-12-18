import assert from 'node:assert/strict';
import {mkdirSync, writeFileSync, readFileSync, existsSync, readdirSync} from 'node:fs';
import os from 'node:os';
import {fileURLToPath} from 'node:url';
import {testPort} from './ports.mjs';
import path from 'node:path';
import {chromium, firefox} from 'playwright';

const root = fileURLToPath(new URL('..', import.meta.url));
const origin = process.env.GANDR_SITE_ORIGIN || 'http://127.0.0.1:5575';
testPort(new URL(origin).port, 5575);
const checks = [];
function executable(name, type) {
  if (existsSync(type.executablePath())) return type.executablePath();
  const cache = path.join(os.homedir(), '.cache/ms-playwright');
  for (const entry of readdirSync(cache).filter(x => x.startsWith(name === 'chromium' ? 'chromium_headless_shell-' : 'firefox-')).sort().reverse()) {
    const file = path.join(cache, entry, name === 'chromium' ? 'chrome-headless-shell-linux64/chrome-headless-shell' : 'firefox/firefox');
    if (existsSync(file)) return file;
  }
  throw Error('Missing browser ' + name);
}
const pass = (name, engine) => { checks.push({name, engine}); console.log(`PASS ${engine}: ${name}`); };

async function run(engineName, browserType) {
  const browser = await browserType.launch({headless: true, executablePath: executable(engineName, browserType)});
  try {
    const page = await browser.newPage({viewport: {width: 1280, height: 900}, reducedMotion: 'reduce'});
    const byExample = `${origin}/learn/by-example`;
    const response = await page.goto(byExample);
    assert.equal(response?.status(), 200);
    assert.equal(await page.locator('h1').textContent(), 'Gandr by Example');
    const body = await page.locator('main').textContent();
    assert(body.includes('Goose by example tutorial'));
    assert(body.includes('Counter source'));
    assert(body.includes('Signals source'));
    assert(body.includes('ToDo guide'));
    assert.equal(await page.locator('article a[href="/learn/learning-path"]').count(), 1);
    const codes = await page.locator('article pre code').allTextContents();
    for (const file of ['website/snippets/GooseBasics.goose', 'website/snippets/Counter.gsx', 'examples/async/Parallel.gsx']) assert(codes.includes(readFileSync(path.join(root, file), 'utf8')), file);
    assert(body.includes('answer=42 count=1'));
    assert(await page.locator('#docs-outline a').count() >= 7);
    const headings = await page.locator('article h2').evaluateAll(nodes => nodes.map(n => n.id));
    for (const id of [headings[3], headings[1]]) {
      await page.evaluate(id => {
        const header = document.querySelector('.site-header').getBoundingClientRect();
        scrollTo({top: document.getElementById(id).getBoundingClientRect().top + scrollY - header.bottom - 16, behavior: 'instant'});
      }, id);
      await page.waitForFunction(id => document.querySelector('#docs-outline [aria-current="location"]')?.getAttribute('href') === '#' + id, id);
    }
    for (const link of await page.locator('article a[href^="/learn/"]').all()) {
      const href = await link.getAttribute('href');
      assert.equal((await page.request.get(origin + href)).status(), 200, href);
    }
    pass('Gandr by Example is a complete source-first path with Goose attribution and real examples', engineName);

    await page.waitForFunction(() => globalThis.gooseSolid?.accepted);
    const counter = page.locator('[data-example-player="ExampleIntroCounterSource"]');
    await counter.getByRole('button', {name: 'Preview', exact: true}).click();
    await page.waitForFunction(() => document.querySelector('[data-example-player="ExampleIntroCounterSource"] iframe')?.contentWindow?.gooseSolid?.accepted);
    const preview = page.frameLocator('[data-example-player="ExampleIntroCounterSource"] iframe');
    await preview.getByRole('button', {name: '+1', exact: true}).click();
    await page.waitForFunction(() => document.querySelector('[data-example-player="ExampleIntroCounterSource"] iframe')?.contentDocument?.querySelector('.live-preview strong')?.textContent === '2');
    await counter.getByRole('button', {name: 'Code', exact: true}).click();
    assert.equal(await counter.getByRole('button', {name: 'Code', exact: true}).getAttribute('aria-pressed'), 'true');
    pass('The displayed Counter runs in its preview and returns to the same Code view', engineName);

    await page.goto(`${origin}/learn/learning-path`);
    assert.equal(await page.locator('h1').textContent(), 'A path through Gandr');
    assert.equal(await page.locator('article a[href="/learn/by-example"]').count(), 1);
    assert.equal(await page.locator('article a[href="/learn/goose"]').count(), 1);
    pass('learning path links the compact tour and Goose foundation in order', engineName);

    const source = await page.goto(`${origin}/source/page/learn/by-example`);
    assert.equal(source?.status(), 200);
    const sources = await page.locator('.source-input pre code').allTextContents();
    assert(sources.includes(readFileSync(path.join(root, 'docs/learn/by-example.md'), 'utf8')));
    pass('Source view exposes the authored Markdown for the new guide', engineName);

    await page.goto(`${origin}/learn`);
    assert.equal(await page.locator('.docs-sidebar a[href="/learn/learning-path"]').count(), 1);
    assert.equal(await page.locator('.docs-sidebar a[href="/learn/by-example"]').count(), 1);
    pass('Learn navigation exposes both the path and the source-first tour', engineName);
    const plainContext = await browser.newContext({javaScriptEnabled: false});
    const plain = await plainContext.newPage();
    await plain.goto(byExample);
    assert.equal(await plain.locator('h1').textContent(), 'Gandr by Example');
    assert(await plain.locator('#docs-outline a').count() >= 7);
    assert((await plain.locator('article').textContent()).includes('answer=42 count=1'));
    await plainContext.close();
    pass('Standalone source and terminal output remain readable without JavaScript', engineName);
  } finally {
    await browser.close();
  }
}

await run('chromium', chromium);
await run('firefox', firefox);
mkdirSync(path.join(root, 'build/initial-closeout'), {recursive: true});
writeFileSync(path.join(root, 'build/initial-closeout/docs-browser-checks.json'), JSON.stringify({
  origin, checks, fullSuiteRun: false, serverStarted: false,
  scope: 'B088/B091 Learn structure and Gandr by Example source/navigation proof'
}, null, 2) + '\n');
console.log(`${checks.length} initial documentation close-out checks passed`);

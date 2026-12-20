import assert from 'node:assert/strict';
import {existsSync, mkdirSync, readFileSync, readdirSync, writeFileSync} from 'node:fs';
import {createHash} from 'node:crypto';
import os from 'node:os';
import path from 'node:path';
import {chromium, firefox} from 'playwright';
import {testPort} from './ports.mjs';

const origin = process.env.GANDR_SITE_ORIGIN ?? 'http://127.0.0.1:5575';
testPort(new URL(origin).port, 5575);
const output = 'build/boundaries-concepts';
mkdirSync(output, {recursive: true});
const sourcePath = 'examples/async/LoadingErrored.gsx';
const source = readFileSync(sourcePath, 'utf8');
const documentPath = 'docs/learn/concepts/boundaries.md';
const document = readFileSync(documentPath, 'utf8');
assert.equal(document.match(/```gsx\n([\s\S]*?)```/)[1], source);

function executable(name, type) {
  if (existsSync(type.executablePath())) return type.executablePath();
  const cache = path.join(os.homedir(), '.cache/ms-playwright');
  for (const entry of readdirSync(cache).filter(x => x.startsWith(name === 'chromium' ? 'chromium_headless_shell-' : 'firefox-')).sort().reverse()) {
    const file = path.join(cache, entry, name === 'chromium' ? 'chrome-headless-shell-linux64/chrome-headless-shell' : 'firefox/firefox');
    if (existsSync(file)) return file;
  }
  throw Error(`Missing browser: ${name}`);
}

const reports = [];
for (const [name, type] of [['chromium', chromium], ['firefox', firefox]]) {
  const browser = await type.launch({headless: true, executablePath: executable(name, type)});
  try {
    const page = await browser.newPage({viewport: {width: 1440, height: 1000}, reducedMotion: 'reduce'});
    const errors = [];
    page.on('pageerror', error => errors.push(error.message));
    const response = await page.goto(origin + '/learn/concepts/boundaries');
    assert.equal(response.status(), 200);
    await page.waitForFunction(() => globalThis.gooseSolid?.accepted);
    assert.equal(await page.locator('.docs-content h1').textContent(), 'Boundaries');
    assert.equal(await page.locator('#choose-a-boundary + ul > li').count(), 3);
    assert(!(await page.locator('.docs-content').textContent()).includes('| ---'));
    assert.equal(await page.locator('.docs-sidebar [aria-current="page"]').textContent(), 'Boundaries');
    assert.equal(await page.locator('.docs-next').getAttribute('href'), '/learn/concepts/loading');
    assert.equal(await page.locator('.docs-previous').getAttribute('href'), '/learn/concepts/conditional-children');
    for (const api of ['loading', 'errored', 'reveal']) {
      assert(await page.locator(`.docs-content a[href="/reference/${api}"] code`).count() > 0);
    }
    assert.equal(await page.locator('.docs-content a[href="https://docs.solidjs.com/concepts/boundaries/"]').count(), 1);
    const player = page.locator('[data-example-player="ExampleLoadingErroredSource"]');
    assert.equal(await player.locator('.example-code-panel pre code').textContent(), source);
    await player.getByRole('button', {name: 'Preview', exact: true}).click();
    const frame = player.frameLocator('iframe');
    const sibling = frame.getByRole('heading', {name: 'Panel 13', exact: true}).locator('..');
    await sibling.waitFor();
    await frame.getByRole('button', {name: 'Fail guarded panel', exact: true}).click();
    await frame.getByRole('button', {name: 'Try again', exact: true}).waitFor();
    await sibling.getByRole('button', {name: 'Update local', exact: true}).click();
    await page.waitForFunction(() => {
      const body = document.querySelector('[data-example-player] iframe').contentDocument;
      return [...body.querySelectorAll('article')].some(node => node.querySelector('h3')?.textContent === 'Panel 13' && node.textContent.includes('Local: 1;'));
    });
    await frame.getByRole('button', {name: 'Use working input', exact: true}).click();
    await frame.getByRole('heading', {name: 'Panel 3', exact: true}).waitFor();
    await frame.getByRole('button', {name: 'Try again', exact: true}).waitFor({state: 'hidden'});
    const heading = page.getByRole('heading', {name: 'Reveal: visibility without serial requests', exact: true});
    const id = await heading.getAttribute('id');
    await page.locator(`#docs-outline a[href="#${id}"]`).click();
    await page.waitForFunction(target => document.querySelector('#docs-outline [aria-current="location"]')?.getAttribute('href') === '#' + target, id);
    await page.setViewportSize({width: 390, height: 844});
    assert(await page.evaluate(() => document.documentElement.scrollWidth <= innerWidth + 1));
    assert.deepEqual(errors, []);
    reports.push({engine: name, sourceFidelity: true, navigation: true, apiLinks: true,
      typedFailure: true, independentSibling: true, recovery: true, outline: true, mobile: true});
  } finally { await browser.close(); }
}
const hash = value => createHash('sha256').update(value).digest('hex');
writeFileSync(`${output}/browser-proof.json`, JSON.stringify({reports,
  document: {path: documentPath, sha256: hash(document)},
  example: {path: sourcePath, sha256: hash(source)}, listenerStarted: false, fullSuiteRun: false,
}, null, 2) + '\n');
console.log('PASS Boundaries concepts page in Chromium and Firefox');

import assert from 'node:assert/strict';
import {readFileSync, writeFileSync, mkdirSync} from 'node:fs';
import {chromium, firefox} from 'playwright';
import {routeSourceBytes} from './route_sources.mjs';

const origin = process.env.GANDR_SITE_URL || 'http://127.0.0.1:5575';
const routes = JSON.parse(readFileSync('build/website-source/build/gandr/manifest.json')).routes;
const catalog = JSON.parse(readFileSync('build/site-examples/manifest.json'));
const source = readFileSync('examples/modules/record-args/App.gsx', 'utf8');
const cleanup = readFileSync('examples/reactivity/EffectCleanup.gsx', 'utf8');
const observations = [];

for (const [engine, type] of [['chromium', chromium], ['firefox', firefox]]) {
  const browser = await type.launch({headless: true});
  try {
    const page = await browser.newPage(), errors = [];
    page.on('pageerror', error => errors.push(error.message));
    assert.equal((await page.goto(origin + '/learn/examples/record-arguments')).status(), 200);
    await page.waitForFunction(() => globalThis.gooseSolid?.accepted === true);
    const entry = catalog.examples.find(item => item.path === '/learn/examples/record-arguments');
    assert(entry && entry.verificationStatus === 'verified');
    const expected = entry.projectFiles.map(file => readFileSync(entry.project + '/' + file.path, 'utf8'));
    assert.deepEqual(await page.locator('.example-file-panel pre code').allTextContents(), expected);
    assert.equal(expected[0], source);
    await page.getByRole('button', {name: 'Preview', exact: true}).click();
    await page.waitForFunction(() => document.querySelector('.example-preview-panel iframe')?.contentWindow?.gooseSolid?.accepted === true);
    const frame = page.frameLocator('.example-preview-panel iframe');
    await frame.getByText('3 (true)', {exact: true}).waitFor();
    await frame.getByRole('button', {name: 'Increment', exact: true}).click();
    await frame.getByText('4 (true)', {exact: true}).waitFor();
    assert.deepEqual(await frame.locator('p').last().locator('[data-gs-text]').allTextContents(), ['4', 'summary']);
    await frame.getByRole('button', {name: 'Zero', exact: true}).click();
    await frame.getByText('1 (false)', {exact: true}).waitFor();
    await page.getByRole('button', {name: 'Code', exact: true}).click();
    await page.getByRole('button', {name: 'Preview', exact: true}).click();
    await frame.getByText('1 (false)', {exact: true}).waitFor();
    observations.push({engine, check: 'exact record argument sources and retained live preview'});

    const route = routes.find(item => item.path === '/demos/record-arguments');
    assert(route);
    assert.equal((await page.goto(origin + '/source/page/demos/record-arguments')).status(), 200);
    assert.deepEqual(await page.locator('.source-input pre code').allTextContents(), routeSourceBytes(process.cwd(), route));
    assert.equal((await page.goto(origin + '/learn/building/modules')).status(), 200);
    assert.equal(await page.locator('[data-example-player="ExampleRecordArgumentsSource"]').count(), 1);
    observations.push({engine, check: 'Learn player and native Source use canonical compiler inputs'});

    assert.equal((await page.goto(origin + '/reference/effect')).status(), 200);
    assert((await page.locator('pre code').allTextContents()).includes(cleanup));
    assert.match(await page.locator('main').innerText(), /reverse registration order/);
    assert.equal((await page.goto(origin + '/learn/examples/effect-cleanup')).status(), 200);
    assert((await page.locator('pre code').allTextContents()).includes(cleanup));
    observations.push({engine, check: 'effect Reference and explorer show the executed multiple-cleanup example'});

    assert.equal((await page.goto(origin + '/features')).status(), 200);
    await page.getByText('Effect cleanup', {exact: true}).click();
    await page.getByText('Shared modules and Goose helpers', {exact: true}).click();
    const text = await page.locator('main').innerText();
    assert.match(text, /multiple scalar resource handles/);
    assert.match(text, /flat-record arguments\/results/);
    assert.doesNotMatch(text, /\bB29[34]\b/);
    assert.deepEqual(errors, []);
    observations.push({engine, check: 'feature listing describes shipped behavior without backlog identifiers'});
  } finally { await browser.close(); }
}
mkdirSync('build/core-top-two', {recursive: true});
writeFileSync('build/core-top-two/site-browser.json', JSON.stringify({origin, observations}, null, 2) + '\n');
console.log(`PASS core increment publication: ${observations.length} browser observations`);

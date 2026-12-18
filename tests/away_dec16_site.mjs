// Actual source-backed UI proofs for the December16 core/application batch.
import assert from 'node:assert/strict';
import {readFileSync, writeFileSync, mkdirSync} from 'node:fs';
import {chromium, firefox} from 'playwright';
import {routeSourcePaths} from './route_sources.mjs';

const origin = process.env.GANDR_SITE_URL || 'http://127.0.0.1:5575';
const routes = JSON.parse(readFileSync('build/website-source/build/gandr/manifest.json')).routes;
const checks = [];

async function player(page, slug, source) {
  const response = await page.goto(origin + '/learn/examples/' + slug);
  assert.equal(response.status(), 200);
  await page.waitForFunction(() => globalThis.gooseSolid?.accepted);
  const view = page.locator('.example-workspace');
  // Check the default source panel before starting its actual live iframe.
  assert((await page.locator('pre code').allTextContents()).includes(readFileSync(source, 'utf8')));
  const preview = page.getByRole('button', {name: 'Preview', exact: true});
  await preview.click();
  const frame = page.frameLocator('.example-preview-panel iframe');
  await frame.locator('body').waitFor();
  await page.waitForFunction(() => document.querySelector('.example-preview-panel iframe')?.contentWindow?.gooseSolid?.accepted === true);
  return {frame, preview, code: page.getByRole('button', {name: 'Code', exact: true}), view};
}

for (const [engine, type] of [['chromium', chromium], ['firefox', firefox]]) {
  const browser = await type.launch({headless: true});
  try {
    const page = await browser.newPage();
    const errors = [];
    page.on('pageerror', error => errors.push(error.message));
    const i18n = await player(page, 'i18n-messages', 'examples/i18n_gsx/Component.gsx');
    await i18n.frame.getByText('Hello, Ada!', {exact: true}).waitFor();
    await i18n.frame.getByRole('button', {name: 'Español', exact: true}).click();
    await i18n.frame.getByText('¡Hola, Ada!', {exact: true}).waitFor();
    await i18n.frame.getByRole('button', {name: 'Fewer messages', exact: true}).click();
    await i18n.frame.getByText('Exactamente un mensaje', {exact: true}).waitFor();
    await i18n.code.click(); await i18n.preview.click();
    await i18n.frame.getByText('Exactamente un mensaje', {exact: true}).waitFor();
    await i18n.frame.getByRole('button', {name: 'More messages', exact: true}).click();
    await i18n.frame.getByText('2 mensajes', {exact: true}).waitFor();
    assert.equal(await i18n.frame.locator('body').evaluate(() => globalThis.gooseSolid.metrics.copies), 1);
    checks.push({engine, check: 'exact generated-message GSX source, locale/plural updates and retained Preview'});

    const reset = await player(page, 'zero-argument-callbacks', 'examples/callbacks/ResetButton.gsx');
    await reset.frame.getByText('3', {exact: true}).waitFor();
    await reset.frame.getByRole('button', {name: 'Increment', exact: true}).click();
    await reset.frame.getByText('4', {exact: true}).waitFor();
    await reset.frame.getByRole('button', {name: 'Reset', exact: true}).click();
    await reset.frame.getByText('0', {exact: true}).waitFor();
    await reset.frame.getByRole('button', {name: 'Increment', exact: true}).click();
    await reset.frame.getByText('1', {exact: true}).waitFor();
    checks.push({engine, check: 'exact zero-argument callback source and repeated parent-owned updates'});

    const draft = await player(page, 'indexed-draft', 'examples/stores/IndexedDraft.gsx');
    const draftRows = draft.frame.locator('li');
    await draftRows.nth(0).getByRole('button', {name: /Row clicks/}).click();
    await draftRows.nth(0).getByText('Row clicks: 1', {exact: true}).waitFor();
    await draft.frame.getByRole('button', {name: 'Toggle selected', exact: true}).click();
    await draftRows.nth(0).getByText(/inactive/).waitFor();
    await draftRows.nth(0).getByText('Row clicks: 1', {exact: true}).waitFor();
    await draft.frame.getByRole('button', {name: 'Select Grace', exact: true}).click();
    await draft.frame.getByRole('button', {name: 'Copy other state', exact: true}).click();
    checks.push({engine, check: 'indexed draft selection and field update preview'});

    const nested = await player(page, 'nested-records', 'examples/records/NestedProfile.gsx');
    await nested.frame.getByRole('button', {name: 'Move', exact: true}).click();
    await nested.frame.getByText('Boulder', {exact: true}).waitFor();
    checks.push({engine, check: 'nested record member replacement preview'});

    const route = routes.find(route => route.path === '/demos/i18n');
    assert(Array.isArray(route.sources), 'new Source proof requires emitted provenance');
    const paths = routeSourcePaths(process.cwd(), route);
    for (const source of ['examples/i18n_gsx/Component.gsx', 'build/packages/i18n/messages.goose']) {
      assert(paths.includes(source), `imported source missing: ${source}`);
    }
    assert.equal((await page.goto(origin + '/source/page/demos/i18n')).status(), 200);
    assert.deepEqual(await page.locator('.source-input pre code').allTextContents(), paths.map(path => readFileSync(path, 'utf8')));
    assert.deepEqual(errors, []);
    checks.push({engine, check: 'Source includes exact imported component and generated Goose messages'});
  } finally { await browser.close(); }
}
mkdirSync('build/away-dec16', {recursive: true});
writeFileSync('build/away-dec16/site-increments.json', JSON.stringify({origin, checks}, null, 2) + '\n');
console.log(`PASS December16 website increments: ${checks.length} browser observations`);

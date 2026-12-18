// Focused navigation proof for the shared site shell. The parent site build
// supplies the server; this test does not add a client navigation model.
import assert from 'node:assert/strict';
import {chromium, firefox} from 'playwright';
import {existsSync, mkdirSync, readdirSync, writeFileSync} from 'node:fs';
import os from 'node:os';
import path from 'node:path';

const origin = process.env.GANDR_SITE_URL || 'http://127.0.0.1:5575';
const routes = ['/', '/learn', '/reference', '/extensions', '/features',
  '/benchmarks', '/samples/todo', '/roadmap', '/source/page'];
const viewports = [1440, 1024, 800, 390];
const expected = [
  ['/', 'Gandr'], ['/learn', 'Learn'], ['/reference', 'Reference'], ['/samples/todo', 'Samples'],
  ['/extensions', 'Extensions'], ['/features', 'Features'],
  ['/benchmarks', 'Benchmarks'], ['/roadmap', 'Roadmap'], ['/source', 'Source'],
];
const checks = [];
mkdirSync('build/classes-ui-batch', {recursive: true});

function executable(name, type) {
  if (existsSync(type.executablePath())) return type.executablePath();
  const cache = path.join(os.homedir(), '.cache/ms-playwright');
  const prefix = name === 'chromium' ? 'chromium_headless_shell-' : 'firefox-';
  const suffix = name === 'chromium'
    ? 'chrome-headless-shell-linux64/chrome-headless-shell' : 'firefox/firefox';
  for (const entry of readdirSync(cache).filter(item => item.startsWith(prefix)).sort().reverse()) {
    const candidate = path.join(cache, entry, suffix);
    if (existsSync(candidate)) return candidate;
  }
  throw new Error(`Missing ${name} executable`);
}

function roundedBox(box) {
  return box && Object.fromEntries(['x', 'y', 'width', 'height'].map(key => [key, Math.round(box[key] * 10) / 10]));
}

for (const [engine, type] of [['chromium', chromium], ['firefox', firefox]]) {
  const browser = await type.launch({headless: true, executablePath: executable(engine, type)});
  try {
    for (const width of viewports) {
      const page = await browser.newPage({viewport: {width, height: 900}});
      const errors = [];
      page.on('pageerror', error => errors.push(String(error)));
      let baseline;
      for (const route of routes) {
        const response = await page.goto(origin + route, {waitUntil: 'networkidle'});
        assert.equal(response?.status(), 200, `${engine}/${width} ${route}`);
        const nav = page.locator('header.site-header nav.nav');
        assert.equal(await nav.count(), 1, `${engine}/${width} ${route}: shared nav`);
        const actualLabels = await nav.locator('a').evaluateAll(nodes => nodes.map(node => node.textContent.replace(/\s+/g, ' ').trim().replace(/↗$/, '').trim()));
        assert.deepEqual(actualLabels, expected.map(item => item[1]));
        const actualHrefs = await nav.locator('a').evaluateAll(nodes => nodes.map(node => node.getAttribute('href')));
        assert.equal(actualHrefs[0], '/', `${route}: brand home link`);
        assert.deepEqual(actualHrefs.slice(1, -1), expected.slice(1, -1).map(item => item[0]));
        assert.match(actualHrefs.at(-1), /^\/source(?:\/|$)/, `${route}: Source action`);
        assert(await nav.locator('a').last().isVisible(), `${engine}/${width} ${route}: Source visible`);
        for (const [href, label] of expected.slice(1, -1)) {
          const link = nav.locator(`a[href="${href}"]`);
          assert.equal(await link.count(), 1, `${route}: ${label} link`);
          assert(await link.isVisible(), `${engine}/${width} ${route}: ${label} visible`);
          assert(!String(await link.getAttribute('href')).startsWith('javascript:'), `${route}: normal href`);
        }
        const geometry = {
          header: roundedBox(await page.locator('header.site-header').boundingBox()),
          nav: roundedBox(await nav.boundingBox()),
          links: await nav.locator('a').evaluateAll(nodes => nodes.map(node => {
            const box = node.getBoundingClientRect();
            return {x: Math.round(box.x * 10) / 10, y: Math.round(box.y * 10) / 10,
              width: Math.round(box.width * 10) / 10, height: Math.round(box.height * 10) / 10};
          })),
          headerPosition: await page.locator('header.site-header').evaluate(node => getComputedStyle(node).position),
          scrollbarGutter: await page.evaluate(() => getComputedStyle(document.documentElement).scrollbarGutter),
        };
        assert.equal(geometry.header.y, 0, `${route}: header top`);
        assert(['fixed', 'sticky'].includes(geometry.headerPosition), `${route}: header remains fixed/sticky`);
        assert.match(geometry.scrollbarGutter, /stable/, `${route}: reserves scrollbar space`);
        if (!baseline) baseline = geometry;
        else {
          // Compare the shared shell across routes at one viewport. Ignore the
          // landing hero/logo opacity handoff; only nav/header geometry matters.
          assert.deepEqual(geometry.header, baseline.header, `${route}: header geometry`);
          assert.deepEqual(geometry.nav, baseline.nav, `${route}: nav geometry`);
          assert.deepEqual(geometry.links, baseline.links, `${route}: link geometry`);
        }
        if (route === '/source/page') {
          assert(await page.locator('header.site-header').isVisible(), 'Source page has shared header');
          assert(await page.locator('a.nav-source').isVisible(), 'Source link remains present');
        }
      }
      assert.deepEqual(errors, [], `${engine}/${width} page errors`);
      checks.push({engine, width, check: 'shared header links/order/geometry and responsive Learn/Reference visibility'});
      await page.close();
    }

    const samples = await browser.newPage({viewport: {width: 1024, height: 900}});
    await samples.goto(origin + '/samples', {waitUntil: 'networkidle'});
    assert(await samples.locator('a[href="/samples/todo"]').count() >= 1,
      'Samples navbar/action link targets Todo directly');
    assert(await samples.locator('text=Todo').count() > 0 || await samples.locator('text=ToDo').count() > 0,
      '/samples opens the Todo sample directly');
    assert.equal(await samples.locator('aside a[href="/samples/dashboard"]').count(), 1,
      'sample sidebar can switch to Dashboard');
    await samples.locator('aside a[href="/samples/dashboard"]').click();
    await samples.waitForURL('**/samples/dashboard');
    assert.equal((await samples.locator('body').textContent()).includes('Dashboard'), true);
    await samples.close();
  } finally {
    await browser.close();
  }
}

writeFileSync('build/classes-ui-batch/navigation-consistency.json', JSON.stringify({
  version: 1, origin, routes, viewports, checks, fullSuiteRun: false,
  note: 'Run after the shared SiteNav/source-page integration build.',
}, null, 2) + '\n');
console.log(JSON.stringify({checks: checks.length, engines: ['chromium', 'firefox'], viewports}));

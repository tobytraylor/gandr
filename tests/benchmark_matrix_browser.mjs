// Verify the published matrix against its validated source data, without timing workloads.
import assert from 'node:assert/strict';
import {existsSync, mkdirSync, readFileSync, readdirSync, writeFileSync} from 'node:fs';
import path from 'node:path';
import os from 'node:os';
import {chromium, firefox} from 'playwright';

const origin = process.env.GANDR_SITE_ORIGIN || 'http://127.0.0.1:5575';
const index = JSON.parse(readFileSync('build/benchmark-site/index.json'));
const data = index.performance;
const manifest = JSON.parse(readFileSync(index.assets[data.manifest]));
const names = {
  gandr: 'Gandr', 'solid-latest': 'Solid', 'leptos-latest': 'Leptos',
  'react-latest': 'React', 'vue-latest': 'Vue', 'svelte-latest': 'Svelte',
  vanillajs: 'Vanilla JS', 'vue-vapor': 'Vue Vapor', dioxus: 'Dioxus', marko: 'Marko',
};
const checks = [];
function executable(name, type) {
  if (existsSync(type.executablePath())) return type.executablePath();
  const cache = path.join(os.homedir(), '.cache/ms-playwright');
  for (const directory of readdirSync(cache).filter(x => x.startsWith(name === 'chromium' ? 'chromium_headless_shell-' : 'firefox-')).sort().reverse()) {
    const file = path.join(cache, directory, name === 'chromium' ? 'chrome-headless-shell-linux64/chrome-headless-shell' : 'firefox/firefox');
    if (existsSync(file)) return file;
  }
}
for (const [engine, type] of [['chromium', chromium], ['firefox', firefox]]) {
  const browser = await type.launch({headless: true, executablePath: executable(engine, type)});
  try {
    const page = await browser.newPage({viewport: {width: 1440, height: 1000}});
    assert.equal((await page.goto(origin + '/benchmarks')).status(), 200);
    assert((await page.locator('.performance-results > div > .benchmark-status').textContent()).includes(data.id));
    const table = page.locator('table.performance-matrix');
    assert.equal(await table.locator('thead th').count(), data.frameworks.length + 2);
    for (const framework of data.frameworks) {
      const name = names[framework.directory];
      assert(name, framework.directory);
      const header = table.locator('thead th').filter({has: page.locator('.benchmark-framework').filter({hasText: new RegExp('^' + name + '$')})});
      assert.equal(await header.count(), 1);
      const version = framework.name.slice(name.length).trim();
      if (version) {
        assert.equal(await header.locator('.benchmark-version').textContent(), version);
        assert(await header.locator('.benchmark-version').evaluate(n => getComputedStyle(n).display === 'block' && parseFloat(getComputedStyle(n).fontSize) < parseFloat(getComputedStyle(n.parentElement).fontSize)));
      }
    }
    const rows = table.locator('tbody tr');
    assert.equal(await rows.count(), data.matrix.length);
    for (const [i, row] of data.matrix.entries()) {
      const cells = rows.nth(i).locator('td');
      assert.equal(await cells.count(), data.frameworks.length + 1);
      let column = 0;
      for (const [j, value] of row.values.entries()) {
        const cell = cells.nth(column++);
        assert.equal(await cell.locator('a').textContent(), value.median.toFixed(1));
        assert.equal(await cell.locator('a').getAttribute('href'), value.raw);
        assert.equal(await cell.locator('small').count(), 0);
        if (data.frameworks[j].directory === 'gandr') {
          const comparison = cells.nth(column++);
          assert.equal(await comparison.getAttribute('class'), 'benchmark-comparison');
          assert.equal(await comparison.textContent(), row.gandrComparisons.find(x => x.directory === data.defaultComparison).label);
          assert.equal(await comparison.getAttribute('data-comparison'), row.gandrComparisons.find(x => x.directory === data.defaultComparison).tone);
        }
      }
    }
    assert.equal(await table.locator('.benchmark-rank-value').count(), 0);
    const select = page.getByRole('combobox', {name: 'Compare Gandr with'});
    assert.equal(await select.inputValue(), data.defaultComparison);
    const references = data.frameworks.filter(x => x.directory !== 'gandr');
    assert.deepEqual(await select.locator('option').evaluateAll(nodes => nodes.map(n => n.value)), references.map(x => x.directory));
    await page.waitForFunction(() => globalThis.gooseSolid?.accepted);
    const originalDurations = await table.locator('tbody td a').allTextContents();
    for (const reference of [...references, references.find(x => x.directory === data.defaultComparison)]) {
      await select.selectOption(reference.directory);
      const labels = data.matrix.map(row => row.gandrComparisons.find(x => x.directory === reference.directory).label);
      await page.waitForFunction(labels => {
        const cells = [...document.querySelectorAll('.performance-matrix .benchmark-comparison')];
        return cells.length === labels.length && cells.every((cell, i) => cell.textContent === labels[i]);
      }, labels);
      const tones = data.matrix.map(row => row.gandrComparisons.find(x => x.directory === reference.directory).tone);
      assert.deepEqual(await table.locator('.benchmark-comparison').evaluateAll(cells => cells.map(cell => cell.dataset.comparison)), tones);
      for (const cell of await table.locator('.benchmark-comparison').all()) {
        const paint = await cell.evaluate(node => ({ tone: node.dataset.comparison, color: getComputedStyle(node).color,
          background: getComputedStyle(node).backgroundColor }));
        const channels = paint.color.match(/[\d.]+/g).map(Number);
        if (paint.tone.startsWith('faster-')) assert(channels[1] > channels[0], 'faster comparisons are green');
        if (paint.tone.startsWith('slower-')) assert(channels[0] > channels[1], 'slower comparisons are red');
        if (paint.tone !== 'neutral') assert.notEqual(paint.background, 'rgba(0, 0, 0, 0)');
      }
      assert.deepEqual(await table.locator('tbody td a').allTextContents(), originalDurations);
    }
    const response = await page.request.get(origin + data.manifest);
    assert.equal(response.status(), 200);
    assert.deepEqual(await response.json(), manifest);
    for (const row of data.matrix) {
      const cell = row.values.find(x => x.framework.startsWith('gandr-'));
      const response = await page.request.get(origin + cell.raw);
      assert.equal(response.status(), 200);
      const raw = await response.json();
      assert.equal(raw.values.total.median, cell.median);
      assert.equal(raw.values.total.values.length, cell.samples);
    }
    assert.match(await page.locator('main').textContent(), /prerelease/);
    assert.match(await page.locator('main').textContent(), /upstream committed Wasm/);
    const server = index.serverPerformance;
    if (server) {
      const renders = page.locator('.server-render-matrix tbody tr');
      const http = page.locator('.server-http-matrix tbody tr');
      assert.equal(await renders.count(), server.rows.length);
      assert.equal(await http.count(), server.rows.length);
      for (const [i, row] of server.rows.entries()) {
        assert.deepEqual(await renders.nth(i).locator('td').allTextContents(), [row.ssrMedianUs.toFixed(1), row.ssrP95Us.toFixed(1), row.responseBytes.toLocaleString('en-US')]);
        assert.deepEqual(await http.nth(i).locator('td').allTextContents(), [Math.round(row.httpRequestsPerSecond).toLocaleString('en-US'), row.httpCpuMsPerResponse.toFixed(3), row.httpFixedRateP50Ms.toFixed(2), row.httpFixedRateP99Ms.toFixed(2)]);
      }
      const prefix = '/benchmarks/server-data/' + server.id + '/';
      for (const name of ['summary.json', 'rendering.json', 'http.json', 'admission.json', 'process-summaries.json', 'manifest.json']) {
        const response = await page.request.get(origin + prefix + name);
        assert.equal(response.status(), 200);
        assert.deepEqual(await response.json(), JSON.parse(readFileSync(index.assets[prefix + name])));
      }
      const text = await page.locator('#server-rendering').textContent();
      assert.match(text, /closes each response connection/);
      assert.match(text, /Bun for the renderer-only test and Node for HTTP/);
      checks.push({engine, serverRun: server.id, renderRows: server.rows.length, httpRows: server.rows.length, exactDownloads: 6});
    }
    checks.push({engine, run: data.id, frameworks: data.frameworks.length, cells: data.matrix.reduce((n, row) => n + row.values.length, 0), rawDownloads: data.matrix.length, comparisonChoices: references.length});
  } finally { await browser.close(); }
}
mkdirSync('build/benchmark-site', {recursive: true});
writeFileSync('build/benchmark-site/matrix-browser-checks.json', JSON.stringify({checks, workloadTimingsRun: false}, null, 2) + '\n');
console.log('Published benchmark matrix verified in Chromium and Firefox');

// B311 publication proof against an existing preview; no listener/timing runs.
import assert from 'node:assert/strict';
import {chromium, firefox} from 'playwright';
import {readFileSync, writeFileSync, mkdirSync, existsSync, readdirSync} from 'node:fs';
import path from 'node:path';
import os from 'node:os';
import {createHash} from 'node:crypto';
import {testPort} from './ports.mjs';
const origin = process.env.GANDR_SITE_ORIGIN ?? 'http://127.0.0.1:5575';
testPort(new URL(origin).port, 5575);
const checks = [];
const read = file => readFileSync(file, 'utf8');
const inline = read('docs/learn/first-component.md').match(/```gsx\n([\s\S]*?)```/)[1];
const manifest = JSON.parse(read('build/website-source/build/gandr/manifest.json'));
function executable(name, type) {
    if (existsSync(type.executablePath())) return type.executablePath();
    const cache = path.join(os.homedir(), '.cache/ms-playwright');
    for (const entry of readdirSync(cache).filter(x => x.startsWith(name === 'chromium' ? 'chromium_headless_shell-' : 'firefox-')).sort().reverse()) {
        const file = path.join(cache, entry, name === 'chromium' ? 'chrome-headless-shell-linux64/chrome-headless-shell' : 'firefox/firefox');
        if (existsSync(file)) return file;
    }
    throw Error('Missing browser ' + name);
}
for (const [name, type] of [['chromium', chromium], ['firefox', firefox]]) {
    const browser = await type.launch({headless: true, executablePath: executable(name, type)});
    try {
        const page = await browser.newPage();
        const errors = [];
        page.on('pageerror', error => errors.push(String(error)));
        async function visit(url) {
            const response = await page.goto(origin + url);
            assert.equal(response.status(), 200, url);
        }
        await visit('/learn/first-component');
        const player = page.locator('[data-example-player="DocBlock_first_counterSource"]');
        assert.equal(await player.locator('pre code').textContent(), inline);
        await player.getByRole('button', {name: 'Preview', exact: true}).click();
        const frame = player.frameLocator('iframe');
        await frame.getByRole('button', {name: 'Clicked 0 times', exact: true}).click();
        await frame.getByRole('button', {name: 'Clicked 1 times', exact: true}).waitFor();
        await player.getByRole('button', {name: 'Code', exact: true}).click();
        await player.getByRole('button', {name: 'Preview', exact: true}).click();
        await frame.getByRole('button', {name: 'Clicked 1 times', exact: true}).waitFor();
        checks.push({engine: name, check: 'exact Markdown-owned component, native/Wasm preview and retained tab state', status: 'passed'});

        await visit('/learn/contributing/documentation');
        const native = page.locator('[data-example-player="DocBlock_documentation_native_outputSource"]');
        const codes = await native.locator('pre code').allTextContents();
        assert.equal(codes[1], 'Hello from the documentation\n');
        assert.equal(await native.locator('iframe').count(), 0);
        assert.equal(await page.locator('a[href="/learn/first-component"]').count() > 0, true);
        checks.push({engine: name, check: 'native output and repository-relative site links', status: 'passed'});

        await visit('/learn/building/modules');
        const modules = page.locator('[data-example-player="ExampleApplicationModulesSource"]');
        const code = await modules.locator('pre code').allTextContents();
        assert(code.some(text => text === read('examples/modules/app.gsx')), 'actual application module');
        assert(code.some(text => text.includes('fn double(')), 'actual helper module');
        await modules.getByRole('button', {name: 'Preview', exact: true}).click();
        await modules.frameLocator('iframe').getByText('Ada', {exact: false}).first().waitFor();
        checks.push({engine: name, check: 'source-linked multi-file component preview remains executable', status: 'passed'});

        await visit('/learn/concepts/async-dispatch');
        assert.equal(await page.locator('iframe[src="/demos/async-execution"]').count(), 1);
        const comparisons = await page.locator('.async-comparison-player pre code').allTextContents();
        assert.equal(comparisons.length, 3);
        checks.push({engine: name, check: 'async illustration and JavaScript/GSX comparison preserved', status: 'passed'});

        for (const route of ['/learn/goose', '/extensions/ui']) {
            await visit(route);
            await page.locator('article h1').waitFor();
            if (route === '/learn/goose') assert((await page.locator('article').textContent()).includes('answer=42 count=1'));
            await visit('/source/page' + route);
            const published = await page.locator('.source-input pre code').allTextContents();
            const record = manifest.routes.find(entry => entry.path === route);
            for (const file of [record.file, ...record.layouts]) assert(published.includes(read(file)), 'exact Markdown/layout source ' + file);
        }
        await visit('/learn');
        assert.equal(await page.locator('#goose-start').count(), 1);
        assert.deepEqual(errors, []);
        checks.push({engine: name, check: 'converted intros, native output, actual Markdown/layout Source and preserved anchors', status: 'passed'});
    } finally {
        await browser.close();
    }
}
// Every canonical article is discovered, rather than relying on a migration log.
function articles(dir) {
    return readdirSync(dir, {withFileTypes: true}).flatMap(entry => {
        const file = path.join(dir, entry.name);
        return entry.isDirectory() ? articles(file) : entry.name.endsWith('.md') ? [file] : [];
    });
}
const documents = ['docs/learn', 'docs/reference', 'docs/extensions'].flatMap(articles);
for (const file of documents) assert(manifest.routes.some(route => route.file === file), 'mounted documentation ' + file);
const inputHashes = Object.fromEntries(['docs/learn/first-component.md', 'docs/contributing/documentation.md', 'tests/standalone_docs_site.mjs'].map(file => [file, createHash('sha256').update(read(file)).digest('hex')]));
mkdirSync('build/standalone-docs', {recursive: true});
writeFileSync('build/standalone-docs/site-report.json', JSON.stringify({origin, checks, inputHashes, routes: manifest.routes.length, documents: documents.length, fullSuiteRun: false, listenerStarted: false}, null, 2) + '\n');
console.log(checks.length + ' standalone documentation publication checks passed');

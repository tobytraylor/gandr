// Publication checks for the actual new examples and standalone Markdown.
import assert from 'node:assert/strict';
import {readFileSync, writeFileSync, existsSync, readdirSync, mkdirSync} from 'node:fs';
import path from 'node:path';
import os from 'node:os';
import {fileURLToPath} from 'node:url';
import {chromium, firefox} from 'playwright';
import {testPort} from './ports.mjs';
import {routeSourceBytes} from './route_sources.mjs';

const root = fileURLToPath(new URL('../', import.meta.url));
const origin = process.env.GANDR_SITE_ORIGIN || 'http://127.0.0.1:5590';
testPort(new URL(origin).port, 5590);
const manifest = JSON.parse(readFileSync(path.join(root, 'build/website-source/build/gandr/manifest.json')));
const checks = [];
function executable(name, type) {
    if (existsSync(type.executablePath())) return type.executablePath();
    const cache = path.join(os.homedir(), '.cache/ms-playwright');
    const prefix = name === 'chromium' ? 'chromium_headless_shell-' : 'firefox-';
    for (const entry of readdirSync(cache).filter(value => value.startsWith(prefix)).sort().reverse()) {
        const file = path.join(cache, entry, name === 'chromium' ? 'chrome-headless-shell-linux64/chrome-headless-shell' : 'firefox/firefox');
        if (existsSync(file)) return file;
    }
    throw Error('Missing browser ' + name);
}
for (const [engine, type] of [['chromium', chromium], ['firefox', firefox]]) {
    const browser = await type.launch({headless: true, executablePath: executable(engine, type)});
    try {
        const page = await browser.newPage();
        page.setDefaultTimeout(15000);
        const errors = [];
        page.on('pageerror', error => errors.push(error.message));
        assert.equal((await page.goto(origin + '/independent-branches')).status(), 200);
        await page.waitForFunction(() => globalThis.gooseSolid?.accepted === true);
        assert.deepEqual(await page.locator('strong').allTextContents(), ['true', '10', 'true', '7000']);
        assert.equal(await page.evaluate(() => gooseSolid.tasks.trace.length), 0);
        await page.getByRole('button', {name: 'Switch price', exact: true}).click();
        await page.waitForFunction(() => document.querySelectorAll('strong')[1]?.textContent === '2000');
        assert.deepEqual(await page.locator('strong').allTextContents(), ['false', '2000', 'true', '7000']);
        checks.push({engine, check: 'native HTTP SSR and real backend refresh match the new Wasm'});

        for (const [slug, ref, project, files] of [
            ['independent-branches', 'ExampleIndependentBranchesSource', 'examples/branch_dependencies', ['Independent.gsx', 'IndependentFunctions.gsx']],
            ['public-assets', 'ExamplePublicAssetsSource', 'examples/routing/public-assets', ['build.goose', 'routes/index.gsx', 'public/hello.txt', 'public/assets/icon.svg']],
        ]) {
            assert.equal((await page.goto(origin + '/learn/examples/' + slug)).status(), 200);
            const player = page.locator('#example-code-panel');
            assert.equal(await player.count(), 1);
            const codeTab = page.getByRole('button', {name: 'Code', exact: true});
            if (await codeTab.count()) await codeTab.click();
            if (slug === 'public-assets') {
                assert.equal(await player.getByRole('button', {name: 'Tree', exact: true}).getAttribute('aria-pressed'), 'true');
                await player.getByRole('button', {name: 'List', exact: true}).click();
            }
            for (const file of files) {
                await player.getByRole('button', {name: file, exact: true}).click();
                assert.equal(await player.locator('pre code:visible').textContent(), readFileSync(path.join(root, project, file), 'utf8'));
            }
        }
        checks.push({engine, check: 'new example viewers display exact authored files with appropriate list/tree defaults'});

        for (const [url, ref] of [
            ['/learn/concepts/async', 'ExampleIndependentBranchesSource'],
            ['/learn/building/rendering', 'ExamplePublicAssetsSource'],
        ]) {
            assert.equal((await page.goto(origin + url)).status(), 200);
            assert.equal(await page.locator(`[data-example-player="${ref}"]`).count(), 1);
            const entry = manifest.routes.find(route => route.path === url);
            assert(entry);
            await page.goto(origin + '/source/page' + url);
            assert.deepEqual(await page.locator('.source-input pre code').allTextContents(), routeSourceBytes(root, entry));
        }
        assert.equal((await page.goto(origin + '/features')).status(), 200);
        const text = await page.locator('main').innerText();
        assert.match(text, /Independent selected requests/);
        assert.match(text, /Build-captured public assets/);
        assert.deepEqual(errors, []);
        checks.push({engine, check: 'Learn embeds the real examples; Source matches canonical Markdown and Features lists working capabilities'});
    } finally {
        await browser.close();
    }
}
mkdirSync(path.join(root, 'build/core-async-assets'), {recursive: true});
writeFileSync(path.join(root, 'build/core-async-assets/site-report.json'), JSON.stringify({origin, checks, listenerStarted: false, fullSuiteRun: false, benchmarksRun: false}, null, 2) + '\n');
console.log(`${checks.length} async/assets publication observations passed`);

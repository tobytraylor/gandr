// Focused publication proof for the website-owned host and current editor/docs.
// The caller owns the host. This test starts no listener and writes only build/.
import assert from 'node:assert/strict';
import {createHash} from 'node:crypto';
import {existsSync, mkdirSync, readFileSync, readdirSync, writeFileSync} from 'node:fs';
import path from 'node:path';
import os from 'node:os';
import {fileURLToPath} from 'node:url';
import {chromium, firefox} from 'playwright';
import {testPort} from './ports.mjs';
import {routeSourceBytes} from './route_sources.mjs';

const root = fileURLToPath(new URL('../', import.meta.url));
const origin = process.env.GANDR_SITE_ORIGIN || 'http://127.0.0.1:5590';
const url = new URL(origin);
assert.equal(url.protocol, 'http:');
assert(['127.0.0.1', 'localhost'].includes(url.hostname));
testPort(url.port, 5590);
const manifest = JSON.parse(readFileSync(path.join(root, 'build/website-source/build/gandr/manifest.json')));
const checks = [];
const digest = bytes => createHash('sha256').update(bytes).digest('hex');
function executable(name, type) {
    if (existsSync(type.executablePath())) return type.executablePath();
    const cache = path.join(os.homedir(), '.cache/ms-playwright');
    const prefix = name === 'chromium' ? 'chromium_headless_shell-' : 'firefox-';
    for (const entry of readdirSync(cache).filter(value => value.startsWith(prefix)).sort().reverse()) {
        const file = path.join(cache, entry, name === 'chromium' ? 'chrome-headless-shell-linux64/chrome-headless-shell' : 'firefox/firefox');
        if (existsSync(file)) return file;
    }
    throw Error(`Missing browser: ${name}`);
}
assert.equal((await fetch(origin + '/health')).status, 200);
const downloads = await fetch(origin + '/downloads/vscode/manifest.json');
assert.equal(downloads.status, 200);
const downloadBytes = Buffer.from(await downloads.arrayBuffer());
assert.deepEqual(downloadBytes, readFileSync(path.join(root, 'build/vscode-downloads/manifest.json')));
for (const [assetUrl, asset] of Object.entries(JSON.parse(downloadBytes).assets)) {
    const response = await fetch(origin + assetUrl);
    assert.equal(response.status, 200, assetUrl);
    const bytes = Buffer.from(await response.arrayBuffer());
    assert.equal(bytes.length, asset.bytes, assetUrl);
    assert.equal(digest(bytes), asset.sha256, assetUrl);
    assert.deepEqual(bytes, readFileSync(path.join(root, asset.file)), assetUrl);
}
checks.push({kind: 'native-http', check: 'editor downloads match exact packaged manifest and bytes'});
const routes = ['/', '/reference/editor', '/learn/building/development', '/learn/examples/focus-events'];
for (const [name, type] of [['chromium', chromium], ['firefox', firefox]]) {
    const browser = await type.launch({headless: true, executablePath: executable(name, type)});
    try {
        const page = await browser.newPage();
        const errors = [];
        page.on('pageerror', error => errors.push(error.message));
        for (const route of routes) {
            const entry = manifest.routes.find(item => item.path === route);
            assert(entry, `Missing built route ${route}`);
            const response = await page.goto(origin + '/source/page' + route);
            assert.equal(response.status(), 200);
            assert.deepEqual(await page.locator('.source-input pre code').allTextContents(), routeSourceBytes(root, entry));
        }
        checks.push({engine: name, check: 'exact compiled route/layout/CSS/imported Source bytes', routes});
        await page.goto(origin + '/');
        await page.waitForFunction(() => globalThis.gooseSolid?.accepted === true);
        const reset = page.getByRole('button', {name: 'Reset', exact: true}).first();
        assert(await reset.isDisabled());
        await page.getByRole('button', {name: '+1', exact: true}).first().click();
        await reset.waitFor({state: 'visible'});
        await page.waitForFunction(() => [...document.querySelectorAll('button')].some(node => node.textContent.trim() === 'Reset' && !node.disabled));
        await reset.click();
        assert(await reset.isDisabled());
        checks.push({engine: name, check: 'landing Counter resumes and updates without refetch'});
        await page.goto(origin + '/focus-events');
        await page.waitForFunction(() => globalThis.gooseSolid?.accepted === true);
        const input = page.locator('input');
        assert.equal(await input.count(), 1);
        await input.focus();
        await page.waitForFunction(() => [...document.querySelectorAll('p')].some(node => node.textContent === 'Focused: true'));
        await input.evaluate(node => node.blur());
        await page.waitForFunction(() => [...document.querySelectorAll('p')].some(node => node.textContent === 'Focused: false') && [...document.querySelectorAll('p')].some(node => node.textContent === 'Touched: true'));
        assert.deepEqual(errors, []);
        checks.push({engine: name, check: 'native-hosted focus/blur Wasm interaction', errors});
    } finally {
        await browser.close();
    }
}
const sources = ['website/host/reactor.goose', 'website/host/reactor.build', 'packages/server/transport.c', 'packages/browser/solid-bridge.js', 'examples/forms/Focus.gsx'];
const report = {format: 1, origin, checks, sourceHashes: Object.fromEntries(sources.map(file => [file, digest(readFileSync(path.join(root, file)))])), listenerStarted: false, fullSuiteRun: false, benchmarkRun: false};
mkdirSync(path.join(root, 'build/website-boundary'), {recursive: true});
writeFileSync(path.join(root, 'build/website-boundary/browser.json'), JSON.stringify(report, null, 2) + '\n');
console.log(`PASS website boundary publication: ${checks.length} observations`);

// Real browser resumption and independent pending-request retention.
import assert from 'node:assert/strict';
import http from 'node:http';
import {readFileSync, writeFileSync, existsSync, readdirSync} from 'node:fs';
import {fileURLToPath} from 'node:url';
import path from 'node:path';
import os from 'node:os';
import {chromium, firefox} from 'playwright';
import {ports, testPort} from './ports.mjs';

const root = fileURLToPath(new URL('../', import.meta.url));
const out = path.join(root, 'build/independent-branches');
const html = readFileSync(path.join(out, 'initial.html'), 'utf8');
const state = readFileSync(path.join(out, 'initial-complete.bin')).toString('base64');
const wasm = readFileSync(path.join(out, 'client.wasm'));
const port = testPort(process.env.GANDR_INDEPENDENT_BRANCH_PORT, ports.site);
const origin = `http://127.0.0.1:${port}`;
const checks = [];
const server = http.createServer((req, res) => {
    if (req.url === '/') {
        res.setHeader('content-type', 'text/html; charset=utf-8');
        res.end(`<!doctype html><div id="solid-view">${html}</div><script id="solid-state" type="application/octet-stream" data-wasm="/client.wasm">${state}</script><script type="module" src="/solid-bridge.js"></script>`);
    } else if (req.url === '/client.wasm') {
        res.setHeader('content-type', 'application/wasm');
        res.end(wasm);
    } else if (['/solid-bridge.js', '/task-bridge.js', '/stream-clock.js'].includes(req.url)) {
        res.setHeader('content-type', 'text/javascript');
        res.end(readFileSync(path.join(root, 'packages/browser', req.url)));
    } else if (/^\/vendor\/(runtime|memory|float|math)\.js$/.test(req.url)) {
        res.setHeader('content-type', 'text/javascript');
        res.end(readFileSync(path.join(root, 'packages/browser', req.url)));
    } else {
        res.writeHead(404);
        res.end();
    }
});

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

await new Promise((resolve, reject) => {
    server.once('error', reject);
    server.listen(port, '127.0.0.1', resolve);
});
try {
    for (const [engine, type] of [['chromium', chromium], ['firefox', firefox]]) {
        const browser = await type.launch({headless: true, executablePath: executable(engine, type)});
        try {
            const page = await browser.newPage();
            page.setDefaultTimeout(10000);
            console.log(engine, 'loading completed native snapshot');
            const errors = [], held = [];
            const waiters = new Set();
            function waitHeld(count) {
                if (held.length >= count) return Promise.resolve();
                return new Promise((resolve, reject) => {
                    const ready = () => {
                        if (held.length < count) return;
                        clearTimeout(timer);
                        waiters.delete(ready);
                        resolve();
                    };
                    const timer = setTimeout(() => {
                        waiters.delete(ready);
                        reject(Error(`Expected ${count} requests, received ${held.length}`));
                    }, 10000);
                    waiters.add(ready);
                });
            }
            page.on('pageerror', error => { errors.push(error.message); console.error(engine, error.message); });
            await page.route(origin + '/compiled-async/input/*', route => {
                held.push(route);
                for (const ready of waiters) ready();
            });
            await page.goto(origin + '/');
            await page.waitForFunction(() => globalThis.gooseSolid?.accepted === true);
            assert.deepEqual(await page.locator('strong').allTextContents(), ['true', '10', 'true', '7000']);
            assert.equal(held.length, 0);
            assert.equal(await page.evaluate(() => gooseSolid.tasks.trace.length), 0);
            checks.push({engine, check: 'completed native SSR resumes without refetch'});
            console.log(engine, 'resumed; starting independent requests');

            await page.getByRole('button', {name: 'Change right', exact: true}).click();
            await page.getByRole('button', {name: 'Change backup stock', exact: true}).click();
            assert.equal(held.length, 0);
            await page.getByRole('button', {name: 'Change left', exact: true}).click();
            await page.getByRole('button', {name: 'Change primary stock', exact: true}).click();
            await page.waitForFunction(() => gooseSolid.tasks.trace.length === 2);
            await waitHeld(2);
            await page.getByRole('button', {name: 'Switch price', exact: true}).click();
            await page.waitForFunction(() => gooseSolid.tasks.trace.length === 3 && gooseSolid.tasks.trace[0].cancelled === true);
            await waitHeld(3);
            assert.equal(await page.evaluate(() => Boolean(gooseSolid.tasks.trace.find(item => item.url.endsWith('/8')).cancelled)), false);
            assert.equal(held.length, 3);
            const stockRequest = held.find(route => route.request().url().endsWith('/8'));
            const replacementRequest = held.find(route => route.request().url().endsWith('/21'));
            assert(stockRequest);
            assert(replacementRequest);
            checks.push({engine, check: 'only the changed branch cancels; original pending stock request is retained'});
            console.log(engine, 'sibling retained; completing requests');

            await stockRequest.fulfill({status: 200, body: '8'});
            await page.waitForFunction(() => gooseSolid.tasks.trace.find(item => item.url.endsWith('/8')).accepted === true);
            assert.equal(await page.evaluate(() => gooseSolid.exports.status()), 1);
            assert.deepEqual(await page.locator('strong').allTextContents(), ['true', '10', 'true', '7000']);
            await replacementRequest.fulfill({status: 200, body: '21'});
            await page.waitForFunction(() => gooseSolid.exports.status() === 2);
            assert.deepEqual(await page.locator('strong').allTextContents(), ['false', '2100', 'true', '8000']);
            assert.equal(await page.evaluate(() => gooseSolid.tasks.trace.length), 3);
            assert.deepEqual(errors, []);
            checks.push({engine, check: 'retained sibling and replacement result publish one coherent view'});
            await page.unrouteAll({behavior: 'ignoreErrors'});
        } finally {
            await browser.close();
        }
    }
} finally {
    await new Promise(resolve => server.close(resolve));
}
writeFileSync(path.join(out, 'browser-checks.json'), JSON.stringify({checks, fullSuiteRun: false, benchmarksRun: false}, null, 2) + '\n');
console.log(`${checks.length} independent selected-branch browser observations passed`);

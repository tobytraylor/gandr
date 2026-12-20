// Focused browser check for the automatic List/Tree default in project
// previews. The caller owns the running Gandr host; this test starts no
// listener and only uses the reserved Gandr port range.
import assert from 'node:assert/strict';
import {chromium, firefox} from 'playwright';
import {existsSync, mkdirSync, readdirSync, readFileSync, writeFileSync} from 'node:fs';
import path from 'node:path';
import os from 'node:os';
import {testPort} from './ports.mjs';

const origin = process.env.GANDR_SITE_ORIGIN || process.env.GANDR_SITE_URL || 'http://127.0.0.1:5575';
testPort(new URL(origin).port, 5575);
const cases = [
    {url: '/learn/building/shared-helpers', source: 'ExampleTransitiveHelpersSource', defaultView: 'tree', project: 'examples/modules/transitive', files: ['App.gsx', 'helpers/math.goose', 'helpers/detail/detail.goose']},
    {url: '/learn/building/server-functions', source: 'ExampleServerEnumsSource', defaultView: 'list', project: 'examples/server_enums', files: ['Component.gsx', 'Functions.gsx', 'Server.gsx', 'messages.goose']},
];
const checks = [];

function executable(name, type) {
    if (existsSync(type.executablePath())) return type.executablePath();
    const cache = path.join(os.homedir(), '.cache/ms-playwright');
    const prefix = name === 'chromium' ? 'chromium_headless_shell-' : 'firefox-';
    for (const entry of readdirSync(cache).filter(value => value.startsWith(prefix)).sort().reverse()) {
        const file = path.join(cache, entry, name === 'chromium' ? 'chrome-headless-shell-linux64/chrome-headless-shell' : 'firefox/firefox');
        if (existsSync(file)) return file;
    }
    throw new Error(`Missing browser ${name}`);
}

for (const [name, type] of [['chromium', chromium], ['firefox', firefox]]) {
    const browser = await type.launch({headless: true, executablePath: executable(name, type)});
    try {
        for (const item of cases) {
            const page = await browser.newPage();
            const response = await page.goto(origin + item.url);
            assert.equal(response.status(), 200, `${name}: ${item.url}`);
            await page.waitForFunction(() => globalThis.gooseSolid?.accepted === true);
            const player = page.locator(`[data-example-player="${item.source}"]`);
            assert.equal(await player.count(), 1);
            const explorer = player.locator('.example-file-explorer');
            assert.equal(await explorer.locator('.example-file-tree').isVisible(), item.defaultView === 'tree');
            assert.equal(await explorer.locator('.example-file-list').isVisible(), item.defaultView === 'list');

            // Switch to List so full relative paths are unambiguous, then
            // verify every selected panel is the exact authored source.
            if (item.defaultView === 'tree') {
                await explorer.getByRole('button', {name: 'List', exact: true}).click();
            } else {
                assert.equal(await explorer.locator('.example-file-view').count(), 0);
                assert.equal(await explorer.getByRole('button', {name: 'List', exact: true}).count(), 0);
                assert.equal(await explorer.getByRole('button', {name: 'Tree', exact: true}).count(), 0);
            }
            for (const [index, file] of item.files.entries()) {
                await explorer.getByRole('button', {name: file, exact: true}).click();
                assert.equal(await player.locator(`#example-file-panel-${index} pre code`).textContent(),
                    readFileSync(path.join(item.project, file), 'utf8'), `${name}: ${item.url}/${file}`);
            }
            if (item.defaultView === 'tree') {
                await explorer.getByRole('button', {name: 'Tree', exact: true}).click();
                assert(await explorer.locator('.example-file-tree').isVisible());
                await explorer.getByRole('button', {name: 'List', exact: true}).click();
                assert(await explorer.locator('.example-file-list').isVisible());
            }
            await page.close();
            checks.push({engine: name, url: item.url, defaultView: item.defaultView, controlsSwitch: item.defaultView === 'tree', exactSource: true});
        }
    } finally {
        await browser.close();
    }
}

mkdirSync('build/preview-defaults', {recursive: true});
writeFileSync('build/preview-defaults/browser.json', JSON.stringify({origin, checks, listenerStarted: false}, null, 2) + '\n');
console.log(`PASS preview defaults: ${checks.length} browser observations`);

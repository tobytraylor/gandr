// Current core/extension documentation and exact Source publication.
// The caller owns the native host; this test starts no listener or benchmark.
import assert from 'node:assert/strict';
import {chromium, firefox} from 'playwright';
import {readFileSync, readdirSync, existsSync, mkdirSync, writeFileSync} from 'node:fs';
import path from 'node:path';
import os from 'node:os';
import {fileURLToPath} from 'node:url';
import {testPort} from './ports.mjs';
import {routeSourceBytes} from './route_sources.mjs';
const root = fileURLToPath(new URL('../', import.meta.url));
const origin = process.env.GANDR_SITE_ORIGIN || 'http://127.0.0.1:5575';
testPort(new URL(origin).port, 5575);
const manifest = JSON.parse(readFileSync(path.join(root, 'build/website-source/build/gandr/manifest.json')));
const names = ['auth', 'database', 'i18n', 'ui', 'search', 'prompts'];
const guides = ['auth/guide', 'database/async-tasks', 'database/mutations', 'i18n/guide', 'ui/guide', 'search/guide', 'prompts/guide'];
const checks = [];
function executable(name, type) {
    if (existsSync(type.executablePath())) return type.executablePath();
    const cache = path.join(os.homedir(), '.cache/ms-playwright');
    for (const entry of readdirSync(cache).filter(value => value.startsWith(name === 'chromium' ? 'chromium_headless_shell-' : 'firefox-')).sort().reverse()) {
        const file = path.join(cache, entry, name === 'chromium' ? 'chrome-headless-shell-linux64/chrome-headless-shell' : 'firefox/firefox');
        if (existsSync(file)) return file;
    }
    throw Error('Missing browser ' + name);
}
for (const [engine, type] of [['chromium', chromium], ['firefox', firefox]]) {
    const browser = await type.launch({headless: true, executablePath: executable(engine, type)});
    try {
        const page = await browser.newPage({viewport: {width: 1440, height: 1000}});
        const errors = [];
        page.on('pageerror', error => errors.push(error.message));
        await page.goto(origin + '/');
        const navbar = await page.locator('.nav-links').innerText();
        await page.locator('.nav-links').getByRole('link', {name: 'Extensions', exact: true}).click();
        assert.equal(new URL(page.url()).pathname, '/extensions');
        assert.equal(await page.locator('.extension-card').count(), names.length);
        assert.match(await page.locator('main').innerText(), /optional|replaceable/i);
        for (const name of names) assert.equal(await page.locator(`.extension-card[href="/extensions/${name}"]`).count(), 1);
        assert.equal(await page.locator('.nav-links').innerText(), navbar);
        checks.push({engine, check: 'six current optional extension cards and consistent main navigation'});
        await page.goto(origin + '/learn');
        for (const selector of ['.docs-learn-links', '.docs-reference-links']) {
            const section = page.locator('.docs-sidebar ' + selector + ' .docs-nav-group').filter({has: page.locator('summary').filter({hasText: /^First-party extensions$/})});
            assert.equal(await section.count(), 1);
            for (const slug of ['auth/guide', 'database', 'i18n/guide', 'ui/guide', 'search/guide', 'prompts/guide']) assert.equal(await section.locator(`a[href="/extensions/${slug}"]`).count(), 1);
        }
        checks.push({engine, check: 'Learn and Reference expose the same first-party package guide entry points'});
        for (const slug of [...names, ...guides]) {
            const url = '/extensions/' + slug;
            const entry = manifest.routes.find(route => route.path === url);
            assert(entry, url);
            const response = await page.goto(origin + url);
            assert.equal(response.status(), 200, url);
            assert.equal(await page.locator('.nav-links').innerText(), navbar);
            assert.equal(await page.locator('.docs-sidebar .eyebrow').innerText(), 'EXTENSIONS');
            assert(await page.locator('.extension-sidebar a[aria-current="page"]').isVisible(), `current sidebar link is missing or hidden: ${url}`);
            assert.equal(await page.locator('.extension-sidebar a[href="/learn"]').count(), 1);
            assert(await page.locator('#docs-outline a').count() > 0, url);
            const authored = readFileSync(path.join(root, entry.file), 'utf8');
            const heading = authored.match(/^# (.+)$/m)?.[1];
            assert.equal(await page.locator('h1').innerText(), heading, url);
            const sourceUrl = await page.locator('.nav-source').getAttribute('href');
            await page.goto(origin + sourceUrl);
            assert.deepEqual(await page.locator('.source-input pre code').allTextContents(), routeSourceBytes(root, entry), url);
        }
        checks.push({engine, check: 'all current package introductions/guides have navigation, outlines and exact Markdown/layout/CSS/module source bytes'});
        for (const [old, current] of [['/tools/auth', '/extensions/auth'], ['/tools/database', '/extensions/database'], ['/tools/i18n', '/extensions/i18n'], ['/tools/ui', '/extensions/ui'], ['/tools/search', '/extensions/search'], ['/learn/building/authentication', '/extensions/auth/guide'], ['/learn/building/database-tasks', '/extensions/database/async-tasks'], ['/learn/building/internationalization', '/extensions/i18n/guide']]) {
            assert.equal((await page.goto(origin + old)).status(), 200);
            assert.equal(await page.locator('.nav-source').getAttribute('href'), '/source/page' + current);
        }
        assert.deepEqual(errors, []);
        checks.push({engine, check: 'prior guide URLs retain canonical content without browser errors'});
    } finally {
        await browser.close();
    }
}
mkdirSync(path.join(root, 'build/extensions-review'), {recursive: true});
writeFileSync(path.join(root, 'build/extensions-review/browser-checks.json'), JSON.stringify({origin, checks, listenerStarted: false, fullSuiteRun: false, benchmarksRun: false}, null, 2) + '\n');
console.log(`${checks.length} extension documentation publication observations passed`);

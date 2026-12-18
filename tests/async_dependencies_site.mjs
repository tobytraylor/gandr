// Focused source publication for the dependency-ordering lessons.
import assert from 'node:assert/strict';
import {readFileSync, writeFileSync} from 'node:fs';
import {chromium, firefox} from 'playwright';

const origin = process.env.GANDR_SITE_URL || 'http://127.0.0.1:5575';
const files = ['Wrapped', 'Pipeline', 'Arguments', 'Sequenced', 'Branch', 'Joined'];
const sourceFiles = [...files.map(file => `${file}.gsx`), ...files.map(file => `${file}.js` )];
const observations = [];
for (const [name, engine] of [['chromium', chromium], ['firefox', firefox]]) {
    const browser = await engine.launch({headless: true});
    try {
        const page = await browser.newPage();
        const errors = [];
        page.on('pageerror', error => errors.push(error.message));
        const response = await page.goto(origin + '/learn/concepts/async-dispatch');
        assert.equal(response.status(), 200);
        const snippets = await page.locator('.docs-content pre.docs-code code').allTextContents();
        for (const file of sourceFiles) {
            const expected = readFileSync(`examples/async_dependencies/${file}`, 'utf8');
            assert(snippets.includes(expected), `${name}: exact guide source ${file}`);
        }
        await page.getByRole('heading', {name: 'A pipeline can advance before a sibling finishes', exact: true}).waitFor();
        assert((await page.locator('.docs-content').textContent()).includes('does not enter early and pause inside its body'));
        observations.push(`${name}: twelve exact guide sources and helper/pipeline explanation`);
        const example = await page.goto(origin + '/learn/examples/async-dependencies');
        assert.equal(example.status(), 200);
        await page.waitForFunction(() => globalThis.gooseSolid?.accepted);
        await page.getByRole('button', {name: 'List', exact: true}).click();
        for (const [index, file] of sourceFiles.entries()) {
            const button = page.locator('.example-project-files').getByRole('button', {name: file, exact: true});
            await button.click();
            assert.equal(await button.getAttribute('aria-pressed'), 'true', `${name}: selected ${file}`);
            assert.equal(await page.locator(`#example-file-panel-${index} pre code`).textContent(),
                readFileSync(`examples/async_dependencies/${file}`, 'utf8'));
        }
        assert.equal(await page.getByRole('button', {name: 'Preview', exact: true}).count(), 0);
        assert.deepEqual(errors, []);
        observations.push(`${name}: twelve exact viewer sources, working file selection and code-only labeling`);
    } finally {
        await browser.close();
    }
}
writeFileSync('build/async-dependencies/site-checks.json', JSON.stringify({origin, observations}, null, 2) + '\n');
console.log(`PASS dependency documentation: ${observations.length} browser observations`);

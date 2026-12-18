// Source-backed publication for the modules and record-argument increments.
import assert from 'node:assert/strict';
import {readFileSync, writeFileSync} from 'node:fs';
import {chromium, firefox} from 'playwright';

const origin = process.env.GANDR_SITE_URL || 'http://127.0.0.1:5575';
const observations = [];
for (const [name, engine] of [['chromium', chromium], ['firefox', firefox]]) {
    const browser = await engine.launch({headless: true});
    try {
        const page = await browser.newPage();
        const errors = [];
        page.on('pageerror', error => errors.push(error.message));
        let response = await page.goto(origin + '/learn/building/modules');
        assert.equal(response.status(), 200);
        await page.waitForFunction(() => globalThis.gooseSolid?.accepted);
        const player = page.locator('[data-example-player="ExampleApplicationModulesSource"]');
        await player.getByRole('button', {name: 'List', exact: true}).click();
        for (const [index, file] of ['app.gsx', 'shared/card.gsx', 'helpers/math.goose'].entries()) {
            await player.locator('.example-project-files').getByRole('button', {name: file, exact: true}).click();
            assert.equal(await player.locator(`#example-file-panel-${index} pre code`).textContent(),
                readFileSync('examples/modules/' + file, 'utf8'));
        }
        await player.getByRole('button', {name: 'Preview', exact: true}).click();
        await player.frameLocator('iframe').getByText('Ada', {exact: true}).waitFor();
        await player.frameLocator('iframe').getByText('42', {exact: true}).waitFor();
        await player.getByRole('button', {name: 'Code', exact: true}).click();
        assert(await player.locator('.example-code-panel').isVisible());
        observations.push(`${name}: three exact module sources and actual component/helper preview`);

        response = await page.goto(origin + '/learn/building/server-functions');
        assert.equal(response.status(), 200);
        await page.waitForFunction(() => globalThis.gooseSolid?.accepted);
        const record = page.locator('[data-example-player="ExampleServerRecordParametersSource"]');
        const files = ['RecordParametersComponent.gsx', 'RecordParameters.gsx', 'RecordParametersServer.gsx'];
        for (const [index, file] of files.entries()) {
            await record.locator('.example-project-files').getByRole('button', {name: file, exact: true}).click();
            assert.equal(await record.locator(`#example-file-panel-${index} pre code`).textContent(),
                readFileSync('examples/server_functions/' + file, 'utf8'));
        }
        assert.equal(await record.getByRole('button', {name: 'Preview', exact: true}).count(), 0);
        observations.push(`${name}: three exact record argument sources and code-only labeling`);

        response = await page.goto(origin + '/reference/compiler');
        assert.equal(response.status(), 200);
        const text = await page.locator('.docs-content').textContent();
        for (const code of ['GSX001', 'GSX002', 'GANDR-R001', 'GANDR-R002', 'GANDR-R003']) {
            assert(text.includes(code));
        }
        assert.deepEqual(errors, []);
        observations.push(`${name}: five-code compiler reference and no browser errors`);
    } finally {
        await browser.close();
    }
}
writeFileSync('build/modules-app-workflow/site-checks.json', JSON.stringify({origin, observations}, null, 2) + '\n');
console.log(`PASS module/application/workflow publication: ${observations.length} browser observations`);

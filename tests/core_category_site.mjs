// Focused checks against an already-running local candidate; no listeners started.
import assert from 'node:assert/strict';
import {chromium, firefox} from 'playwright';
import {existsSync, readdirSync, readFileSync, mkdirSync, writeFileSync} from 'node:fs';
import path from 'node:path';
import os from 'node:os';

const origin = process.env.GANDR_SITE_ORIGIN ?? 'http://127.0.0.1:5575';
assert(Number(new URL(origin).port) >= 5575 && Number(new URL(origin).port) <= 5599);
function executable(name, type) {
  if (existsSync(type.executablePath())) return type.executablePath();
  const cache = path.join(os.homedir(), '.cache/ms-playwright');
  for (const entry of readdirSync(cache).filter(x => x.startsWith(name === 'chromium' ? 'chromium_headless_shell-' : 'firefox-')).sort().reverse()) {
    const file = path.join(cache, entry, name === 'chromium' ? 'chrome-headless-shell-linux64/chrome-headless-shell' : 'firefox/firefox');
    if (existsSync(file)) return file;
  }
  throw Error(`Missing ${name}`);
}
const observations = [];
for (const [engine, type] of [['chromium', chromium], ['firefox', firefox]]) {
  const browser = await type.launch({headless: true, executablePath: executable(engine, type)});
  try {
    const page = await browser.newPage({viewport: {width: 1360, height: 900}, reducedMotion: 'reduce'});
    const faults = [];
    page.on('pageerror', error => faults.push(error.message));
    async function visit(route) {
      console.log(`${engine}: ${route}`);
      assert.equal((await page.goto(origin + route, {waitUntil: 'domcontentloaded'})).status(), 200, route);
      await page.waitForFunction(() => globalThis.gooseSolid?.accepted);
    }
    async function text(selector, expected) {
      await page.waitForFunction(({selector, expected}) => [...document.querySelectorAll(selector)].some(el => el.textContent === expected), {selector, expected});
    }
    await visit('/demos/logical-refs');
    await page.getByRole('button', {name: 'Focus input', exact: true}).click();
    assert(await page.getByLabel('Target').evaluate(el => el === document.activeElement));
    assert.deepEqual(await page.evaluate(() => gooseSolid.metrics.refFailures), []);

    await visit('/demos/callback-flush');
    await page.getByRole('button', {name: 'Run callback', exact: true}).click();
    await text('p', 'Committed text: old');
    assert.deepEqual(await page.locator('p').allTextContents(), ['Count: 2', 'Projected number: 2', 'Current text: π 🪿', 'Committed text: old']);

    await visit('/demos/callback-argument-snapshots');
    await page.getByRole('button', {name: 'Run', exact: true}).click();
    await text('p', 'Count: 1');
    await text('p', 'Captured count: 0');
    await page.getByRole('button', {name: 'Run twice', exact: true}).click();
    await text('p', 'Count: 3');
    await text('p', 'Captured count: 2');
    await page.getByRole('button', {name: 'Run text', exact: true}).click();
    await text('p', 'Current text: after-again');
    await text('p', 'Captured text: before π 🪿');
    await text('p', 'Returned text: before π 🪿');
    await page.getByRole('button', {name: 'Run record', exact: true}).click();
    await text('p', 'Profile count: 5');
    await text('p', 'Captured profile count: 4');
    await page.getByRole('button', {name: 'Run literal', exact: true}).click();
    await text('p', 'Captured text: literal π 🪿');
    await text('p', 'Returned text: literal π 🪿');
    await page.getByRole('button', {name: 'Run flag', exact: true}).click();
    await text('p', 'Flag: true');
    await text('p', 'Captured flag: false');

    await visit('/demos/keyed-callback-flush');
    const runs = page.getByRole('button', {name: 'Run', exact: true});
    await runs.nth(1).click();
    await text('li span', '3');
    const retires = page.getByRole('button', {name: 'Retire', exact: true});
    await retires.first().click();
    await page.waitForFunction(() => document.querySelectorAll('li').length === 1);
    assert.equal(await page.locator('body').getByText('99', {exact: true}).count(), 0);
    assert(await page.getByRole('button', {name: 'Reverse', exact: true}).isDisabled());
    assert(await page.getByRole('button', {name: 'Remove', exact: true}).isDisabled());

    await visit('/demos/flush-values');
    await page.getByRole('button', {name: 'Flush value', exact: true}).click();
    await text('p', 'Current flag: true');
    assert.deepEqual(await page.locator('p').allTextContents(), ['Count: 4', 'Committed number: 0', 'Projected number: 4', 'After the drain: 4', 'Current text: π 🪿', 'Committed text: old', 'Projected text: π 🪿', 'Current flag: true', 'Committed flag: false']);

    await visit('/demos/record-text-arguments');
    await text('p', '3');
    await page.getByRole('button', {name: 'Exact UTF-8', exact: true}).click();
    await text('p', '7');
    await page.getByRole('button', {name: 'Empty UTF-8', exact: true}).click();
    await text('p', '1');

    await visit('/demos/ancestor-context');
    await page.getByRole('button', {name: 'Label', exact: true}).click();
    await text('p', 'Label: Bea π 🪿');
    await page.getByRole('button', {name: 'Active', exact: true}).click();
    await text('p', 'Active: true');

    await visit('/demos/context-callback');
    await page.getByRole('button', {name: 'Select', exact: true}).click();
    await text('p', 'Total: 5');

    await visit('/demos/collection-structure');
    await page.getByRole('button', {name: 'Duplicate first', exact: true}).click();
    await text('p', '3');
    await page.getByRole('button', {name: 'Remove first', exact: true}).click();
    await text('p', '2');

    await visit('/demos/collection-insert');
    await page.locator('li').first().getByRole('button').click();
    await page.locator('li').first().getByRole('button', {name: '1', exact: true}).waitFor();
    await page.getByRole('button', {name: 'Insert key 3', exact: true}).click();
    await page.waitForFunction(() => document.querySelectorAll('li').length === 3);
    assert.deepEqual(await page.locator('li > span').allTextContents(), ['1', '3', '2']);
    assert.equal(await page.locator('li').first().getByRole('button').textContent().then(x => x.trim()), '1');
    assert(await page.getByRole('button', {name: 'Insert key 3', exact: true}).isDisabled());

    await visit('/demos/collection-clear');
    await page.locator('li').first().getByRole('button').click();
    await page.locator('li').first().getByRole('button', {name: '1', exact: true}).waitFor();
    await page.getByRole('button', {name: 'Clear rows', exact: true}).click();
    await page.waitForFunction(() => document.querySelectorAll('li').length === 0);
    await page.getByRole('button', {name: 'Repopulate key 1', exact: true}).click();
    await page.locator('li').first().getByRole('button', {name: '0', exact: true}).waitFor();
    assert(await page.getByRole('button', {name: 'Repopulate key 1', exact: true}).isDisabled());

    await visit('/demos/enum-context');
    await page.getByRole('button', {name: 'Update', exact: true}).click();
    await text('p', 'Locale.es');
    await visit('/demos/record-enum');
    await page.getByRole('button', {name: 'Update', exact: true}).click();
    await text('p', '3');
    await text('p', 'Locale.es');

    await visit('/demos/keyed-callbacks');
    const firstRow = page.locator('li').first();
    await firstRow.getByRole('button', {name: 'Forward', exact: true}).first().click();
    await text('p', 'Total 1');
    await firstRow.getByRole('button', {name: 'Forward', exact: true}).nth(1).click();
    await firstRow.getByRole('button', {name: 'Local 1', exact: true}).waitFor();
    await page.getByRole('button', {name: 'Reverse', exact: true}).click();
    await page.locator('li').last().getByRole('button', {name: 'Local 1', exact: true}).waitFor();
    await page.getByRole('button', {name: 'Remove first', exact: true}).click();
    await page.waitForFunction(() => document.querySelectorAll('li').length === 1);
    assert(await page.getByRole('button', {name: 'Remove first', exact: true}).isDisabled());
    await page.locator('li').first().getByRole('button', {name: 'Forward', exact: true}).first().click();
    await text('p', 'Total 2');

    await visit('/demos/keyed-context-callbacks');
    await page.locator('li').first().getByRole('button', {name: 'Inherited', exact: true}).click();
    await text('p', 'Total 10');
    await page.locator('li').first().getByRole('button', {name: 'Inherited local', exact: true}).click();
    await page.locator('li').first().getByRole('button', {name: 'Local 1', exact: true}).waitFor();
    await page.getByRole('button', {name: 'Reverse', exact: true}).click();
    await page.locator('li').last().getByRole('button', {name: 'Local 1', exact: true}).waitFor();
    await page.locator('li').last().getByRole('button', {name: 'Inherited local', exact: true}).click();
    await page.locator('li').last().getByRole('button', {name: 'Local 2', exact: true}).waitFor();
    await page.getByRole('button', {name: 'Remove first', exact: true}).click();
    await page.waitForFunction(() => document.querySelectorAll('li').length === 1);
    await page.locator('li').first().getByRole('button', {name: 'Inherited', exact: true}).click();
    await text('p', 'Total 20');

    await visit('/demos/record-leaf-updates');
    await page.getByRole('button', {name: 'Age', exact: true}).click();
    await text('p', '38');
    await text('p', 'Ada');
    await page.getByRole('button', {name: 'Name', exact: true}).click();
    await text('p', 'Bea');
    await page.getByRole('button', {name: 'Offset', exact: true}).click();
    await text('p', '39');

    await visit('/demos/nested-record-leaf-updates');
    await page.getByRole('button', {name: 'Home city', exact: true}).click();
    await text('p', 'Golden');
    assert.deepEqual(await page.locator('p').allTextContents(), ['Golden', '80302', 'Denver', 'true']);
    await page.getByRole('button', {name: 'Deactivate', exact: true}).click();
    await text('p', 'false');
    assert.deepEqual(await page.locator('p').allTextContents(), ['Boulder', '80302', 'Denver', 'false']);

    await visit('/demos/returning-callbacks');
    await text('p', '13');
    await page.getByRole('button', {name: 'Amount', exact: true}).click();
    await text('p', '14');
    await page.getByRole('button', {name: 'Offset', exact: true}).click();
    await text('p', '15');

    await visit('/demos/returning-context-callback');
    await text('p', '13');
    await page.getByRole('button', {name: 'Offset', exact: true}).click();
    await text('p', '14');

    await visit('/demos/returning-callback-scalars');
    assert.deepEqual(await page.locator('p').allTextContents(), ['false', 'Bea π 🪿', 'true', 'Bea π 🪿', 'Bea π 🪿', '3', 'true']);
    await page.getByRole('button', {name: 'Disable', exact: true}).click();
    await page.waitForFunction(() => document.querySelectorAll('p')[3]?.textContent === 'off');
    assert.deepEqual(await page.locator('p').allTextContents(), ['true', 'Bea π 🪿', 'true', 'off', 'Bea π 🪿', '3', 'false']);
    await page.getByRole('button', {name: 'Rename', exact: true}).click();
    await text('p', 'Ada 🪿');
    await page.getByRole('button', {name: 'Zero amount', exact: true}).click();
    await page.waitForFunction(() => document.querySelectorAll('p')[2]?.textContent === 'false');

    await visit('/demos/returning-record-projections');
    assert.deepEqual(await page.locator('p').allTextContents(), ['minor', 'Ada', '3']);
    await page.getByRole('button', {name: 'Lower threshold', exact: true}).click();
    await text('p', 'adult');
    assert.deepEqual(await page.locator('p').allTextContents(), ['adult', 'Ada', '3']);
    await page.getByRole('button', {name: 'Promote', exact: true}).click();
    await text('p', 'Bea π 🪿');
    assert.deepEqual(await page.locator('p').allTextContents(), ['adult', 'Bea π 🪿', '11']);

    await visit('/demos/returning-enum-results');
    await text('p', 'Locale.en');
    await page.getByRole('button', {name: 'Spanish', exact: true}).click();
    await text('p', 'Locale.es');
    await page.getByRole('button', {name: 'English', exact: true}).click();
    await text('p', 'Locale.en');
    await page.getByRole('button', {name: 'Prefer Spanish', exact: true}).click();
    await text('p', 'Locale.es');

    await visit('/demos/enum-effects');
    await text('p', 'Locale.en');
    await page.getByRole('button', {name: 'Update', exact: true}).click();
    await text('p', 'Locale.es');
    await page.getByRole('button', {name: 'Keep', exact: true}).click();
    assert.deepEqual(await page.locator('p').allTextContents(), ['Locale.es']);

    await visit('/learn/building/modules');
    const textRecordGroup = page.locator('[data-example-player="ExampleRecordTextArgumentsSource"]');
    await textRecordGroup.getByRole('button', {name: 'List', exact: true}).click();
    for (const file of ['App.gsx', 'helpers/people.goose']) {
      await textRecordGroup.getByRole('button', {name: file, exact: true}).click();
      assert.equal(await textRecordGroup.locator('pre code:visible').textContent(), readFileSync('examples/modules/record-text-args/' + file, 'utf8'));
    }

    await visit('/learn/concepts/context');
    for (const [component, file] of [['ExampleAncestorContextSource', 'examples/reactivity/AncestorContext.gsx'], ['ExampleContextCallbackSource', 'examples/reactivity/ContextCallback.gsx'], ['ExampleReturningContextCallbackSource', 'examples/components/ReturningContextCallback.gsx']]) {
      const code = page.locator(`[data-example-player="${component}"] .example-code-panel pre`);
      assert.equal(await code.textContent(), readFileSync(file, 'utf8'), file);
    }
    for (const [route, component, file] of [
      ['/reference/refs', 'ExampleLogicalRefsSource', 'examples/reactivity/LogicalRef.gsx'],
      ['/reference/flush', 'ExampleFlushValuesSource', 'examples/reactivity/FlushValue.gsx'],
      ['/reference/flush', 'ExampleCallbackFlushSource', 'examples/components/CallbackFlush.gsx'],
      ['/reference/flush', 'ExampleKeyedCallbackFlushSource', 'examples/reactivity/KeyedCallbackFlush.gsx'],
      ['/reference/latest', 'ExampleAsyncLatestSource', 'examples/async_latest/Component.gsx'],
      ['/reference/resources', 'ExampleResourceContractsSource', 'examples/resources/ResponseBody.gsx'],
      ['/reference/effect', 'ExampleEffectCapturedCleanupSource', 'examples/reactivity/EffectCapturedCleanup.gsx'],
      ['/reference/effect', 'ExampleEffectTextCleanupSource', 'examples/reactivity/EffectTextCleanup.gsx'],
      ['/learn/concepts/stores', 'ExampleRecordLeafUpdatesSource', 'examples/reactivity/LeafTracking.gsx'],
      ['/learn/concepts/stores', 'ExampleNestedRecordLeafUpdatesSource', 'examples/reactivity/NestedLeafTracking.gsx'],
      ['/learn/concepts/async', 'ExampleAsyncVarInitializerSource', 'examples/async/VarInitializer.gsx'],
      ['/learn/concepts/async', 'ExampleAsyncMutableAssignmentSource', 'examples/async/MutableAssignment.gsx'],
      ['/learn/concepts/async', 'ExampleAsyncMutableTextSource', 'examples/async/MutableText.gsx'],
      ['/learn/concepts/async', 'ExampleAsyncMutableRecordSource', 'examples/async/MutableRecord.gsx'],
      ['/learn/building/modules', 'ExampleRecordTextArgumentsSource', 'examples/modules/record-text-args/App.gsx'],
      ['/learn/concepts/context', 'ExampleKeyedContextCallbacksSource', 'examples/reactivity/KeyedContextCallbacks.gsx'],
      ['/learn/concepts/context', 'ExampleReturningContextCallbackSource', 'examples/components/ReturningContextCallback.gsx'],
      ['/reference/callbacks', 'ExampleReturningRecordProjectionSource', 'examples/components/ReturningRecordProjection.gsx'],
      ['/reference/callbacks', 'ExampleReturningEnumResultSource', 'examples/components/ReturningEnumResult.gsx'],
      ['/reference/callbacks', 'ExampleReturningCallbacksSource', 'examples/components/ReturningCallback.gsx'],
      ['/reference/callbacks', 'ExampleReturningCallbackScalarsSource', 'examples/components/ReturningCallbackScalars.gsx'],
      ['/reference/callbacks', 'ExampleCallbackArgumentSnapshotsSource', 'examples/components/CallbackArgumentSnapshot.gsx'],
      ['/reference/context', 'ExampleReturningContextCallbackSource', 'examples/components/ReturningContextCallback.gsx'],
      ['/learn/concepts/async', 'ExampleNestedAsyncRecordsSource', 'examples/async_records/NestedViewComponent.gsx'],
    ]) {
      await visit(route);
      const code = page.locator(`[data-example-player="${component}"] .example-code-panel pre`).first();
      assert.equal(await code.textContent(), readFileSync(file, 'utf8'), file);
    }
    for (const [route, component, directory, files] of [
      ['/reference/effect', 'ExampleEnumEffectsSource', 'examples/server_enums/', ['EnumEffect.gsx', 'messages.goose']],
      ['/reference/callbacks', 'ExampleReturningEnumResultSource', 'examples/', ['components/ReturningEnumResult.gsx', 'server_enums/messages.goose']],
      ['/reference/effect', 'ExampleEffectTextCleanupSource', 'examples/reactivity/', ['EffectTextCleanup.gsx', 'effect-text-support.goose']],
      ['/learn/concepts/async', 'ExampleAsyncMutableRecordSource', 'examples/async/', ['MutableRecord.gsx', 'MutableRecord.js', 'capabilities.goose']],
    ]) {
      await visit(route);
      const group = page.locator(`[data-example-player="${component}"]`);
      const listView = group.getByRole('button', {name: 'List', exact: true});
      if (await listView.count()) await listView.click();
      for (const file of files) {
        await group.getByRole('button', {name: file, exact: true}).click();
        assert.equal(await group.locator('pre code:visible').textContent(), readFileSync(directory + file, 'utf8'));
      }
    }
    await visit('/learn/examples/native-stream-wake');
    const nativeCode = page.locator('.example-code-panel pre').first();
    assert.equal(await nativeCode.textContent(), readFileSync('packages/runtime/streams/native_wake/stream_native_wake.goose', 'utf8'));
    assert.deepEqual(faults, []);
    observations.push({engine, unicodeAndBooleanContext: true, inheritedCallback: true, structuralDrafts: true, retainedInsertionState: true, clearRetiresRowState: true, nominalEnums: true, keyedCallbackForwarding: true, newCoreSourceFidelity: true, exactDocumentationSource: true});
  } finally {
    await browser.close();
  }
}
const reportDirectory = process.env.GANDR_CORE_SITE_OUTPUT ?? 'build/dec20-batch';
mkdirSync(reportDirectory, {recursive: true});
writeFileSync(path.join(reportDirectory, 'core-category-site.json'), JSON.stringify({origin, observations, listenerStarted: false, fullSuiteRun: false}, null, 2) + '\n');
console.log('PASS core category live demos and exact documentation source in Chromium/Firefox');

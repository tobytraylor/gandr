import assert from 'node:assert/strict';
import {execFileSync} from 'node:child_process';
import {createHash} from 'node:crypto';
import {readFileSync, mkdirSync, writeFileSync, renameSync, rmSync} from 'node:fs';
import path from 'node:path';
import {chromium, firefox} from 'playwright';
import {startFeatureFixture} from './application_feature_fixture.mjs';

const root = path.resolve(new URL('..', import.meta.url).pathname);
const ids = ['modules','i18n-gsx','callback-reset','nested-records','keyed-checkbox','indexed-draft','async-checkbox','async-choice','record-callback','enum-callback','record-effect','imported-record','record-arguments'];
const profileIndex = process.argv.indexOf('--profile');
const requested = profileIndex >= 0 ? process.argv[profileIndex + 1] : undefined;
if (profileIndex >= 0 && !requested) throw new Error('--profile requires an id');
const runIds = requested ? ids.filter(id => id === requested) : ids;
if (requested && runIds.length !== 1) throw new Error(`unknown --profile: ${requested}`);
const hash = bytes => createHash('sha256').update(bytes).digest('hex');
const file = p => ({path:p,sha256:hash(readFileSync(path.join(root,p)))});
const capturePlan = id => { const raw=execFileSync(path.join(root,'scripts/gsexamples'),['--verification-plan',id],{cwd:root}); const plan=JSON.parse(raw); assert.equal(readFileSync(path.join(root,plan.out,'source-inputs.json'),'utf8'),raw.toString(),`${id} source marker is stale`); return {raw,plan}; };
const checks = new Map(ids.map(id => [id, []]));

async function settle(page) { await page.waitForFunction(() => globalThis.gooseSolid?.accepted === true); }
async function exercise(id, page) {
  await settle(page);
  const body = page.locator('body'); assert((await body.textContent()).length > 0);
  const trace = await page.evaluate(() => globalThis.gooseSolid?.tasks?.trace?.length ?? 0);
  assert.equal(trace, 0, `${id} must resume supplied native state without refetch`);
  checks.get(id).push('hydrated-native-state');
  if (id === 'i18n-gsx') { await page.getByRole('button',{name:'Español',exact:true}).click(); await page.getByText('¡Hola, Ada!',{exact:true}).waitFor(); await page.getByRole('button',{name:'Fewer messages',exact:true}).click(); await page.getByText('Exactamente un mensaje',{exact:true}).waitFor(); }
  else if (id === 'callback-reset') { await page.getByRole('button',{name:'Increment',exact:true}).click(); await page.getByText('4',{exact:true}).waitFor(); await page.getByRole('button',{name:'Reset',exact:true}).click(); await page.getByText('0',{exact:true}).waitFor(); }
  else if (id === 'keyed-checkbox') { const box=page.locator('input[type=checkbox]').first(); await box.check(); await page.getByRole('button',{name:'Reverse',exact:true}).click(); assert(await page.locator('input[type=checkbox]').last().isChecked()); }
  else if (id === 'async-checkbox') { const box=page.locator('input[type=checkbox]'); await box.uncheck(); await page.waitForFunction(()=>document.querySelector('[data-gs-text]')?.textContent==='0'); await box.check(); await page.waitForFunction(()=>document.querySelector('[data-gs-text]')?.textContent==='1'); }
  else if (id === 'async-choice') { const select=page.locator('select').first(); await select.selectOption('pro'); await page.waitForFunction(()=>document.querySelector('main p')?.textContent==='pro'); }
  else if (id === 'nested-records') { await page.getByRole('button',{name:'Move',exact:true}).click(); await page.getByText('Boulder',{exact:true}).waitFor(); }
  else if (id === 'indexed-draft') { await page.getByRole('button',{name:'Toggle selected',exact:true}).click(); await page.getByText(/inactive/).waitFor(); }
  else if (id === 'record-callback') { await page.getByRole('button',{name:'Save profile',exact:true}).click(); await page.getByText('Bea',{exact:true}).waitFor(); }
  else if (id === 'enum-callback') { await page.getByRole('button').first().click(); await page.getByText(/Hola, Ada/).waitFor(); }
  else if (id === 'record-effect') {
    const initial = await page.evaluate(() => window.__recordEffectLogs.slice());
    assert(initial.some(item => item.text.includes('profile-age=37')));
    await page.getByRole('button',{name:'Update profile',exact:true}).click();
    await page.getByText('Bea (38)',{exact:true}).waitFor();
    const update = await page.evaluate(() => window.__recordEffectLogs.at(-1));
    assert(update.text.includes('profile-age=38') && update.dom === 'Bea (38)');
    const count = await page.evaluate(() => window.__recordEffectLogs.length);
    await page.getByRole('button',{name:'Repeat profile',exact:true}).click();
    await page.waitForTimeout(0);
    assert.equal(await page.evaluate(() => window.__recordEffectLogs.length), count);
    await page.getByRole('button',{name:'Rename profile',exact:true}).click();
    await page.getByText('Cam (38)',{exact:true}).waitFor();
    const rename = await page.evaluate(() => window.__recordEffectLogs.at(-1));
    assert(rename.text.includes('profile-age=38') && rename.dom === 'Cam (38)');
  }
  else if (id === 'record-arguments') {
    assert.equal(await page.evaluate(()=>gooseSolid.metrics.textWrites.length),0,'native record image resumes without initial text writes');
    await page.getByText('3 (true)',{exact:true}).waitFor();
    assert.deepEqual(await page.locator('p').last().locator('[data-gs-text]').allTextContents(),['3','summary']);
    await page.getByRole('button',{name:'Increment',exact:true}).click();
    await page.getByText('4 (true)',{exact:true}).waitFor();
    assert.deepEqual(await page.locator('p').last().locator('[data-gs-text]').allTextContents(),['4','summary']);
    await page.getByRole('button',{name:'Zero',exact:true}).click();
    await page.getByText('1 (false)',{exact:true}).waitFor();
    assert.deepEqual(await page.locator('p').last().locator('[data-gs-text]').allTextContents(),['1','summary']);
    const writes = await page.evaluate(()=>gooseSolid.metrics.textWrites.length);
    await page.getByRole('button',{name:'Zero',exact:true}).click();
    await page.evaluate(()=>new Promise(resolve=>queueMicrotask(resolve)));
    assert.equal(await page.evaluate(()=>gooseSolid.metrics.textWrites.length),writes);
  }
  else if (id === 'imported-record') {
    await page.getByRole('button',{name:'Increment',exact:true}).click();
    await page.getByText('3 (true)',{exact:true}).waitFor();
    await page.getByRole('button',{name:'Zero',exact:true}).click();
    await page.getByText('0 (false)',{exact:true}).waitFor();
  }
  else { assert.match(await body.textContent(),/Ada|42|module/i); }
  checks.get(id).push('actual-controls');
}

for (const id of runIds) {
  const captured = capturePlan(id), p = captured.plan; const fixture = await startFeatureFixture(root,p);
  try {
    for (const [name, type] of [['chromium',chromium],['firefox',firefox]]) {
      const browser = await type.launch({headless:true});
      try { const page = await browser.newPage(); if (id === 'record-effect') await page.addInitScript(() => { window.__recordEffectLogs=[]; window.__recordEffectBuffer=''; const original=console.log; console.log=(...args) => { window.__recordEffectBuffer += args.join(' '); let newline; while ((newline=window.__recordEffectBuffer.indexOf('\n')) >= 0) { const text=window.__recordEffectBuffer.slice(0,newline); window.__recordEffectBuffer=window.__recordEffectBuffer.slice(newline+1); window.__recordEffectLogs.push({text,dom:document.querySelector('main p')?.textContent || ''}); } original(...args); }; }); await page.goto(fixture.origin+'/'); await exercise(id,page); if (page.url().startsWith(fixture.origin)) checks.get(id).push(`${name}-observed`); }
      finally { await browser.close(); }
    }
  } finally { await fixture.close(); }
  assert.equal(execFileSync(path.join(root,'scripts/gsexamples'),['--verification-plan',id],{cwd:root}).toString(),captured.raw.toString(),`${id} source inputs changed during browser proof`);
  assert.deepEqual(checks.get(id),['hydrated-native-state','actual-controls','chromium-observed','hydrated-native-state','actual-controls','firefox-observed']);
  const manifestPath = `${p.out}/browser-fixture.json`; const manifest = JSON.parse(readFileSync(path.join(root,manifestPath)));
  const source = file(p.entry); const artifacts = [manifestPath,manifest.initial.html.path,manifest.initial.state.path,manifest.nativeProof.log.path,manifest.nativeBinary.path,p.out+'/manifest.json',p.out+'/'+p.namespace+'.goose',p.out+'/client.goose',p.publicWasm].map(file);
  const harness = file('tests/application_features_browser.mjs');
  const tests = ['native-proof','chromium-controls','firefox-controls'].map(id0=>({id:id0,status:'passed',target:id,profile:p.profile,sourceSha256:source.sha256}));
  const receipt = {version:2,examples:[{id,profile:p.profile,source,artifacts,sourcePlan:file(`${p.out}/source-inputs.json`),host:file('tests/application_feature_fixture.mjs'),harness,requiredTests:tests.map(({id})=>({id})),tests}]};
  const receiptDir=path.join(root,'build/example-verification'); mkdirSync(receiptDir,{recursive:true});
  const destination=path.join(receiptDir,`${id}.json`), temporary=`${destination}.${process.pid}.tmp`;
  writeFileSync(temporary,JSON.stringify(receipt,null,2)+'\n');
  try { execFileSync(path.join(root,'scripts/gexample-verify'),[temporary],{cwd:root,stdio:'inherit'}); renameSync(temporary,destination); }
  finally { rmSync(temporary,{force:true}); }
}
mkdirSync(path.join(root,'build/application-features'),{recursive:true}); writeFileSync(path.join(root,'build/application-features','browser-report.json'),JSON.stringify({format:1,status:'passed',profiles:runIds,checks:Object.fromEntries(runIds.map(id=>[id,checks.get(id)]))},null,2)+'\n');
console.log(`PASS application feature browser proofs: ${runIds.length} profiles × Chromium/Firefox`);

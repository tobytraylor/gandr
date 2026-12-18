import assert from 'node:assert/strict';
import {writeFileSync,mkdirSync} from 'node:fs';
import {chromium,firefox} from 'playwright';

// The reactor owns the route wiring. This harness is intentionally kept
// separate from the native/Wasm conformance test so it can run after the root
// integrates /async-checkbox into the development server.
const origin=process.env.GANDR_SITE_URL||'http://127.0.0.1:5575';
const checks=[];
for(const [name,type] of [['chromium',chromium],['firefox',firefox]]) {
const browser=await type.launch({headless:true});
try {
  const page=await browser.newPage();
  const errors=[]; page.on('pageerror',error=>errors.push(error.message));
  await page.goto(`${origin}/async-checkbox`);
  await page.waitForFunction(()=>globalThis.gooseSolid?.accepted===true);
  assert.equal(await page.evaluate(()=>gooseSolid.tasks.trace.length),0,'hydration must not refetch the completed SSR state');
  const checkbox=page.locator('input[type=checkbox]');
  assert.equal(await checkbox.isChecked(),true);
  await checkbox.uncheck();
  await page.waitForFunction(()=>document.querySelector('[data-gs-text]')?.textContent==='0');
  assert.equal(await checkbox.isChecked(),false);
  await checkbox.check();
  await page.waitForFunction(()=>document.querySelector('[data-gs-text]')?.textContent==='1');
  assert.equal(await checkbox.isChecked(),true);
  const invalid=await page.evaluate(()=>globalThis.gooseSolid.exports.event_checked(0,2));
  assert.equal(invalid,0n);
  assert.deepEqual(errors,[]);
  checks.push({engine:name,initialNoRefetch:true,toggles:2,invalidPayloadRejected:true});
  console.log(`B264 ${name} async checkbox browser checks passed`);
} finally { await browser.close(); }
}
mkdirSync('build/away-dec16',{recursive:true});
writeFileSync('build/away-dec16/async-checkbox-browser.json',JSON.stringify({origin,checks},null,2)+'\n');

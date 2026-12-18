import assert from 'node:assert/strict';
import {readFileSync,writeFileSync,existsSync,readdirSync} from 'node:fs';
import {createHash} from 'node:crypto';import {fileURLToPath} from 'node:url';import os from 'node:os';import path from 'node:path';
import {chromium,firefox} from 'playwright';
import {profilePlan,writeProfileEvidence} from './profile_evidence.mjs';import {verifyForms} from './forms.mjs';
const root=fileURLToPath(new URL('../',import.meta.url)),origin='http://127.0.0.1:5575',captured=profilePlan(root,'forms'),proof=await verifyForms(),checks=proof.checks,observations=[];
function executable(name,type){if(existsSync(type.executablePath()))return type.executablePath();const cache=path.join(os.homedir(),'.cache/ms-playwright');for(const d of readdirSync(cache).filter(d=>d.startsWith(name==='chromium'?'chromium_headless_shell-':'firefox-')).sort((a,b)=>b.localeCompare(a,undefined,{numeric:true}))){const file=path.join(cache,d,name==='chromium'?'chrome-headless-shell-linux64/chrome-headless-shell':'firefox/firefox');if(existsSync(file))return file;}}
for(const[name,type]of[['chromium',chromium],['firefox',firefox]]){
 const browser=await type.launch({headless:true,executablePath:executable(name,type)});
 try{
  const page=await browser.newPage(),errors=[];page.on('pageerror',e=>errors.push(String(e)));
  assert.equal((await page.goto(origin+'/forms')).status(),200);await page.waitForFunction(()=>globalThis.gooseSolid?.accepted);
  assert.equal(await page.getByRole('combobox').inputValue(),'pro');assert(await page.getByRole('radio',{name:'Email',exact:true}).isChecked());assert.equal(await page.evaluate(()=>gooseSolid.metrics.propertyWrites.length),0);await page.evaluate(()=>globalThis.formSession=42);
  await page.getByLabel('Name',{exact:true}).fill('Ada 🪿');await page.getByRole('combobox').selectOption('basic');await page.getByRole('radio',{name:'SMS',exact:true}).check();await page.getByRole('button',{name:'Save preferences',exact:true}).click();await page.waitForFunction(()=>gooseSolid.exports.read(6)===1n);
  assert.equal(await page.evaluate(()=>formSession),42);assert.match(await page.locator('#solid-view').textContent(),/Saved name: Ada 🪿/);assert.match(await page.locator('#solid-view').textContent(),/Saved plan: basic/);assert.match(await page.locator('#solid-view').textContent(),/Saved contact: sms/);observations.push(name+': native selection resumes without property writes; edited text/select/radio values submit without navigation');
  await page.getByRole('combobox').selectOption('pro');await page.getByRole('radio',{name:'Email',exact:true}).check();await page.getByRole('button',{name:'Use defaults',exact:true}).click();await page.waitForFunction(()=>document.querySelector('input[name="name"]').value==='Goose');assert.equal(await page.getByRole('combobox').inputValue(),'basic');assert(await page.getByRole('radio',{name:'SMS',exact:true}).isChecked());assert.equal(await page.evaluate(()=>gooseSolid.exports.read(6)),1n);
  await page.getByLabel('Name',{exact:true}).press('Enter');await page.waitForFunction(()=>gooseSolid.exports.read(6)===2n);observations.push(name+': ordinary signal writes update controls and Enter submits through the same handler');
  await page.getByLabel('Name',{exact:true}).fill('');await page.getByRole('button',{name:'Save preferences',exact:true}).click();assert.equal(await page.evaluate(()=>gooseSolid.exports.read(6)),2n);observations.push(name+': native required validation prevents an empty submission');
  const response=await page.request.get(origin+'/forms.wasm');assert.equal(createHash('sha256').update(await response.body()).digest('hex'),createHash('sha256').update(readFileSync(root+captured.plan.publicWasm)).digest('hex'));
  if(!process.argv.includes('--runtime-only')){
   await page.goto(origin+'/examples/forms');assert.equal(await page.locator('#example-code-panel > pre > code').textContent(),readFileSync(root+captured.plan.entry,'utf8'));await page.waitForFunction(()=>globalThis.gooseSolid?.accepted);await page.getByRole('button',{name:'Preview',exact:true}).click();const handle=await page.locator('#example-preview-panel iframe').elementHandle();let frame;for(let i=0;i<300;i++){frame=await handle.contentFrame();if(frame&&await frame.evaluate(()=>globalThis.gooseSolid?.accepted===true))break;await new Promise(r=>setTimeout(r,10));}assert(await frame.evaluate(()=>globalThis.gooseSolid?.accepted));assert.equal(await frame.getByRole('combobox').inputValue(),'pro');
   await page.goto(origin+'/learn/building/forms');assert.equal(await page.locator('.docs-example-player pre code').textContent(),readFileSync(root+captured.plan.entry,'utf8'));observations.push(name+': exact source and live preview are published in the explorer and Learn');
  }
  assert.deepEqual(errors,[]);checks.push(name+'-form-controls');
 }finally{await browser.close();}
}
checks.push('served-model-match');if(!process.argv.includes('--runtime-only'))writeProfileEvidence(root,captured,checks,['conformance','conformance.wasm','ready.bin','native-output.txt'].map(f=>captured.plan.out+'/'+f));writeFileSync(root+'build/forms/browser-checks.json',JSON.stringify({checks,observations,fullSuiteRun:false,additionalHardening:'B150'},null,2)+'\n');console.log(observations.length,'normal form browser observations passed');

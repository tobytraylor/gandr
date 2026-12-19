// Real async owner: focus changes must not restart an unrelated in-flight read.
import assert from 'node:assert/strict';
import {existsSync,readdirSync,readFileSync,writeFileSync} from 'node:fs';
import path from 'node:path';
import os from 'node:os';
import {fileURLToPath} from 'node:url';
import {chromium,firefox} from 'playwright';
import {startFeatureFixture} from './application_feature_fixture.mjs';
import {testPort} from './ports.mjs';
const root=fileURLToPath(new URL('../',import.meta.url)),out=path.join(root,'build/async-focus');testPort(5589,5589);
const supplied=process.env.GANDR_ASYNC_FOCUS_SITE;
const fixture=supplied?{origin:supplied,close:async()=>{}}:await startFeatureFixture(root,{id:'async-focus',out:'build/async-focus',publicWasm:'build/public/async-focus.wasm'}),checks=[];
function executable(name,type){if(existsSync(type.executablePath()))return type.executablePath();for(const d of readdirSync(path.join(os.homedir(),'.cache/ms-playwright')).sort().reverse()){if(!d.startsWith(name==='chromium'?'chromium_headless_shell-':'firefox-'))continue;const p=path.join(os.homedir(),'.cache/ms-playwright',d,name==='chromium'?'chrome-headless-shell-linux64/chrome-headless-shell':'firefox/firefox');if(existsSync(p))return p;}throw Error('missing '+name);}
try{
 for(const[name,type]of[['chromium',chromium],['firefox',firefox]]){
  const browser=await type.launch({headless:true,executablePath:executable(name,type)});
  try{
   const page=await browser.newPage();let requests=0;const errors=[];page.on('pageerror',e=>errors.push(String(e)));page.on('request',r=>{if(r.url().includes('/compiled-async/input/'))requests++;});
   await page.goto(supplied?fixture.origin+'/demos/async-focus':fixture.origin);await page.waitForFunction(()=>globalThis.gooseSolid?.accepted);
   const input=page.locator('input');assert.equal(await page.locator('section p').first().textContent(),'Idle');assert.equal(requests,0);
   await input.focus();await page.waitForFunction(()=>document.querySelector('section p')?.textContent==='Editing');
   await input.evaluate(el=>el.blur());await page.waitForFunction(()=>document.querySelector('section p')?.textContent==='Idle');assert.equal(requests,0);
   checks.push({engine:name,check:'focus and blur publish local async-component state without refetch'});
   let begin,release;const started=new Promise(r=>begin=r),completion=new Promise(r=>release=r);
   await page.route('**/compiled-async/input/7',async route=>{begin();await completion;await route.fulfill({status:200,contentType:'text/plain',body:'8'});});
   await page.getByRole('button',{name:'Reload settings',exact:true}).click();await started;await input.focus();assert.equal(requests,1);release();
   await page.waitForFunction(()=>document.querySelectorAll('section p')[1]?.textContent==='Settings: 8');assert.equal(await page.locator('section p').first().textContent(),'Editing');assert.equal(requests,1);assert.deepEqual(errors,[]);
   checks.push({engine:name,check:'focus during pending refresh retains that request and its local state through completion'});
  }finally{await browser.close();}
 }
}finally{await fixture.close();}
writeFileSync(path.join(out,supplied?'site-browser-report.json':'browser-report.json'),JSON.stringify({passed:true,checks,sourceInputs:JSON.parse(readFileSync(path.join(out,'source-inputs.json'))),fullSuiteRun:false},null,2)+'\n');console.log('PASS',checks.length,'real async focus/blur browser checks');

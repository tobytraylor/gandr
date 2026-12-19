// Focused real-browser proof: actual native image and generated Goose/Wasm.
import assert from 'node:assert/strict';
import {existsSync,readdirSync,readFileSync,writeFileSync} from 'node:fs';
import path from 'node:path';
import os from 'node:os';
import {fileURLToPath} from 'node:url';
import {chromium,firefox} from 'playwright';
import {startFeatureFixture} from './application_feature_fixture.mjs';
import {testPort} from './ports.mjs';
const root=fileURLToPath(new URL('../',import.meta.url)),out=path.join(root,'build/async-submit');
testPort(5589,5589);
const plan={id:'async-submit',out:'build/async-submit',publicWasm:'build/public/async-submit.wasm'};
const supplied=process.env.GANDR_ASYNC_SUBMIT_SITE;
const fixture=supplied?{origin:supplied,close:async()=>{}}:await startFeatureFixture(root,plan),checks=[];
function executable(name,type){if(existsSync(type.executablePath()))return type.executablePath();for(const d of readdirSync(path.join(os.homedir(),'.cache/ms-playwright')).sort().reverse()){if(!d.startsWith(name==='chromium'?'chromium_headless_shell-':'firefox-'))continue;const p=path.join(os.homedir(),'.cache/ms-playwright',d,name==='chromium'?'chrome-headless-shell-linux64/chrome-headless-shell':'firefox/firefox');if(existsSync(p))return p;}throw Error('missing '+name);}
try{
 for(const[name,type]of[['chromium',chromium],['firefox',firefox]]){
  const browser=await type.launch({headless:true,executablePath:executable(name,type)});
  try{
   const page=await browser.newPage();let requests=0;const errors=[];
   page.on('request',r=>{if(r.url().includes('/compiled-async/input/'))requests++;});page.on('pageerror',e=>errors.push(String(e)));
   await page.goto(supplied?fixture.origin+'/demos/async-submit':fixture.origin);await page.waitForFunction(()=>globalThis.gooseSolid?.accepted);
   assert.equal(await page.locator('section p').nth(0).textContent(),'Submitted: ');assert.equal(requests,0);
   const input=page.getByRole('textbox');const startURL=page.url();
   await page.getByRole('button',{name:'Search',exact:true}).click();
   assert.equal(await input.evaluate(node=>node.validity.valueMissing),true);assert.equal(requests,0);
   await input.fill('Ada');assert.equal(requests,0);checks.push({engine:name,check:'native required validation blocks empty submit; typing alone does not fetch'});
   await page.getByRole('button',{name:'Search',exact:true}).click();await page.waitForFunction(()=>document.querySelectorAll('section p')[0]?.textContent==='Submitted: Ada'&&document.querySelectorAll('section p')[1]?.textContent==='Response: 3');
   assert.equal(requests,1);assert.equal(page.url(),startURL);assert.equal(await input.inputValue(),'Ada');
   await input.fill('Goose');assert.equal(requests,1);await input.press('Enter');
   await page.waitForFunction(()=>document.querySelectorAll('section p')[0]?.textContent==='Submitted: Goose'&&document.querySelectorAll('section p')[1]?.textContent==='Response: 5');
   assert.equal(requests,2);assert.equal(page.url(),startURL);assert.deepEqual(errors,[]);
   checks.push({engine:name,check:'button and Enter submit through Goose without browser navigation or duplicate requests'});
  }finally{await browser.close();}
 }
}finally{await fixture.close();}
writeFileSync(path.join(out,supplied?'site-browser-report.json':'browser-report.json'),JSON.stringify({passed:true,checks,sourceInputs:JSON.parse(readFileSync(path.join(out,'source-inputs.json'))),fullSuiteRun:false},null,2)+'\n');
console.log('PASS',checks.length,'real async form-submit browser checks');

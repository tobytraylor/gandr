// Actual website/custom-host Source fidelity and client resumption.
import assert from 'node:assert/strict';
import {readFileSync,existsSync,readdirSync,writeFileSync} from 'node:fs';
import path from 'node:path';
import os from 'node:os';
import {chromium,firefox} from 'playwright';
import {routeSourceBytes} from './route_sources.mjs';
const project=process.env.GANDR_MODULE_SITE_PROJECT;
assert(project,'explicit isolated website source project required');
const origin='http://127.0.0.1:5590';
const manifest=JSON.parse(readFileSync(path.join(project,'build/gandr/manifest.json')));
const checks=[];
function executable(name,type){if(existsSync(type.executablePath()))return type.executablePath();const cache=path.join(os.homedir(),'.cache/ms-playwright');for(const d of readdirSync(cache).sort().reverse()){if(!d.startsWith(name==='chromium'?'chromium_headless_shell-':'firefox-'))continue;const p=path.join(cache,d,name==='chromium'?'chrome-headless-shell-linux64/chrome-headless-shell':'firefox/firefox');if(existsSync(p))return p;}throw Error('missing browser '+name);}
for(const[name,type]of[['chromium',chromium],['firefox',firefox]]){
 const browser=await type.launch({headless:true,executablePath:executable(name,type)});
 try{
  const page=await browser.newPage();const errors=[];page.on('pageerror',e=>errors.push(String(e)));page.setDefaultTimeout(20000);
  assert.equal((await page.goto(origin+'/')).status(),200);await page.waitForFunction(()=>globalThis.gooseSolid?.accepted);
  const reset=page.getByRole('button',{name:'Reset',exact:true}).first();assert(await reset.isDisabled());await page.getByRole('button',{name:'+1',exact:true}).first().click();await page.waitForFunction(()=>Array.from(document.querySelectorAll('button')).some(b=>b.textContent.trim()==='Reset'&&!b.disabled));
  checks.push({engine:name,check:'real landing page state resumes and counter events run'});
  for(const routePath of ['/reference/signal','/learn/building/shared-helpers']){
   const route=manifest.routes.find(r=>r.path===routePath);assert(route,routePath);
   assert.equal((await page.goto(origin+'/source/page'+routePath)).status(),200);
   assert.deepEqual(await page.locator('.source-input pre code').allTextContents(),routeSourceBytes(project,route));
   checks.push({engine:name,check:'exact captured Markdown/layout/CSS/import source bytes',route:routePath});
  }
  assert.deepEqual(errors,[]);
 }finally{await browser.close();}
}
writeFileSync(path.join(project,'build/gandr/module-site-browser-report.json'),JSON.stringify({checks,fullSuiteRun:false},null,2)+'\n');
console.log('PASS',checks.length,'real modular website browser checks');

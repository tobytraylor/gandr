import assert from 'node:assert/strict';
import {chromium,firefox} from 'playwright';
import {readFileSync,writeFileSync,mkdirSync,readdirSync,existsSync} from 'node:fs';
import path from 'node:path';import os from 'node:os';
const origin='http://127.0.0.1:5575',checks=[];mkdirSync('build/current-site-review',{recursive:true});
function executable(name,type){if(existsSync(type.executablePath()))return type.executablePath();const cache=path.join(os.homedir(),'.cache/ms-playwright');for(const entry of readdirSync(cache).filter(x=>x.startsWith(name==='chromium'?'chromium_headless_shell-':'firefox-')).sort().reverse()){const file=path.join(cache,entry,name==='chromium'?'chrome-headless-shell-linux64/chrome-headless-shell':'firefox/firefox');if(existsSync(file))return file;}throw Error('Missing browser '+name);}
for(const[name,type]of[['chromium',chromium],['firefox',firefox]]){
 const browser=await type.launch({headless:true,executablePath:executable(name,type)});
 try{
  const page=await browser.newPage({viewport:{width:1280,height:900}}),errors=[];page.on('pageerror',e=>errors.push(String(e)));
  await page.goto(origin+'/');await page.waitForFunction(()=>gooseSolid?.accepted);
  assert.equal(await page.locator('.showcase .code-tabs,.design-preview').count(),0);
  assert.doesNotMatch(await page.locator('main, .hero').allTextContents().then(a=>a.join(' ')),/Async direction|Next compiler step|streaming is planned/);
  assert.equal(await page.locator('.showcase pre code').textContent(),readFileSync('website/snippets/Counter.gsx','utf8'));
  await page.getByRole('button',{name:'+1',exact:true}).click();await page.waitForFunction(()=>document.querySelector('.live-preview > div > div > span:first-child')?.textContent==='1');
  checks.push({engine:name,check:'Landing has only actual Counter source/live behavior, without directional tabs/cards'});
  await page.goto(origin+'/extensions');assert.equal(await page.locator('.extension-card').count(),5);
  assert.deepEqual(await page.locator('.extension-card').evaluateAll(nodes=>nodes.map(n=>new URL(n.href).pathname).sort()),['/extensions/auth','/extensions/database','/extensions/i18n','/extensions/search','/extensions/ui']);
  assert.match(await page.locator('a[href="/extensions/search"]').textContent(),/Experimental index library/);
  assert.match(await page.locator('a[href="/extensions/ui"]').textContent(),/Experimental primitives/);
  checks.push({engine:name,check:'Extensions lists bounded implemented UI primitives and the static search library'});
  await page.goto(origin+'/roadmap');
  for(const slug of ['async-direction','ui','search','optimizations']){
   const link=page.locator('a[href="/roadmap/'+slug+'"]');assert(await link.count()>0);
   assert.equal((await page.request.get(origin+'/roadmap/'+slug)).status(),200);
  }
  await page.goto(origin+'/roadmap/async-direction');assert.equal(await page.locator('pre code').textContent(),readFileSync('website/snippets/Dashboard.gsx','utf8'));
  assert.match(await page.locator('article').textContent(),/not an implemented|not a.*runnable/);
  checks.push({engine:name,check:'Four preserved planning areas are on roadmap; async sketch remains exact authored source'});
  await page.goto(origin+'/optimizations');assert.equal(await page.locator('#planned').count(),0);
  await page.goto(origin+'/benchmarks');assert.equal(await page.locator('#planned-optimizations').count(),0);
  assert(await page.locator('a[href="/roadmap/optimizations"]').count()>0);
  await page.goto(origin+'/learn/glossary');assert.doesNotMatch(await page.locator('article').textContent(),/not\s+implemented Gandr APIs yet|planned boundary model/);
  assert.match(await page.locator('article').textContent(),/Loading/);
  assert.deepEqual(errors,[]);checks.push({engine:name,check:'Results pages contain measurements; glossary describes implemented boundary profiles'});
 }finally{await browser.close();}
}
writeFileSync('build/current-site-review/checks.json',JSON.stringify({checks,fullSuiteRun:false,benchmarksRun:false},null,2)+'\n');console.log(checks.length,'current-behavior site observations passed');

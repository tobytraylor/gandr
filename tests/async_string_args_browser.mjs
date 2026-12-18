import assert from 'node:assert/strict';
import {chromium,firefox} from 'playwright';
import {existsSync,readFileSync,readdirSync,writeFileSync} from 'node:fs';
import path from 'node:path';import os from 'node:os';
const origin=process.env.GANDR_SITE_URL||'http://127.0.0.1:5575',reports=[];
function executable(name,type){if(existsSync(type.executablePath()))return type.executablePath();const dir=path.join(os.homedir(),'.cache/ms-playwright');const item=readdirSync(dir).filter(s=>s.startsWith(name==='chromium'?'chromium_headless_shell-':'firefox-')).sort().reverse()[0];return path.join(dir,item,name==='chromium'?'chrome-headless-shell-linux64/chrome-headless-shell':'firefox/firefox');}
for(const[name,type]of[['chromium',chromium],['firefox',firefox]]){
 const browser=await type.launch({headless:true,executablePath:executable(name,type)});
 try{
  const page=await browser.newPage(),held=[],errors=[];page.on('pageerror',e=>errors.push(e.message));
  await page.route('**/async-string-args/input/*',route=>held.push(route));
  await page.goto(origin+'/async-string-args');await page.waitForFunction(()=>globalThis.gooseSolid?.accepted);
  assert.deepEqual(await page.locator('#solid-view p').allTextContents(),['Query: Ada','Reply: Ada']);assert.equal(held.length,0,'completed SSR resumes without refetch');
  await page.evaluate(()=>globalThis.retainedQuery=document.querySelector('#solid-view p'));
  await page.getByRole('button',{name:'Use Grace',exact:true}).click();
  await expectCount(2);assert.deepEqual(held.map(r=>Number(new URL(r.request().url()).pathname.split('/').at(-1))).sort(),[5,6]);
  assert.deepEqual(await page.locator('#solid-view p').allTextContents(),['Query: Ada','Reply: Ada']);
  await held[1].fulfill({status:200,body:new URL(held[1].request().url()).pathname.split('/').at(-1)});assert.equal(await page.locator('#solid-view p').last().textContent(),'Reply: Ada');
  await held[0].fulfill({status:200,body:new URL(held[0].request().url()).pathname.split('/').at(-1)});
  await page.waitForFunction(()=>document.querySelector('#solid-view p:last-child')?.textContent==='Reply: Grace'||[...document.querySelectorAll('#solid-view p')].some(n=>n.textContent==='Reply: Grace'));
  assert.deepEqual(await page.locator('#solid-view p').allTextContents(),['Query: Grace','Reply: Grace']);assert(await page.evaluate(()=>retainedQuery===document.querySelector('#solid-view p')));
  await page.getByRole('button',{name:'Use Ada',exact:true}).click();await expectCount(4);
  for(const route of held.slice(2))await route.fulfill({status:200,body:new URL(route.request().url()).pathname.split('/').at(-1)});
  await page.waitForFunction(()=>[...document.querySelectorAll('#solid-view p')].some(n=>n.textContent==='Reply: Ada'));
  const delivered=await page.request.get(origin+'/async-string-args.wasm');assert.equal(delivered.status(),200);assert.deepEqual(await delivered.body(),readFileSync('build/public/async-string-args.wasm'));
  assert.deepEqual(errors,[]);reports.push({engine:name,ssrNoRefetch:true,twoConcurrentLengthRequests:true,heldView:true,outOfOrderCompletion:true,ownedText:'Grace',retainedDom:true,servedWasmMatches:true});
  async function expectCount(count){for(let i=0;i<100&&held.length<count;i++)await page.waitForTimeout(20);assert.equal(held.length,count);}
 }finally{await browser.close();}
}
writeFileSync('build/async-string-args/browser-checks.json',JSON.stringify({origin,reports,fullSuiteRun:false},null,2)+'\n');console.log(JSON.stringify({reports}));

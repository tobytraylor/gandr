import assert from 'node:assert/strict';
import {chromium, firefox} from 'playwright';
import {existsSync, readdirSync, readFileSync, writeFileSync} from 'node:fs';
import os from 'node:os';
import path from 'node:path';
import {testPort} from './ports.mjs';
import {fileURLToPath} from 'node:url';
import {routeSourceBytes} from './route_sources.mjs';
const root=fileURLToPath(new URL('../',import.meta.url));
const source=readFileSync(new URL('../examples/components/NestedRecordCallback.gsx',import.meta.url),'utf8');
const manifest=JSON.parse(readFileSync(new URL('../build/website-source/build/gandr/manifest.json',import.meta.url)));

const origin=process.env.GANDR_SITE_ORIGIN||'http://127.0.0.1:5575'; testPort(new URL(origin).port,5575);
function executable(name,type){if(existsSync(type.executablePath()))return type.executablePath();const cache=path.join(os.homedir(),'.cache/ms-playwright');for(const entry of readdirSync(cache).filter(x=>x.startsWith(name==='chromium'?'chromium_headless_shell-':'firefox-')).sort().reverse()){const file=path.join(cache,entry,name==='chromium'?'chrome-headless-shell-linux64/chrome-headless-shell':'firefox/firefox');if(existsSync(file))return file;}throw Error('Missing browser '+name);}
const report={origin,engines:[]};
for(const [name,type] of [['chromium',chromium],['firefox',firefox]]){
 const browser=await type.launch({headless:true,executablePath:executable(name,type)});
 try{
  const page=await browser.newPage(),errors=[];page.on('pageerror',error=>errors.push(String(error)));page.setDefaultTimeout(15000);
  assert.equal((await page.goto(origin+'/nested-record-callback')).status(),200);
  await page.waitForFunction(()=>globalThis.gooseSolid?.accepted===true);
  const values=()=>page.locator('#solid-view p').allTextContents();
  assert.deepEqual(await values(),['City: Denver','Active: false','Visits: 0']);
  assert.equal(await page.evaluate(()=>gooseSolid.metrics.textWrites.length),0);
  for(const visits of [1,2]){
   await page.getByRole('button',{name:'Send changed profile',exact:true}).click();
   await page.waitForFunction(value=>document.querySelector('#solid-view')?.textContent.includes('Visits: '+value),visits);
   assert.deepEqual(await values(),['City: Boulder','Active: true','Visits: '+visits]);
   const writes=await page.evaluate(()=>gooseSolid.metrics.textWrites.length);
   await page.getByRole('button',{name:'Repeat profile',exact:true}).click();
   await page.evaluate(()=>Promise.resolve());
   assert.deepEqual(await values(),['City: Boulder','Active: true','Visits: '+visits]);
   assert.equal(await page.evaluate(()=>gooseSolid.metrics.textWrites.length),writes);
  }
  assert.equal((await page.goto(origin+'/learn/examples/nested-record-callback')).status(),200);
  assert.equal(await page.locator('#example-code-panel pre code:visible').textContent(),source);
  for(const url of ['/reference/callbacks','/learn/concepts/components']){
   assert.equal((await page.goto(origin+url)).status(),200);
   const player=page.locator('[data-example-player="ExampleNestedRecordCallbackSource"]');assert.equal(await player.count(),1);assert.equal(await player.locator('pre code').textContent(),source);
   const entry=manifest.routes.find(route=>route.path===url);assert(entry);
   await page.goto(origin+'/source/page'+url);
   assert.deepEqual(await page.locator('.source-input pre code').allTextContents(),routeSourceBytes(root,entry));
  }
  assert.deepEqual(errors,[]);report.engines.push({engine:name,livePropReads:true,repeatedNoop:true,exactSource:true});
  console.log('PASS nested callback '+name);
 }finally{await browser.close();}
}
writeFileSync(new URL('../build/nested-record-callback/browser-report.json',import.meta.url),JSON.stringify(report,null,2)+'\n');

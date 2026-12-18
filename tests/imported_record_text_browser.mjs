import assert from 'node:assert/strict';
import {chromium, firefox} from 'playwright';
import {existsSync, readdirSync, readFileSync, writeFileSync} from 'node:fs';
import os from 'node:os';
import path from 'node:path';
import {testPort} from './ports.mjs';
import {fileURLToPath} from 'node:url';
import {routeSourceBytes} from './route_sources.mjs';
const root=fileURLToPath(new URL('../',import.meta.url));
const source=readFileSync(new URL('../examples/modules/record-text/App.gsx',import.meta.url),'utf8');
const manifest=JSON.parse(readFileSync(new URL('../build/website-source/build/gandr/manifest.json',import.meta.url)));

const origin=process.env.GANDR_SITE_ORIGIN||'http://127.0.0.1:5575'; testPort(new URL(origin).port,5575);
function executable(name,type){if(existsSync(type.executablePath()))return type.executablePath();const cache=path.join(os.homedir(),'.cache/ms-playwright');for(const entry of readdirSync(cache).filter(x=>x.startsWith(name==='chromium'?'chromium_headless_shell-':'firefox-')).sort().reverse()){const file=path.join(cache,entry,name==='chromium'?'chrome-headless-shell-linux64/chrome-headless-shell':'firefox/firefox');if(existsSync(file))return file;}throw Error('Missing browser '+name);}
const helper=readFileSync(new URL('../examples/modules/record-text/helpers/people.goose',import.meta.url),'utf8');
const report={origin,engines:[]};
for(const [name,type] of [['chromium',chromium],['firefox',firefox]]){
 const browser=await type.launch({headless:true,executablePath:executable(name,type)});
 try{
  const page=await browser.newPage(),errors=[];page.on('pageerror',error=>errors.push(String(error)));page.setDefaultTimeout(15000);
  assert.equal((await page.goto(origin+'/imported-record-text')).status(),200);
  await page.waitForFunction(()=>globalThis.gooseSolid?.accepted===true);
  assert.equal(await page.locator('#solid-view p').textContent(),'Gandr (2)');
  assert.equal(await page.evaluate(()=>gooseSolid.metrics.textWrites.length),0);
  for(const seed of [1,2]){
   await page.getByRole('button',{name:'Next',exact:true}).click();
   await page.waitForFunction(value=>document.querySelector('#solid-view p')?.textContent==='Ada'+value+' ('+(value+2)+')',seed);
   const writes=await page.evaluate(()=>gooseSolid.metrics.textWrites.length);
   await page.getByRole('button',{name:'Repeat',exact:true}).click();await page.evaluate(()=>Promise.resolve());
   assert.equal(await page.evaluate(()=>gooseSolid.metrics.textWrites.length),writes);
  }
  assert.equal((await page.goto(origin+'/learn/examples/imported-record-text')).status(),200);
  const panel=page.locator('#example-code-panel');assert.equal(await panel.getByRole('button',{name:'Tree',exact:true}).getAttribute('aria-pressed'),'true');
  await panel.getByRole('button',{name:'List',exact:true}).click();
  for(const [file,bytes] of [['App.gsx',source],['helpers/people.goose',helper]]){await panel.getByRole('button',{name:file,exact:true}).click();assert.equal(await panel.locator('pre code:visible').textContent(),bytes);}
  const url='/learn/building/modules';assert.equal((await page.goto(origin+url)).status(),200);
  const player=page.locator('[data-example-player="ExampleImportedRecordTextSource"]');assert.equal(await player.count(),1);
  await player.getByRole('button',{name:'List',exact:true}).click();
  for(const [file,bytes] of [['App.gsx',source],['helpers/people.goose',helper]]){await player.getByRole('button',{name:file,exact:true}).click();assert.equal(await player.locator('pre code:visible').textContent(),bytes);}
  await player.getByRole('button',{name:'Preview',exact:true}).click();const frame=player.frameLocator('iframe');await frame.getByRole('button',{name:'Next',exact:true}).click();await frame.getByText('Ada1 (3)',{exact:true}).waitFor();
  const entry=manifest.routes.find(route=>route.path===url);assert(entry);await page.goto(origin+'/source/page'+url);assert.deepEqual(await page.locator('.source-input pre code').allTextContents(),routeSourceBytes(root,entry));
  assert.equal((await page.goto(origin+'/reference/compiler')).status(),200);assert.match(await page.locator('main').innerText(),/Imported record results/);
  assert.deepEqual(errors,[]);report.engines.push({engine:name,liveUpdates:2,noOp:true,exactSource:true});console.log('PASS imported text records '+name);
 }finally{await browser.close();}
}
writeFileSync(new URL('../build/imported-record-text/browser-report.json',import.meta.url),JSON.stringify(report,null,2)+'\n');

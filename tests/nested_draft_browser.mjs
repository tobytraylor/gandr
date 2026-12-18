import assert from 'node:assert/strict';
import {chromium, firefox} from 'playwright';
import {existsSync, readdirSync, readFileSync, writeFileSync} from 'node:fs';
import os from 'node:os';
import path from 'node:path';
import {testPort} from './ports.mjs';
import {fileURLToPath} from 'node:url';
import {routeSourceBytes} from './route_sources.mjs';
const root=fileURLToPath(new URL('../',import.meta.url));
const source=readFileSync(new URL('../examples/records/NestedDraft.gsx',import.meta.url),'utf8');
const manifest=JSON.parse(readFileSync(new URL('../build/website-source/build/gandr/manifest.json',import.meta.url)));

const origin=process.env.GANDR_SITE_ORIGIN||'http://127.0.0.1:5575'; testPort(new URL(origin).port,5575);
function executable(name,type){if(existsSync(type.executablePath()))return type.executablePath();const cache=path.join(os.homedir(),'.cache/ms-playwright');for(const entry of readdirSync(cache).filter(x=>x.startsWith(name==='chromium'?'chromium_headless_shell-':'firefox-')).sort().reverse()){const file=path.join(cache,entry,name==='chromium'?'chrome-headless-shell-linux64/chrome-headless-shell':'firefox/firefox');if(existsSync(file))return file;}throw Error('Missing browser '+name);}
const report={origin,engines:[],errors:[]};
for(const [name,type] of [['chromium',chromium],['firefox',firefox]]){
 const browser=await type.launch({headless:true,executablePath:executable(name,type)});
 try{
  const page=await browser.newPage(),errors=[];page.on('pageerror',error=>errors.push(String(error)));
  assert.equal((await page.goto(origin+'/nested-draft')).status(),200);
  await page.waitForFunction(()=>globalThis.gooseSolid?.accepted===true);
  await page.waitForFunction(()=>/Denver,\s*false,\s*0/.test(document.querySelector('#solid-view')?.innerText.replace(/\s+/g,' ')));
  assert.match((await page.locator('#solid-view').innerText()).replace(/\s+/g,' '),/Denver,\s*false,\s*0/);
  await page.getByRole('button',{name:'Update nested profile'}).click();
  await page.waitForFunction(()=>/Boulder,\s*true,\s*1/.test(document.querySelector('#solid-view')?.innerText.replace(/\s+/g,' ')));
  assert.match((await page.locator('#solid-view').innerText()).replace(/\s+/g,' '),/Boulder,\s*true,\s*1/);
  await page.getByRole('button',{name:'Update nested profile'}).click();
  await page.waitForFunction(()=>/Boulder,\s*true,\s*2/.test(document.querySelector('#solid-view')?.innerText.replace(/\s+/g,' ')));
  assert.match((await page.locator('#solid-view').innerText()).replace(/\s+/g,' '),/Boulder,\s*true,\s*2/); assert.deepEqual(errors,[]);
  assert.equal((await page.goto(origin+'/learn/examples/nested-draft')).status(),200);
  assert.equal(await page.locator('#example-code-panel pre code:visible').textContent(),source);
  const url='/learn/concepts/stores';
  assert.equal((await page.goto(origin+url)).status(),200);
  const player=page.locator('[data-example-player="ExampleNestedDraftSource"]');
  assert.equal(await player.count(),1);
  assert.equal(await player.locator('pre code').textContent(),source);
  await player.getByRole('button',{name:'Preview',exact:true}).click();
  const frame=player.frameLocator('iframe');
  await frame.getByRole('button',{name:'Update nested profile'}).click();
  await frame.locator('#solid-view').filter({hasText:/Boulder,\s*true,\s*1/}).waitFor();
  const entry=manifest.routes.find(route=>route.path===url);assert(entry);
  await page.goto(origin+'/source/page'+url);
  assert.deepEqual(await page.locator('.source-input pre code').allTextContents(),routeSourceBytes(root,entry));
  assert.equal((await page.goto(origin+'/reference/update')).status(),200);
  assert.match(await page.locator('main').innerText(),/Nested record paths/);
  assert.deepEqual(errors,[]);
  report.engines.push({name,checks:8,errors});
  console.log(`PASS nested-draft ${name}`);
 }finally{await browser.close();}
}
writeFileSync(new URL('../build/nested-draft/browser-report.json',import.meta.url),JSON.stringify(report,null,2)+'\n');

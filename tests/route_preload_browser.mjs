import assert from 'node:assert/strict';
import {chromium,firefox} from 'playwright';
import {readFileSync,readdirSync,existsSync,writeFileSync,mkdirSync} from 'node:fs';
import path from 'node:path';import os from 'node:os';
const origin='http://127.0.0.1:5575',checks=[];
mkdirSync('build/route-preload-review',{recursive:true});
const manifest=JSON.parse(readFileSync('build/website-source/build/gandr/manifest.json','utf8'));
const target='/learn/examples/fragments', route=manifest.routes.find(r=>r.path===target);
assert(route?.interactive);const asset='/_pages/'+route.module+'.wasm';
function executable(name,type){if(existsSync(type.executablePath()))return type.executablePath();const cache=path.join(os.homedir(),'.cache/ms-playwright');for(const d of readdirSync(cache).filter(x=>x.startsWith(name==='chromium'?'chromium_headless_shell-':'firefox-')).sort().reverse()){const p=path.join(cache,d,name==='chromium'?'chrome-headless-shell-linux64/chrome-headless-shell':'firefox/firefox');if(existsSync(p))return p;}throw Error('Missing '+name);}
for(const[name,type]of[['chromium',chromium],['firefox',firefox]]){
 const browser=await type.launch({headless:true,executablePath:executable(name,type)});
 try{
  for(const mode of ['hover','focus']){
   const context=await browser.newContext(),page=await context.newPage(),requests=[],errors=[];
   page.on('request',r=>requests.push(new URL(r.url()).pathname));page.on('pageerror',e=>errors.push(String(e)));
   await page.goto(origin+'/learn/examples');await page.waitForFunction(()=>Boolean(globalThis.gandrRoutePreload));
   const link=page.locator('a[href="'+target+'"]').first();assert.equal(await link.count(),1);
   await link.evaluate(n=>{for(let p=n.parentElement;p;p=p.parentElement)if(p.tagName==='DETAILS')p.open=true;});
   if(mode==='hover')await link.hover();else await link.focus();
   await page.waitForFunction(()=>globalThis.gandrRoutePreload.snapshot().cached>0);
   assert.equal(requests.filter(p=>p===asset).length,1);assert.equal(requests.filter(p=>p===target).length,0);
   assert.equal(new URL(page.url()).pathname,'/learn/examples');
   const before=await page.evaluate(()=>gandrRoutePreload.snapshot().hits);
   await link.click();await page.waitForURL(origin+target);await page.waitForFunction(()=>globalThis.gooseSolid?.accepted);
   assert.equal(requests.filter(p=>p===asset).length,1);
   assert((await page.evaluate(()=>gandrRoutePreload.snapshot().hits))>before);
   assert.equal(requests.filter(p=>p.startsWith('/_gsx/rpc/')||p.includes('/action')).length,0);
   assert.deepEqual(errors,[]);
   checks.push({engine:name,check:mode+' warms only public Wasm; compatible Docs navigation uses the same bytes without a second asset request'});
   await context.close();
  }
 }finally{await browser.close();}
}
writeFileSync('build/route-preload-review/browser-checks.json',JSON.stringify({checks,fullSuiteRun:false,benchmarksRun:false},null,2)+'\n');console.log(checks.length,'route preloading browser observations passed');

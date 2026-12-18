// Focused website/download publication; caller owns the reserved listener.
import assert from 'node:assert/strict';
import {createHash} from 'node:crypto';
import {existsSync,readFileSync,readdirSync,writeFileSync} from 'node:fs';
import {chromium,firefox} from 'playwright';
import path from 'node:path';
import os from 'node:os';
import {fileURLToPath} from 'node:url';
import {testPort} from './ports.mjs';
import {routeSourceBytes} from './route_sources.mjs';
const root=fileURLToPath(new URL('../',import.meta.url));
const origin=process.env.GANDR_SITE_ORIGIN||'http://localhost:5575';testPort(new URL(origin).port,5575);
const downloads=JSON.parse(readFileSync(path.join(root,'build/sdk-downloads/manifest.json')));
const routes=JSON.parse(readFileSync(path.join(root,'build/website-source/build/gandr/manifest.json'))).routes;
const checks=[];
for(const [url,item] of Object.entries(downloads.assets)){
 const response=await fetch(origin+url);assert.equal(response.status,200,url);
 const bytes=Buffer.from(await response.arrayBuffer());assert.equal(bytes.length,item.bytes,url);assert.equal(createHash('sha256').update(bytes).digest('hex'),item.sha256,url);
 if(url.endsWith('.tar.gz')){assert.equal(response.headers.get('content-type'),'application/octet-stream');assert.equal(response.headers.get('transfer-encoding'),'chunked');}
 checks.push({url,bytes:bytes.length});
}
function executable(name,type){if(existsSync(type.executablePath()))return type.executablePath();const cache=path.join(os.homedir(),'.cache/ms-playwright');for(const entry of readdirSync(cache).filter(x=>x.startsWith(name==='chromium'?'chromium_headless_shell-':'firefox-')).sort().reverse()){const p=path.join(cache,entry,name==='chromium'?'chrome-headless-shell-linux64/chrome-headless-shell':'firefox/firefox');if(existsSync(p))return p;}throw Error('Missing browser '+name);}
for(const [name,type] of [['chromium',chromium],['firefox',firefox]]){
 const browser=await type.launch({headless:true,executablePath:executable(name,type)});
 try{
  const page=await browser.newPage();const errors=[];page.on('pageerror',e=>errors.push(String(e)));
  for(const url of ['/learn/contributing/documentation','/learn/installation','/learn/quick-start']){
   assert.equal((await page.goto(origin+url)).status(),200);
   assert.equal(await page.locator('.docs-sidebar a[href="/learn/contributing/documentation"]').count(),2);
   assert.equal(await page.getByRole('link',{name:'Writing documentation',exact:true}).count(),1);
   const entry=routes.find(r=>r.path===url);assert(entry);
   await page.goto(origin+'/source/page'+url);assert.deepEqual(await page.locator('.source-input pre code').allTextContents(),routeSourceBytes(root,entry));
  }
  await page.goto(origin+'/reference/documentation');await page.getByRole('link',{name:'Contributing: writing documentation',exact:true}).click();await page.getByRole('heading',{name:'Contributing documentation',exact:true}).waitFor();
  await page.goto(origin+'/learn/installation');assert((await page.locator('main').innerText()).includes('gandr sdk update'));
  assert.deepEqual(errors,[]);checks.push({engine:name,contributingNavigation:true,exactSource:true,installationGuide:true});
 }finally{await browser.close();}
}
writeFileSync(path.join(root,'build/installer-dec17/site-report.json'),JSON.stringify({origin,checks,version:downloads.version,fullSuiteRun:false},null,2)+'\n');console.log('PASS SDK streaming downloads and contributor/install documentation, Chromium + Firefox');

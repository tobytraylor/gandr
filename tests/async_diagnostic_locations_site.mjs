// Source-backed CLI-error lesson; caller owns the local website listener.
import assert from 'node:assert/strict';
import {readFileSync,writeFileSync,existsSync,readdirSync,mkdirSync} from 'node:fs';
import path from 'node:path';
import os from 'node:os';
import {chromium,firefox} from 'playwright';
import {testPort} from './ports.mjs';
const origin=process.env.GANDR_SITE_ORIGIN||'http://127.0.0.1:5575';
testPort(new URL(origin).port,5575);
function executable(name,type){
 if(existsSync(type.executablePath()))return type.executablePath();
 const cache=path.join(os.homedir(),'.cache/ms-playwright');
 for(const entry of readdirSync(cache).sort().reverse()){
  if(!entry.startsWith(name==='chromium'?'chromium_headless_shell-':'firefox-'))continue;
  const file=path.join(cache,entry,name==='chromium'?'chrome-headless-shell-linux64/chrome-headless-shell':'firefox/firefox');
  if(existsSync(file))return file;
 }
 throw Error('Missing browser '+name);
}
const observations=[];
for(const [engine,type]of[['chromium',chromium],['firefox',firefox]]){
 const browser=await type.launch({headless:true,executablePath:executable(engine,type)});
 try{
  const page=await browser.newPage(),errors=[];page.on('pageerror',error=>errors.push(String(error)));
  for(const route of ['/reference/compiler','/learn/examples/async-diagnostic-locations']){
   assert.equal((await page.goto(origin+route)).status(),200);
   await page.waitForFunction(()=>globalThis.gooseSolid?.accepted);
   const player=route.startsWith('/reference/')?page.locator('[data-example-player="ExampleAsyncDiagnosticLocationsSource"]'):page.locator('body');
   await player.locator('.example-file-explorer').getByRole('button',{name:'List',exact:true}).click();
   for(const [index,file]of['Invalid.gsx','Correct.gsx'].entries()){
    await player.locator('.example-file-explorer').getByRole('button',{name:file,exact:true}).click();
    assert.equal(await player.locator(`#example-file-panel-${index} pre code`).textContent(),readFileSync('examples/tooling/async-diagnostics/'+file,'utf8'));
   }
   assert.equal(await player.getByRole('button',{name:'Preview',exact:true}).count(),0);
   if(route.startsWith('/reference/'))await page.getByRole('heading',{name:'Async expression diagnostics',exact:true}).waitFor();
   observations.push({engine,route,exactTwoFileSource:true,codeOnly:true});
  }
  assert.deepEqual(errors,[]);
 }finally{await browser.close();}
}
mkdirSync('build/async-diagnostic-locations',{recursive:true});
writeFileSync('build/async-diagnostic-locations/site-report.json',JSON.stringify({passed:true,origin,observations,listenerStarted:false,fullSuiteRun:false},null,2)+'\n');
console.log('PASS',observations.length,'async diagnostics documentation/source observations');

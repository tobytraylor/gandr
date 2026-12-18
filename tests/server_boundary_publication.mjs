// Focused final publication checks, separate from application/receipt observations.
import assert from 'node:assert/strict';
import {readFileSync,writeFileSync,existsSync,readdirSync} from 'node:fs';
import os from 'node:os';import path from 'node:path';
import {fileURLToPath} from 'node:url';
import {chromium,firefox} from 'playwright';
const profiles=['server-loading','server-errored','server-reveal','dashboard'];
const root=fileURLToPath(new URL('../',import.meta.url));
const origin='http://127.0.0.1:'+JSON.parse(readFileSync(root+'/config/ports.json')).development.reactor;
const catalog=JSON.parse(readFileSync(root+'/build/site-examples/manifest.json'));
const capabilities=JSON.parse(readFileSync(root+'/build/site-capabilities/manifest.json'));
function executable(name,type){if(existsSync(type.executablePath()))return type.executablePath();const cache=path.join(os.homedir(),'.cache/ms-playwright');for(const d of readdirSync(cache).filter(x=>x.startsWith(name==='chromium'?'chromium_headless_shell-':'firefox-')).sort((a,b)=>b.localeCompare(a,undefined,{numeric:true}))){const f=path.join(cache,d,name==='chromium'?'chrome-headless-shell-linux64/chrome-headless-shell':'firefox/firefox');if(existsSync(f))return f;}}
const checks=[];
for(const [name,type]of [['chromium',chromium],['firefox',firefox]]){
 const browser=await type.launch({headless:true,executablePath:executable(name,type)});
 try{
  const page=await browser.newPage(),errors=[];page.on('pageerror',e=>errors.push(String(e)));
  for(const slug of profiles){
   const entry=catalog.examples.find(e=>e.path===(slug==='dashboard'?'/samples/dashboard':'/examples/'+slug));assert.equal(entry.verificationStatus,'verified');assert.equal(entry.verificationCoverage,'declared-source-inputs');
   assert.equal((await page.goto(origin+entry.path)).status(),200);assert.equal(await page.locator(slug==='dashboard'?'#example-file-panel-0 > pre > code':'#example-code-panel > pre > code').textContent(),readFileSync(root+'/'+entry.source,'utf8'));assert.match((await page.locator('.example-verification').allTextContents()).join('\n'),/verified \(profile: wasm-browser\)/);checks.push(name+':'+slug+' exact source and verified scope');
  }
  assert.equal((await page.goto(origin+'/learn/building/full-stack-boundaries')).status(),200);
  for(const slug of profiles){const entry=catalog.examples.find(e=>e.path===(slug==='dashboard'?'/samples/dashboard':'/examples/'+slug));if(slug!=='dashboard')assert((await page.locator('pre code').allTextContents()).includes(readFileSync(root+'/'+entry.source,'utf8')));assert(await page.locator('a[href="'+entry.path+'"]').count()>0);}
  for(const file of ['Functions.gsx','Server.gsx'])assert((await page.locator('pre code').allTextContents()).includes(readFileSync(root+'/examples/apps/dashboard/'+file,'utf8')));checks.push(name+':Learn embeds actual canonical sources and live example links');
  for(const reference of ['loading','errored','reveal']){assert.equal((await page.goto(origin+'/reference/'+reference)).status(),200);assert.equal(await page.getByRole('heading',{name:'Direct composition',exact:true}).count(),1);assert(await page.locator('a[href="/reference/server-boundaries"]').count()>0);}
  checks.push(name+':all three Reference pages link the composition contract');
  assert.equal((await page.request.get(origin+'/roadmap/implemented')).status(),404);
  checks.push(name+':completed archive remains private');assert.deepEqual(errors,[]);
 }finally{await browser.close();}
}
writeFileSync(root+'/build/server-boundary-review/publication.json',JSON.stringify({checks,fullSuiteRun:false},null,2)+'\n');console.log(checks.length+' server boundary publication checks passed');

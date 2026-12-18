import assert from 'node:assert/strict';
import {existsSync,readFileSync,readdirSync,writeFileSync,mkdirSync} from 'node:fs';
import os from 'node:os';import path from 'node:path';
import {chromium,firefox} from 'playwright';
const origin='http://127.0.0.1:5575',checks=[];
const catalog=JSON.parse(readFileSync('build/site-examples/manifest.json'));
const affected=new Set(['examples/server_boundaries/LoadingServer.gsx','examples/server_boundaries/ErroredServer.gsx',...['NestedReveal','Loading','Reveal','NestedErrored','ConditionalChildren','NestedLoading','LoadingErrored','Errored'].map(name=>'examples/async/'+name+'.gsx'),'examples/reactivity/examples/KeyedUsers.gsx']);
const incidental=/\baria-(?:label|labelledby|describedby|live)\s*=/;
function scan(directory){for(const entry of readdirSync(directory,{withFileTypes:true})){const file=path.join(directory,entry.name);if(file==='examples/apps')continue;if(entry.isDirectory())scan(file);else if(file.endsWith('.gsx'))assert(!incidental.test(readFileSync(file,'utf8')),file);}}
scan('examples');scan('website/snippets');
assert.match(readFileSync('examples/apps/todo/App.gsx','utf8'),/aria-label="New task"/);
checks.push({check:'Teaching GSX sources omit incidental aria attributes; complete app sample retains its labels'});
function executable(name,type){if(existsSync(type.executablePath()))return type.executablePath();const cache=path.join(os.homedir(),'.cache/ms-playwright');for(const d of readdirSync(cache).filter(d=>d.startsWith(name==='chromium'?'chromium_headless_shell-':'firefox-')).sort((a,b)=>b.localeCompare(a,undefined,{numeric:true}))){const file=path.join(cache,d,name==='chromium'?'chrome-headless-shell-linux64/chrome-headless-shell':'firefox/firefox');if(existsSync(file))return file;}}
for(const[name,type]of[['chromium',chromium],['firefox',firefox]]){
 const browser=await type.launch({headless:true,executablePath:executable(name,type)});
 try{
  const page=await browser.newPage(),errors=[];page.on('pageerror',e=>errors.push(String(e)));
  assert.equal((await page.goto(origin+'/')).status(),200);await page.waitForFunction(()=>globalThis.gooseSolid?.accepted);
  const code=await page.locator('#doc-hero-counter').textContent();assert.equal(code,readFileSync('website/snippets/Counter.gsx','utf8'));assert(!incidental.test(code));
  await page.getByRole('button',{name:'+1',exact:true}).click();await page.waitForFunction(()=>document.querySelector('.live-preview strong')?.textContent==='2');
  await page.getByRole('button',{name:'Reset',exact:true}).click();await page.waitForFunction(()=>document.querySelector('.live-preview strong')?.textContent==='0');assert(await page.getByRole('button',{name:'Reset',exact:true}).isDisabled());
  checks.push({engine:name,check:'Published landing Counter source is clean and its increment/reset still work'});
  for(const e of catalog.examples.filter(e=>e.section==='examples'&&affected.has(e.source))){
   assert.equal((await page.goto(origin+e.path)).status(),200);const code=await page.locator('#example-code-panel > pre > code').textContent();assert.equal(code,readFileSync(e.source,'utf8'));assert(!incidental.test(code),e.path);
   checks.push({engine:name,check:e.path+': exact cleaned canonical source is published'});
  }
  await page.goto(origin+'/reveal-boundaries');await page.waitForFunction(()=>globalThis.gooseSolid?.accepted);
  for(const group of await page.locator('#solid-view [role="group"]').all())assert.equal(await group.evaluate(n=>getComputedStyle(n).display),'grid');
  checks.push({engine:name,check:'Reveal comparison retains its grid styling without label selectors'});assert.deepEqual(errors,[]);
 }finally{await browser.close();}
}
mkdirSync('build/teaching-markup',{recursive:true});writeFileSync('build/teaching-markup/checks.json',JSON.stringify({checks,count:checks.length,fullSuiteRun:false},null,2)+'\n');console.log(checks.length,'teaching markup source/publication checks passed');

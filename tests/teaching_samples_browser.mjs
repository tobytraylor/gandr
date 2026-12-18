import assert from 'node:assert/strict';
import {readFileSync,writeFileSync,existsSync,readdirSync,mkdirSync} from 'node:fs';
import {createHash} from 'node:crypto';
import os from 'node:os';import path from 'node:path';
import {chromium,firefox} from 'playwright';
const origin='http://127.0.0.1:5575',checks=[];
const catalog=JSON.parse(readFileSync('build/site-examples/manifest.json')),sample=catalog.examples.find(e=>e.path==='/samples/todo');assert(sample&&sample.section==='samples');
const archive=JSON.parse(readFileSync('build/sample-downloads/manifest.json'));
const response=await fetch(origin+archive.url);assert.equal(response.status,200);assert(response.headers.get('content-type').startsWith('application/octet-stream'));const bytes=Buffer.from(await response.arrayBuffer());assert.deepEqual(bytes,readFileSync(archive.archive));assert.equal(createHash('sha256').update(bytes).digest('hex'),archive.sha256);assert.equal((await fetch(origin+'/downloads/samples/not-allowed.zip')).status,404);checks.push({target:'HTTP',check:'exact ZIP bytes/hash/MIME and download allowlist'});
function executable(name,type){if(existsSync(type.executablePath()))return type.executablePath();const cache=path.join(os.homedir(),'.cache/ms-playwright');for(const d of readdirSync(cache).filter(d=>d.startsWith(name==='chromium'?'chromium_headless_shell-':'firefox-')).sort((a,b)=>b.localeCompare(a,undefined,{numeric:true}))){const p=path.join(cache,d,name==='chromium'?'chrome-headless-shell-linux64/chrome-headless-shell':'firefox/firefox');if(existsSync(p))return p;}}
function record(target,check){checks.push({target,check});console.log('PASS',target,check);}
for(const[name,type]of[['chromium',chromium],['firefox',firefox]]){
 const browser=await type.launch({headless:true,executablePath:executable(name,type)});
 try{
  const page=await browser.newPage({viewport:{width:1440,height:1000},reducedMotion:'reduce'}),errors=[];page.on('pageerror',e=>errors.push(String(e)));
  await page.goto(origin+'/');await page.waitForFunction(()=>globalThis.gooseSolid?.accepted);
  assert.equal(await page.locator('#doc-hero-counter').textContent(),readFileSync('website/snippets/Counter.gsx','utf8'));
  const count=page.locator('.live-preview > div > div > span:first-child');assert.equal(await count.textContent(),'0');assert(await count.evaluate(e=>parseFloat(getComputedStyle(e).fontSize)>24));
  await page.getByRole('button',{name:'+1',exact:true}).click();await page.waitForFunction(()=>document.querySelector('.live-preview > div > div > span:first-child').textContent==='1');
  await page.setViewportSize({width:390,height:844});assert(await page.evaluate(()=>document.documentElement.scrollWidth<=innerWidth+1));await page.setViewportSize({width:1440,height:1000});record(name,'classless landing Counter keeps its exact displayed source, styling, reactivity and mobile fit');
  await page.goto(origin+'/learn/examples');assert.equal(await page.locator('.docs-example-links li a').count(),catalog.examples.filter(e=>e.section==='examples').length);assert.equal(await page.locator('.docs-example-links a[href="/samples/todo"], .docs-example-links a[href="/learn/examples/todo"]').count(),0);record(name,'teaching tree excludes complete applications');
  await page.goto(origin+'/samples');await page.locator('main a[href="/samples/todo"]').click();await page.waitForFunction(()=>globalThis.gooseSolid?.accepted);assert.equal(await page.title(),'Gandr Todo application / Samples / Gandr');assert.equal(await page.locator('.example-tree a[aria-current="page"]').getAttribute('href'),'/samples/todo');
  assert.equal(await page.locator('a[href="/downloads/samples/todo-source.zip"]').count(),1);
  const tabs=page.getByRole('group',{name:'Project source files'});assert.equal(await tabs.getByRole('button').count(),sample.projectFiles.length);
  for(const [i,file]of sample.projectFiles.entries()){
   await tabs.getByRole('button',{name:file.path,exact:true}).click();assert.equal(await page.locator(`#example-file-panel-${i} > pre > code`).textContent(),readFileSync(path.join(sample.project,file.path),'utf8'));
  }
  assert(readFileSync(sample.source,'utf8').includes('class='));record(name,'Samples exposes complete unchanged application/config/CSS files through source tabs and a download link');
  await page.getByRole('button',{name:'Preview',exact:true}).click();const iframe=page.locator('#example-preview-panel iframe');await iframe.waitFor({state:'visible'});
  await iframe.evaluate(node=>new Promise((resolve,reject)=>{let i=0;const tick=()=>node.contentDocument?.URL.endsWith('/apps/todo/')&&node.contentDocument.readyState==='complete'?resolve():++i>200?reject(Error('sample preview not ready')):setTimeout(tick,10);tick();}));
  const frame=await(await iframe.elementHandle()).contentFrame();await frame.waitForFunction(()=>globalThis.gandrTodo);await frame.getByRole('textbox',{name:'New task',exact:true}).fill('Complete source sample');await frame.getByRole('button',{name:'Add',exact:true}).click();await frame.getByRole('textbox',{name:'Edit task',exact:true}).waitFor();assert.equal(await frame.getByRole('textbox',{name:'Edit task',exact:true}).inputValue(),'Complete source sample');record(name,'complete ToDo sample runs from its dedicated Samples preview');
  await page.goto(origin+'/examples/todo');assert.equal(await page.title(),'Gandr Todo application / Samples / Gandr');record(name,'legacy ToDo destination remains a compatible Samples view');
  assert.deepEqual(errors,[]);
 }finally{await browser.close();}
}
const resultsDirectory=process.env.GANDR_TEST_RESULTS_DIR||'build/conditional_children';mkdirSync(resultsDirectory,{recursive:true});
writeFileSync(path.join(resultsDirectory,'teaching-samples-browser.json'),JSON.stringify({date:new Date().toISOString(),checks,fullSuiteRun:false,scope:'Teaching Counter, separated sample/source tabs, exact archive HTTP bytes and basic sample app. Does not claim resolution of the previously parked ToDo Code/Preview retention bug.'},null,2)+'\n');console.log(`${checks.length} teaching/Samples publication checks passed`);

import assert from 'node:assert/strict';
import {existsSync,readFileSync,readdirSync,writeFileSync} from 'node:fs';
import os from 'node:os';import path from 'node:path';
import {chromium,firefox} from 'playwright';
import {routeSourceBytes} from './route_sources.mjs';
const ports=JSON.parse(readFileSync('config/ports.json','utf8'));
const origin=`http://127.0.0.1:${ports.development.reactor}`,checks=[];
function executable(name,type){
  if(existsSync(type.executablePath()))return type.executablePath();
  const cache=path.join(os.homedir(),'.cache/ms-playwright');
  for(const dir of readdirSync(cache).filter(d=>d.startsWith(name==='chromium'?'chromium_headless_shell-':'firefox-')).sort((a,b)=>b.localeCompare(a,undefined,{numeric:true}))){
    const file=path.join(cache,dir,name==='chromium'?'chrome-headless-shell-linux64/chrome-headless-shell':'firefox/firefox');if(existsSync(file))return file;
  }
}
function record(engine,check){checks.push({engine,check});console.log('PASS',engine,check);}
for(const[name,type]of [['chromium',chromium],['firefox',firefox]]){
 const browser=await type.launch({headless:true,executablePath:executable(name,type)}),pending=[];
 try{
  const page=await browser.newPage({viewport:{width:1440,height:1100},reducedMotion:'reduce'}),errors=[];
  page.on('pageerror',error=>errors.push(String(error)));
  assert.equal((await page.goto(origin+'/reveal-boundaries')).status(),200);
  await page.waitForFunction(()=>globalThis.gooseSolid?.accepted);
  const groups=['Together','Sequential','Natural'].map((label,index)=>page.locator('#solid-view > main > section').nth(index));
  for(const group of groups){assert.equal(await group.locator('article').count(),4);assert.deepEqual(await group.locator('article h3').allTextContents(),['Item 1','Item 2','Item 3','Item 4']);assert.deepEqual(await group.locator('article > p:first-of-type').allTextContents(),['2000 ms','4000 ms','500 ms','1000 ms']);}
  for(const group of groups){assert.equal(await group.getByRole('group').evaluate(n=>getComputedStyle(n).display),'grid');const boxes=await group.locator('article').evaluateAll(nodes=>nodes.map(n=>n.getBoundingClientRect().top));assert(boxes.every(y=>y===boxes[0]));}
  assert.equal(await page.evaluate(()=>gooseSolid.tasks.trace.length),0);assert.equal(await page.evaluate(()=>gooseSolid.metrics.branchWrites.length),0);
  record(name,'native SSR exposes three matching four-item groups and resumes without work or DOM rewriting');
  // Real HTTP timers first, without mocked I/O or a frozen clock.
  await page.getByRole('button',{name:'Reset all groups',exact:true}).click();
  await page.waitForFunction(()=>gooseSolid.tasks.trace.length===12&&gooseSolid.tasks.pending()===0);
  assert.equal(await page.getByRole('status').count(),0);assert.equal(await page.locator('#solid-view article').count(),12);
  assert.equal(await page.evaluate(()=>JSON.parse(document.querySelector('#solid-task-status').textContent).status),2);
  const trace=await page.evaluate(()=>gooseSolid.tasks.trace.map(t=>({url:t.url,error:t.error,accepted:t.accepted})));
  assert.equal(new Set(trace.map(t=>t.url)).size,12);assert(trace.every(t=>!t.error&&t.accepted));
  record(name,'Reset all completes twelve distinct real HTTP requests without cache-lock serialization or timeouts');
  await page.screenshot({path:'build/reveal/'+name+'-comparison.png',fullPage:true});
  // Deterministic policy checks: pause only the browser clock, then explicitly
  // fulfill requests in completion order, avoiding wall-time test assumptions.
  await page.evaluate(()=>{const fixed=performance.now();Object.defineProperty(performance,'now',{configurable:true,value:()=>fixed});});
  await page.route('**/reveal-item/*',route=>{pending.push(route);});
  const count=async n=>{for(let i=0;i<300&&pending.length<n;i++)await new Promise(r=>setTimeout(r,5));assert.equal(pending.length,n);};
  const release=async routes=>{await Promise.all(routes.map(route=>route.fulfill({status:200,contentType:'text/plain',body:String(Math.floor(Number(new URL(route.request().url()).pathname.split('/').pop())/10)%10)})));};
  const ready=async group=>await group.locator('article').filter({hasText:'Ready:'}).count();
  await page.getByRole('button',{name:'Reset all groups',exact:true}).click();await count(12);
  for(const group of groups){assert.equal(await group.getByRole('status').count(),4);assert.equal(await ready(group),0);}
  const forItem=id=>pending.slice(0,12).filter(r=>Math.floor(Number(new URL(r.request().url()).pathname.split('/').pop())/10)%10===id);
  await release(forItem(3));await page.waitForFunction(()=>gooseSolid.exports.read(5)===3n&&gooseSolid.exports.read(9)===3n&&gooseSolid.exports.read(13)===3n);
  assert.deepEqual(await Promise.all(groups.map(ready)),[0,0,1]);assert.match(await groups[2].locator('article').nth(2).textContent(),/Ready: 3/);
  record(name,'item three finishes in all groups but is visible only in natural mode');
  const naturalThird=await groups[2].locator('article').nth(2).elementHandle();
  await release(forItem(4));await page.waitForFunction(()=>gooseSolid.exports.read(14)===4n);
  assert.deepEqual(await Promise.all(groups.map(ready)),[0,0,2]);
  await release(forItem(1));await page.waitForFunction(()=>gooseSolid.exports.read(3)===1n&&gooseSolid.exports.read(7)===1n&&gooseSolid.exports.read(11)===1n);
  assert.deepEqual(await Promise.all(groups.map(ready)),[0,1,3]);
  assert.match(await groups[1].locator('article').nth(0).textContent(),/Ready: 1/);assert.equal(await groups[1].getByRole('status').count(),3);
  record(name,'sequential reveals the ready prefix while later completed items wait behind slow item two');
  await release(forItem(2));await page.waitForFunction(()=>gooseSolid.tasks.pending()===0);
  assert.deepEqual(await Promise.all(groups.map(ready)),[4,4,4]);assert(await naturalThird.evaluate(n=>n.isConnected));
  record(name,'slow item two releases all remaining slots; natural content keeps its existing DOM');
  for(let index=0;index<3;index++){
   const other=await groups[(index+1)%3].locator('article').first().elementHandle();let at=pending.length;
   await page.getByRole('button',{name:'Reset '+['together','sequential','natural'][index],exact:true}).click();await count(at+4);
   assert.equal(await groups[index].getByRole('status').count(),4);assert(await other.evaluate(n=>n.isConnected));
   for(let peer=0;peer<3;peer++)if(peer!==index)assert.equal(await ready(groups[peer]),4);
   const old=await page.evaluate(i=>gooseSolid.exports.component_generation([2,7,12][i]),index);
   const abandoned=pending.slice(at);at=pending.length;
   await page.getByRole('button',{name:'Reset '+['together','sequential','natural'][index],exact:true}).click();await count(at+4);
   assert((await page.evaluate(i=>gooseSolid.exports.component_generation([2,7,12][i]),index))>old);
   for(const route of abandoned)try{await route.fulfill({status:200,body:'999'});}catch{}
   await release(pending.slice(at));await page.waitForFunction(()=>gooseSolid.tasks.pending()===0);
   assert.equal(await ready(groups[index]),4);assert(!String(await groups[index].textContent()).includes('999'));assert(await other.evaluate(n=>n.isConnected));
   record(name,['together','sequential','natural'][index]+': Reset only remounts its four slots; a second reset cancels stale work and preserves peers');
  }
  const before=await page.evaluate(()=>gooseSolid.exports.memory.buffer.byteLength);
  for(let cycle=0;cycle<10;cycle++){
   const at=pending.length;await page.getByRole('button',{name:'Reset all groups',exact:true}).click();await count(at+12);await release(pending.slice(at));await page.waitForFunction(()=>gooseSolid.tasks.pending()===0);
  }
  assert.equal(await page.evaluate(()=>gooseSolid.exports.memory.buffer.byteLength),before);assert.equal(await page.getByRole('status').count(),0);
  record(name,'ten additional twelve-job resets keep bounded Wasm memory and complete every group');
  await page.evaluate(()=>{delete performance.now;});await page.unroute('**/reveal-item/*');
  assert.deepEqual(errors,[]);
  // Publication and canonical-source fidelity after execution checks.
  for(const url of ['/learn/concepts/reveal','/reference/reveal']){
   assert.equal((await page.goto(origin+url)).status(),200);await page.waitForSelector('#docs-outline [aria-current="location"]');
   if(url.endsWith('/concepts/reveal'))assert.equal(await page.locator('pre code.language-gsx').first().textContent(),readFileSync('examples/async/Reveal.gsx','utf8'));
   await page.locator('.nav-source').click();const route=JSON.parse(readFileSync('build/website-source/build/gandr/manifest.json','utf8')).routes.find(r=>r.path===url);
   assert.deepEqual(await page.locator('.source-input pre code').allTextContents(),routeSourceBytes(process.cwd(),route));
  }
  record(name,'Learn/Reference show the current comparison and exact authored Markdown/layout source');
  assert.equal((await page.goto(origin+'/examples/reveal')).status(),200);assert.equal(await page.locator('#example-code-panel > pre > code').textContent(),readFileSync('examples/async/Reveal.gsx','utf8'));
  await page.waitForFunction(()=>globalThis.gooseSolid?.accepted);await page.getByRole('button',{name:'Preview',exact:true}).click();
  const iframe=page.locator('#example-preview-panel iframe');await iframe.waitFor({state:'visible'});
  await iframe.evaluate(node=>new Promise((resolve,reject)=>{let tries=0;const tick=()=>{if(node.contentDocument?.URL.endsWith('/reveal-boundaries')&&node.contentDocument.readyState==='complete')resolve();else if(++tries>1500)reject(Error('preview not ready'));else setTimeout(tick,10);};tick();}));
  const frame=await(await iframe.elementHandle()).contentFrame();await frame.waitForFunction(()=>globalThis.gooseSolid?.accepted);assert.equal(await frame.locator('#solid-view article').count(),12);
  record(name,'the actual Code/Preview explorer loads the twelve-item demo from the displayed canonical source');
  assert.equal((await page.request.get(origin+'/roadmap/implemented')).status(),404);
  assert.equal((await page.goto(origin+'/roadmap')).status(),200);assert.match(await page.locator('#R04 .release-current').textContent(),/Reveal now coordinates/);
  record(name,'Features publishes replay while the broader async boundary roadmap gate remains partial');
  assert.deepEqual(errors,[]);
 }finally{for(const route of pending)try{await route.abort();}catch{}await browser.close();}
}
writeFileSync('build/reveal/browser-checks.json',JSON.stringify({checks,fullSuiteRun:false},null,2)+'\n');
console.log(checks.length,'Reveal comparison browser checks passed');

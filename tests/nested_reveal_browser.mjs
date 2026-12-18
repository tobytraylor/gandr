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
 const browser=await type.launch({headless:true,executablePath:executable(name,type)});const pending=[];
 try{
  const page=await browser.newPage({viewport:{width:1440,height:1100},reducedMotion:'reduce'}),errors=[];page.on('pageerror',e=>errors.push(String(e)));
  assert.equal((await page.goto(origin+'/nested-reveal')).status(),200);await page.waitForFunction(()=>globalThis.gooseSolid?.accepted);
  for(const label of ['Sequential with sequential','Together with sequential','Natural with natural'])assert.deepEqual(await page.locator('#solid-view > main > section').nth(['Sequential with sequential','Together with sequential','Natural with natural'].indexOf(label)).locator('article h3').allTextContents(),['Item 1','Item 2','Item 3','Item 4']);
  assert.equal(await page.locator('#solid-view article').count(),12);assert.equal(await page.evaluate(()=>gooseSolid.tasks.trace.length),0);assert.equal(await page.evaluate(()=>gooseSolid.metrics.branchWrites.length),0);
  await page.screenshot({path:'build/nested-reveal/'+name+'-example.png',fullPage:true});
  record(name,'completed native nested SSR resumes twelve items without requests or DOM rewriting');
  await page.getByRole('button',{name:'Reset sequential',exact:true}).click();await page.waitForFunction(()=>gooseSolid.tasks.trace.length===4&&gooseSolid.tasks.pending()===0);
  assert.equal(await page.getByRole('status').count(),0);assert.equal(await page.evaluate(()=>JSON.parse(document.querySelector('#solid-task-status').textContent).status),2);
  record(name,'the actual nested demo completes a four-request replay using native HTTP timers');
  await page.evaluate(()=>{const fixed=performance.now();Object.defineProperty(performance,'now',{configurable:true,value:()=>fixed});globalThis.nestedEffects=[];let text='';const log=console.log;console.log=(...args)=>{text+=args.join('');let end;while((end=text.indexOf('\n'))>=0){const line=text.slice(0,end);text=text.slice(end+1);if(line.startsWith('nested-item='))nestedEffects.push({line,ready:document.querySelectorAll('#solid-view article').length-document.querySelectorAll('#solid-view [role="status"]').length});}log(...args);};});
  await page.route('**/reveal-item/*',r=>{pending.push(r);});
  const count=async n=>{for(let i=0;i<300&&pending.length<n;i++)await new Promise(r=>setTimeout(r,5));assert.equal(pending.length,n);};
  const item=r=>Math.floor(Number(new URL(r.request().url()).pathname.split('/').pop())/10)%10;
  const release=async routes=>{const urls=routes.map(r=>new URL(r.request().url()).pathname);await Promise.all(routes.map(r=>r.fulfill({status:200,body:String(item(r))})));await page.waitForFunction(urls=>urls.every(url=>gooseSolid.tasks.trace.some(t=>t.url===url&&t.accepted===true)),urls);};
  const ordered=page.locator('#solid-view > main > section').nth(0),together=page.locator('#solid-view > main > section').nth(1);
  const ready=async group=>group.locator('article').filter({hasText:'Ready:'}).count();
  const peer=await together.locator('article').first().elementHandle();await page.getByRole('button',{name:'Reset sequential',exact:true}).click();await count(4);
  await release(pending.filter(r=>[3,4].includes(item(r))));await page.waitForFunction(()=>gooseSolid.exports.read(5)===3n&&gooseSolid.exports.read(6)===4n);
  assert.equal(await ready(ordered),0);assert.equal(await page.evaluate(()=>nestedEffects.length),0);assert(await peer.evaluate(n=>n.isConnected));
  record(name,'ready later inner item and footer stay hidden behind the first outer item without effects');
  await release(pending.filter(r=>item(r)===1));await page.waitForFunction(()=>gooseSolid.exports.read(3)===1n);assert.equal(await ready(ordered),1);assert.equal(await ordered.getByRole('status').count(),3);
  assert.match(await ordered.locator('article').nth(2).textContent(),/Waiting/);assert.match(await ordered.locator('article').nth(3).textContent(),/Waiting/);
  const first=await ordered.locator('article').first().elementHandle();const effects=await page.evaluate(()=>nestedEffects);assert.equal(effects.length,1);assert(effects.every(e=>e.ready===9));
  record(name,'only item one reveals while item three waits behind slower item two');
  await release(pending.filter(r=>item(r)===2));await page.waitForFunction(()=>gooseSolid.tasks.pending()===0);assert.equal(await ready(ordered),4);assert(await first.evaluate(n=>n.isConnected));
  record(name,'items two, three and four reveal together while item one keeps its DOM');
  const at=pending.length;await page.getByRole('button',{name:'Reset together',exact:true}).click();await count(at+4);const work=pending.slice(at);
  await release(work.filter(r=>[3,4].includes(item(r))));await page.waitForFunction(()=>gooseSolid.exports.read(9)===3n&&gooseSolid.exports.read(10)===4n);assert.equal(await ready(together),0);
  await release(work.filter(r=>item(r)===1));await page.waitForFunction(()=>gooseSolid.exports.read(7)===1n);assert.equal(await ready(together),0);assert.equal(await together.getByRole('status').count(),4);
  record(name,'together holds every item until slow item two is ready');
  await release(work.filter(r=>item(r)===2));await page.waitForFunction(()=>gooseSolid.tasks.pending()===0);assert.equal(await ready(together),4);
  let start=pending.length;await page.getByRole('button',{name:'Reset sequential',exact:true}).click();await count(start+4);const stale=pending.slice(start);start=pending.length;
  await page.getByRole('button',{name:'Reset sequential',exact:true}).click();await count(start+4);for(const r of stale)try{await r.fulfill({status:200,body:'999'});}catch{}await release(pending.slice(start));await page.waitForFunction(()=>gooseSolid.tasks.pending()===0);assert.equal(await ready(ordered),4);assert(!String(await ordered.textContent()).includes('999'));
  record(name,'repeated nested reset cancels old work and only publishes the new subtree generation');
  const natural=page.locator('#solid-view > main > section').nth(2);const naturalAt=pending.length;
  await page.getByRole('button',{name:'Reset natural',exact:true}).click();await count(naturalAt+4);const naturalWork=pending.slice(naturalAt);
  for(const [index,id] of [3,4,1,2].entries()){
   await release(naturalWork.filter(r=>item(r)===id));assert.equal(await ready(natural),index+1);assert.match(await natural.locator('article').nth(id-1).textContent(),new RegExp('Ready: '+id));
  }
  assert.deepEqual(await natural.locator('article h3').allTextContents(),['Item 1','Item 2','Item 3','Item 4']);
  assert.equal(await ready(ordered),4);assert.equal(await ready(together),4);
  record(name,'natural reveals three, four, one, two on arrival while preserving numbered positions and ready peers');
  assert.deepEqual(errors,[]);await page.evaluate(()=>{delete performance.now;});await page.unroute('**/reveal-item/*');
  // Actual generated five-job clients and native-produced complete snapshots:
  // inspect range materialization at three levels and behind a Loading scope.
  for(const fixture of ['deep','sever']){
   const dir='build/nested-reveal-policies/'+fixture;let held=[];
   await page.route('**/nested-reveal-fixture.wasm',r=>r.fulfill({status:200,contentType:'application/wasm',body:readFileSync(dir+'/client.wasm')}));
   await page.route('**/nested-reveal-fixture',r=>r.fulfill({status:200,contentType:'text/html',body:'<!doctype html><html><body><div id="solid-view">'+readFileSync(dir+'/ready.html','utf8')+'</div><pre id="solid-task-status"></pre><script id="solid-state" type="application/octet-stream" data-wasm="/nested-reveal-fixture.wasm">'+readFileSync(dir+'/ready.bin').toString('base64')+'</script><script type="module" src="/solid-bridge.js"></script></body></html>'}));
   await page.route('**/compiled-async/input/*',r=>held.push(r));
   assert.equal((await page.goto(origin+'/nested-reveal-fixture')).status(),200);await page.waitForFunction(()=>globalThis.gooseSolid?.accepted);await page.evaluate(()=>{const fixed=performance.now();Object.defineProperty(performance,'now',{configurable:true,value:()=>fixed});});
   await page.getByRole('button',{name:'Reset',exact:true}).click();for(let i=0;i<300&&held.length<10;i++)await new Promise(r=>setTimeout(r,5));assert.equal(held.length,10);
   const released=[];const answer=async index=>{const routes=held.slice(index*2,index*2+2);released.push(...routes.map(r=>new URL(r.request().url()).pathname));await Promise.all(routes.map(r=>r.fulfill({status:200,body:new URL(r.request().url()).pathname.split('/').pop()})));await page.waitForFunction(urls=>urls.every(url=>gooseSolid.tasks.trace.filter(t=>t.url===url&&t.accepted===true).length>=urls.filter(x=>x===url).length),released);};
   if(fixture==='deep'){
    await answer(2);await answer(1);await answer(4);assert.equal(await page.locator('#solid-view').getByText(/^Result/).count(),0);
    await answer(0);await page.waitForFunction(()=>document.querySelector('#solid-view').textContent.includes('Result'));assert.equal(await page.locator('#solid-view').getByText(/^Result/).count(),3);assert.equal(await page.getByText('Pending 3',{exact:true}).count(),1);assert.equal(await page.getByText('Pending 4',{exact:true}).count(),0);await answer(3);
   }else{
    await answer(2);await answer(3);await answer(4);await answer(0);await page.waitForFunction(()=>document.querySelector('#solid-view').textContent.includes('Outer '));assert.equal(await page.getByText('Pending 10',{exact:true}).count(),1);assert.equal(await page.getByText('Pending 20',{exact:true}).count(),1);await answer(1);
   }
   await page.waitForFunction(()=>gooseSolid.tasks.pending()===0);assert.equal(await page.locator('#solid-view').getByText(/^Pending/).count(),0);assert.equal(await page.locator('#solid-view').getByText(/^Result/).count(),fixture==='deep'?5:4);
   assert.deepEqual(errors,[]);record(name,fixture+': native snapshot/generated Wasm preserves ancestor holds and creates inner ranges exactly once');
   await page.unroute('**/compiled-async/input/*');await page.unroute('**/nested-reveal-fixture');await page.unroute('**/nested-reveal-fixture.wasm');
  }
  if(process.argv.includes('--runtime-only'))continue;
  for(const url of ['/learn/concepts/nested-reveal','/reference/reveal']){
   assert.equal((await page.goto(origin+url)).status(),200);await page.waitForSelector('#docs-outline [aria-current="location"]');
   if(url.endsWith('nested-reveal'))assert.equal(await page.locator('pre code.language-gsx').first().textContent(),readFileSync('examples/async/NestedReveal.gsx','utf8'));
   await page.locator('.nav-source').click();const route=JSON.parse(readFileSync('build/website-source/build/gandr/manifest.json','utf8')).routes.find(r=>r.path===url);assert.deepEqual(await page.locator('.source-input pre code').allTextContents(),routeSourceBytes(process.cwd(),route));
  }
  assert.equal((await page.goto(origin+'/examples/nested-reveal')).status(),200);assert.equal(await page.locator('#example-code-panel > pre > code').textContent(),readFileSync('examples/async/NestedReveal.gsx','utf8'));await page.waitForFunction(()=>globalThis.gooseSolid?.accepted);await page.getByRole('button',{name:'Preview',exact:true}).click();const iframe=page.locator('#example-preview-panel iframe');await iframe.waitFor({state:'visible'});
  await iframe.evaluate(node=>new Promise((resolve,reject)=>{let tries=0;const tick=()=>{if(node.contentDocument?.URL.endsWith('/nested-reveal')&&node.contentDocument.readyState==='complete')resolve();else if(++tries>1500)reject(Error('preview not ready'));else setTimeout(tick,10);};tick();}));const frame=await(await iframe.elementHandle()).contentFrame();await frame.waitForFunction(()=>globalThis.gooseSolid?.accepted);assert.equal(await frame.locator('#solid-view article').count(),12);
  record(name,'Learn, Reference and Code/Preview publish the exact authored nested example and source chain');
  assert.equal((await page.request.get(origin+'/roadmap/implemented')).status(),404);assert.deepEqual(errors,[]);
  record(name,'Completed capability archive remains private while the live example stays published');
 }finally{for(const r of pending)try{await r.abort();}catch{}await browser.close();}
}
writeFileSync('build/nested-reveal/browser'+(process.argv.includes('--runtime-only')?'-runtime':'')+'-checks.json',JSON.stringify({checks,fullSuiteRun:false},null,2)+'\n');console.log(checks.length,'nested Reveal browser checks passed');

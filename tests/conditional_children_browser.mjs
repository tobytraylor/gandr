import assert from 'node:assert/strict';
import {readFileSync,writeFileSync,existsSync,readdirSync} from 'node:fs';
import os from 'node:os';import path from 'node:path';
import {routeSourceBytes} from './route_sources.mjs';
import {chromium,firefox} from 'playwright';
const origin='http://127.0.0.1:5575',checks=[];
function record(browser,check){checks.push({browser,check});console.log('PASS',browser,check);}
function executable(name,type){if(existsSync(type.executablePath()))return type.executablePath();const cache=path.join(os.homedir(),'.cache/ms-playwright');for(const d of readdirSync(cache).filter(d=>d.startsWith(name==='chromium'?'chromium_headless_shell-':'firefox-')).sort((a,b)=>b.localeCompare(a,undefined,{numeric:true}))){const p=path.join(cache,d,name==='chromium'?'chrome-headless-shell-linux64/chrome-headless-shell':'firefox/firefox');if(existsSync(p))return p;}}
for(const[name,type]of[['chromium',chromium],['firefox',firefox]]){
 const browser=await type.launch({headless:true,executablePath:executable(name,type)});
 try{
  const page=await browser.newPage({viewport:{width:1440,height:1000},reducedMotion:'reduce'}),errors=[];page.on('pageerror',e=>errors.push(String(e)));
  for(const route of ['/learn/concepts/conditional-children','/reference/show']){
   assert.equal((await page.goto(origin+route)).status(),200);await page.waitForSelector('#docs-outline [aria-current="location"]');
   await page.locator('.nav-source').click();const manifest=JSON.parse(readFileSync('build/website-source/build/gandr/manifest.json')),source=manifest.routes.find(r=>r.path===route);assert.deepEqual(await page.locator('.source-input pre code').allTextContents(),routeSourceBytes(process.cwd(),source));
  }
  record(name,'Learn/Reference explain the bounded contract and expose exact authored source');
  const pending=[];
  await page.route('**/compiled-async/input/*',route=>{pending.push(route);});
  await page.goto(origin+'/examples/conditional-children');assert.equal(await page.locator('#example-code-panel > pre > code').textContent(),readFileSync('examples/async/ConditionalChildren.gsx','utf8'));
  await page.waitForFunction(()=>globalThis.gooseSolid?.accepted);await page.getByRole('button',{name:'Preview',exact:true}).click();
  const iframe=page.locator('#example-preview-panel iframe');await iframe.waitFor({state:'visible'});
  await iframe.evaluate(node=>new Promise((resolve,reject)=>{let tries=0;const tick=()=>{if(node.contentDocument?.URL.endsWith('/conditional-children')&&node.contentDocument.readyState==='complete')resolve();else if(++tries>200)reject(Error('preview not ready'));else setTimeout(tick,10);};tick();}));
  const frame=await(await iframe.elementHandle()).contentFrame();await frame.waitForFunction(()=>globalThis.gooseSolid?.accepted);
  const conditional=frame.locator('#solid-view > main > section').nth(0),sibling=frame.locator('#solid-view > main > section').nth(1);
  assert.equal(await conditional.locator('article').count(),0);assert.equal(pending.length,0);assert.equal(await frame.evaluate(()=>gooseSolid.metrics.branchWrites.length),0);
  const siblingNode=await sibling.locator('article').elementHandle();
  record(name,'hidden SSR resumes with stable empty anchors and no refetch or DOM rewrite');
  async function count(n){for(let i=0;i<100&&pending.length<n;i++)await page.waitForTimeout(5);assert.equal(pending.length,n);}
  const release=async routes=>{for(const r of routes)await r.fulfill({status:200,contentType:'text/plain',body:new URL(r.request().url()).pathname.split('/').pop()});};
  await frame.getByRole('button',{name:'Show conditional child',exact:true}).click();await count(2);assert.equal(await conditional.locator('article').count(),0);
  await release(pending.slice(0,1));await page.waitForTimeout(10);assert.equal(await conditional.locator('article').count(),0);await release(pending.slice(1,2));await conditional.locator('article').waitFor();
  const firstGeneration=await conditional.locator('button').getAttribute('data-gs-component-generation');assert.equal(await frame.evaluate(()=>gooseSolid.exports.read(2)),0n);
  record(name,'first mount starts concurrent work and inserts real DOM only when both results are ready');
  let at=pending.length;await conditional.getByRole('button',{name:'Update this panel',exact:true}).click();await count(at+2);await release(pending.slice(at));await frame.waitForFunction(()=>gooseSolid.exports.read(2)===1n);
  assert((await conditional.innerText()).includes('local: 1'));
  at=pending.length;await conditional.getByRole('button',{name:'Update this panel',exact:true}).click();await count(at+2);const old=pending.slice(at);
  await frame.getByRole('button',{name:'Hide conditional child',exact:true}).click();await frame.waitForFunction(()=>document.querySelectorAll('#solid-view > main > section:first-of-type article').length===0);
  await frame.waitForFunction(()=>gooseSolid.tasks.pending()===0);assert(await siblingNode.evaluate(n=>n.isConnected));assert.equal(await frame.evaluate(()=>gooseSolid.exports.read(4)),0n);
  record(name,'hide removes branch DOM and cancels its pending requests while retaining the sibling node');
  at=pending.length;await frame.getByRole('button',{name:'Show conditional child',exact:true}).click();await count(at+2);await release(pending.slice(at));await conditional.locator('article').waitFor();
  const nextGeneration=await conditional.locator('button').getAttribute('data-gs-component-generation');assert(BigInt(nextGeneration)>BigInt(firstGeneration));assert.equal(await frame.evaluate(()=>gooseSolid.exports.read(2)),0n);
  const before=pending.length;assert.equal(await frame.evaluate(gen=>gooseSolid.exports.event_component(0,BigInt(gen)),firstGeneration),0n);await page.waitForTimeout(10);assert.equal(pending.length,before);
  record(name,'remount uses fresh local state and rejects events carrying the retired generation');
  await frame.getByRole('button',{name:'Hide conditional child',exact:true}).click();await frame.waitForFunction(()=>gooseSolid.exports.read(0)===0n);
  at=pending.length;await frame.getByRole('button',{name:'Show conditional child',exact:true}).click();await count(at+2);await frame.getByRole('button',{name:'Hide conditional child',exact:true}).click();await frame.waitForFunction(()=>gooseSolid.tasks.pending()===0);assert.equal(await conditional.locator('article').count(),0);
  record(name,'a pending first mount can be explicitly hidden without inserting incomplete DOM');
  at=pending.length;await sibling.getByRole('button',{name:'Update this panel',exact:true}).click();await count(at+2);await release(pending.slice(at));await frame.waitForFunction(()=>gooseSolid.exports.read(4)===1n);assert(await siblingNode.evaluate(n=>n.isConnected));
  await page.getByRole('button',{name:'Code',exact:true}).click();await page.getByRole('button',{name:'Preview',exact:true}).click();assert.equal(await frame.evaluate(()=>gooseSolid.exports.read(4)),1n);
  record(name,'the sibling stays usable and retains state across Code/Preview while the branch is absent');
  for(const r of [...old,...pending.slice(at-2,at)])try{await r.abort();}catch{}
  assert.deepEqual(errors,[]);
 }finally{await browser.close();}
}
writeFileSync('build/conditional_children/browser-checks.json',JSON.stringify({date:new Date().toISOString(),checks,fullSuiteRun:false,scope:'Only new conditional docs/example with controlled real-browser responses and retained DOM identity.'},null,2)+'\n');console.log(`${checks.length} conditional Chromium/Firefox checks passed`);

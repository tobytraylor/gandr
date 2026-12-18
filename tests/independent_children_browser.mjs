// Focused publication check against the running reserved-port preview.
import assert from 'node:assert/strict';
import {readFileSync,writeFileSync,existsSync,readdirSync} from 'node:fs';
import os from 'node:os';import path from 'node:path';
import {routeSourceBytes} from './route_sources.mjs';
import {chromium,firefox} from 'playwright';
const origin='http://127.0.0.1:5575',checks=[];
function record(check){checks.push(check);console.log('PASS',check.browser,check.check);}
function executable(name,type){if(existsSync(type.executablePath()))return type.executablePath();const cache=path.join(os.homedir(),'.cache/ms-playwright');for(const d of readdirSync(cache).filter(d=>d.startsWith(name==='chromium'?'chromium_headless_shell-':'firefox-')).sort((a,b)=>b.localeCompare(a,undefined,{numeric:true}))){const p=path.join(cache,d,name==='chromium'?'chrome-headless-shell-linux64/chrome-headless-shell':'firefox/firefox');if(existsSync(p))return p;}}
for(const[name,type]of[['chromium',chromium],['firefox',firefox]]){
 const browser=await type.launch({headless:true,executablePath:executable(name,type)});
 try{
  const page=await browser.newPage({viewport:{width:1440,height:1000},reducedMotion:'reduce'}),errors=[];page.on('pageerror',e=>errors.push(String(e)));
  await page.goto(origin+'/learn/why-gandr');assert.equal(await page.locator('h1').textContent(),'Why Gandr');
  const details=page.locator('.docs-content details');assert.equal(await details.count(),14);assert.equal(await details.locator('summary > strong').count(),14);
  assert((await page.locator('.docs-attribution').first().textContent()).includes('adapted from'));
  assert.equal(await page.locator('.docs-content a[href="https://aardappel.github.io/goose/index.html#why-goose"]').count(),1);
  await details.first().locator('summary').click();assert.equal(await details.first().getAttribute('open'),'');await details.first().locator('summary').click();assert.equal(await details.first().getAttribute('open'),null);
  await details.nth(1).locator('summary').focus();await page.keyboard.press('Enter');assert.equal(await details.nth(1).getAttribute('open'),'');record({browser:name,check:'14 bold native accordion topics, attribution, mouse and keyboard expansion'});
  for(const route of ['/learn/concepts/ownership','/reference/ownership']){
   assert.equal((await page.goto(origin+route)).status(),200);await page.waitForSelector('#docs-outline [aria-current="location"]');assert((await page.locator('.docs-content').textContent()).includes('DOM'));
   await page.locator('.nav-source').click();const manifest=JSON.parse(readFileSync('build/website-source/build/gandr/manifest.json'));const source=manifest.routes.find(r=>r.path===route);assert.deepEqual(await page.locator('.source-input pre code').allTextContents(),routeSourceBytes(process.cwd(),source));
  }
  record({browser:name,check:'Learn/Reference articles render with native outlines and exact Markdown/template source'});
  for(const route of ['/examples/goose-basics','/examples/goose-inline','/examples/goose-references']){
   await page.goto(origin+route);assert((await page.locator('.docs-attribution').textContent()).includes('We took these examples from there'));assert.equal(await page.locator('.docs-attribution a').getAttribute('href'),'https://aardappel.github.io/goose/docs/tutorial.html');
  }
  record({browser:name,check:'independently reachable Goose examples carry direct upstream credit'});
  const pending=[];
  await page.route('**/compiled-async/input/*',route=>{pending.push(route);});
  await page.goto(origin+'/examples/independent-children');assert.equal(await page.locator('#example-code-panel > pre > code').textContent(),readFileSync('examples/async/IndependentChildren.gsx','utf8'));
  await page.waitForFunction(()=>globalThis.gooseSolid?.accepted);await page.getByRole('button',{name:'Preview',exact:true}).click();
  const iframe=page.locator('#example-preview-panel iframe');await iframe.waitFor({state:'visible'});
  await iframe.evaluate(node=>new Promise((resolve,reject)=>{let tries=0;const tick=()=>{if(node.contentDocument?.URL.endsWith('/independent-children')&&node.contentDocument.readyState==='complete')resolve();else if(++tries>200)reject(Error('preview document not ready'));else setTimeout(tick,10);};tick();}));
  const frame=await (await iframe.elementHandle()).contentFrame();
  try { await frame.waitForFunction(()=>globalThis.gooseSolid?.accepted,undefined,{timeout:10000}); } catch(error) { console.log('PREVIEW',name,errors,await frame.evaluate(()=>({url:document.URL,boot:document.querySelector('#solid-boot')?.textContent,body:document.body.textContent.slice(-250)}))); throw error; } assert.equal(pending.length,0);
  const buttons=frame.getByRole('button',{name:'Update this panel',exact:true});await buttons.first().click();
  for(let i=0;i<100&&pending.length<2;i++)await page.waitForTimeout(5);assert.equal(pending.length,2);
  await buttons.nth(1).click();for(let i=0;i<100&&pending.length<4;i++)await page.waitForTimeout(5);assert.equal(pending.length,4);
  const release=async routes=>{for(const route of routes)await route.fulfill({status:200,contentType:'text/plain',body:new URL(route.request().url()).pathname.split('/').pop()});};
  await release(pending.slice(2));await frame.waitForFunction(()=>gooseSolid.exports.read(3)===4n);assert.equal(await frame.evaluate(()=>gooseSolid.exports.read(1)),3n);assert.equal(await frame.evaluate(()=>gooseSolid.exports.status()),1);
  await release(pending.slice(0,2));await frame.waitForFunction(()=>gooseSolid.exports.status()===2);assert.equal(await frame.evaluate(()=>gooseSolid.exports.read(1)),4n);
  let at=pending.length;await frame.getByRole('button',{name:'Update both together',exact:true}).click();for(let i=0;i<100&&pending.length<at+4;i++)await page.waitForTimeout(5);assert.equal(pending.length,at+4);await release(pending.slice(at,at+2));await page.waitForTimeout(15);assert.equal(await frame.evaluate(()=>gooseSolid.exports.read(0)),10n);await release(pending.slice(at+2));await frame.waitForFunction(()=>gooseSolid.exports.read(0)===11n&&gooseSolid.exports.status()===2);
  record({browser:name,check:'actual source preview resumes without refetch, independent children update concurrently and shared changes stay atomic'});
  at=pending.length;await buttons.first().click();for(let i=0;i<100&&pending.length<at+2;i++)await page.waitForTimeout(5);assert.equal(pending.length,at+2);await frame.evaluate(()=>gooseSolid.exports.dispose_child(1,gooseSolid.exports.component_generation(1)));await frame.waitForFunction(()=>gooseSolid.tasks.pending()===0);assert.equal(await frame.evaluate(()=>gooseSolid.exports.component_generation(1)),0n);await buttons.first().click();await page.waitForTimeout(10);assert.equal(pending.length,at+2);
  await page.getByRole('button',{name:'Code',exact:true}).click();await page.getByRole('button',{name:'Preview',exact:true}).click();assert.equal(await frame.evaluate(()=>gooseSolid.exports.read(0)),11n);record({browser:name,check:'lifecycle interop rejects retired events and code/preview switching retains the live sibling'});
  for(const route of pending.slice(at))try{await route.abort();}catch{}
  assert.deepEqual(errors,[]);
 }finally{await browser.close();}
}
writeFileSync('build/independent_children/browser-checks.json',JSON.stringify({date:new Date().toISOString(),checks,scope:'Only new ownership/attribution pages and the source-backed independent-child preview. Full suite deferred.',fullSuiteRun:false},null,2)+'\n');console.log(`${checks.length} focused Chromium/Firefox publication checks passed`);

import assert from 'node:assert/strict';
import {chromium,firefox} from 'playwright';
import {createServer} from 'node:http';
import {execFileSync} from 'node:child_process';
import {existsSync,mkdirSync,readFileSync,readdirSync,writeFileSync} from 'node:fs';
import {once} from 'node:events';
import {createHash} from 'node:crypto';
import os from 'node:os';import path from 'node:path';
const fixture=process.argv.includes('--fixture'),out='build/async-illustration';mkdirSync(out,{recursive:true});
let server,origin=process.env.GANDR_SITE_URL||'http://127.0.0.1:5575';
if(fixture){
 execFileSync('python3',['scripts/build-async-illustration.py'],{stdio:'inherit',timeout:120000});
 const files=new Map([['/',[out+'/index.html','text/html']],['/animation.wasm',[out+'/animation.wasm','application/wasm']],['/site.css',['website/site.css','text/css']],['/async-execution.css',['website/visualizations/async-execution.css','text/css']],['/document-clock.js',['website/public/document-clock.js','text/javascript']],['/solid-bridge.js',['packages/browser/solid-bridge.js','text/javascript']]]);
 for(const file of ['runtime.js','memory.js','std.js','float.js','math.js'])files.set('/vendor/'+file,['packages/browser/vendor/'+file,'text/javascript']);
 server=createServer((req,res)=>{const file=files.get(req.url);if(!file){res.writeHead(404);res.end();return;}res.writeHead(200,{'content-type':file[1]});res.end(readFileSync(file[0]));});
 server.listen(5590,'127.0.0.1');await once(server,'listening');origin='http://127.0.0.1:5590';
}
const reports=[];
function executable(name,type){if(existsSync(type.executablePath()))return type.executablePath();const dir=path.join(os.homedir(),'.cache/ms-playwright');const item=readdirSync(dir).filter(s=>s.startsWith(name==='chromium'?'chromium_headless_shell-':'firefox-')).sort().reverse()[0];return path.join(dir,item,name==='chromium'?'chrome-headless-shell-linux64/chrome-headless-shell':'firefox/firefox');}
try{for(const[name,type]of[['chromium',chromium],['firefox',firefox]]){
 const browser=await type.launch({headless:true,executablePath:executable(name,type)});
 try{
  const page=await browser.newPage({viewport:{width:1040,height:1200}}),errors=[],requests=[];
  page.on('pageerror',e=>errors.push(e.message));page.on('request',r=>requests.push(r.url()));
  await page.goto(origin+(fixture?'/':'/learn/concepts/async-dispatch'));await page.waitForFunction(()=>globalThis.gooseSolid?.accepted);
  const rows=page.locator('.execution-node');assert.equal(await rows.count(),6);
  const phase=()=>page.evaluate(()=>Number(gooseSolid.exports.read(0)));
  const step=async target=>{while(await phase()<target)await page.getByRole('button',{name:'Step',exact:true}).click();assert.equal(await phase(),target);};
  assert.equal(await page.locator('.execution-tree code, .execution-bottom code').count(),0);
  assert.doesNotMatch(await page.locator('.execution-demo').innerText(),/Lumen Studio|Metric|Profile|Dashboard|GET \/api|PATCH #/);
  assert.equal(await page.locator('.node-shape').count(),6);
  assert.equal(await page.getByRole('button',{name:'Stream as ready',exact:true}).getAttribute('aria-pressed'),'true','streaming is the initial teaching mode');
  await page.getByRole('button',{name:'Wait for all',exact:true}).click();
  assert.equal(await phase(),0);await step(1);
  assert.equal(await page.locator('.node-network:not(.no-request) .flight-out').count(),4,'four independent requests start together');
  assert.equal(await page.locator('.node-visiting').count(),0,'rendering does not discover the requests');
  assert.equal(await page.locator('.execution-stream .output-block:visible').count(),0);
  await step(5);assert(await rows.nth(0).evaluate(n=>n.classList.contains('node-ready')));assert(await rows.nth(1).evaluate(n=>n.classList.contains('node-ready')),'dependent child ready with its parent');
  await step(7);assert(await rows.nth(3).evaluate(n=>n.classList.contains('node-ready')));assert(!await rows.nth(2).evaluate(n=>n.classList.contains('node-ready')),'later item completes before an earlier item');
  await step(12);assert.equal(await page.locator('.node-ready').count(),6);assert(await rows.nth(0).evaluate(n=>n.classList.contains('node-visiting')),'renderer starts on last completion');
  assert.equal(await page.locator('.execution-stream .output-filled:visible').count(),1);
  await step(18);
  assert.equal(await page.locator('.execution-stream .output-filled:visible').count(),6);
  assert.equal(await page.locator('.browser-content .output-filled:visible').count(),6);
  if(name==='chromium')await page.screenshot({path:out+'/completed.png',fullPage:true});
  await page.getByRole('button',{name:'Stream as ready',exact:true}).click();assert.equal(await phase(),0);await step(4);
  assert.equal(await page.locator('.execution-stream .output-hole:visible').count(),1);
  assert.equal(await page.locator('.execution-stream .output-hole:visible').innerText(),'Placeholder');
  assert.equal(await page.locator('.execution-stream .output-filled:visible').innerText(),'Static HTML');
  await step(5);assert(await rows.nth(1).evaluate(n=>n.classList.contains('node-ready')));assert(!await rows.nth(1).evaluate(n=>n.classList.contains('node-patching')),'ready deferred results wait for shell completion');assert(await rows.nth(2).evaluate(n=>n.classList.contains('node-visiting')));
  await step(7);
  assert(await page.locator('.execution-stream .output-block').nth(3).evaluate(n=>n.classList.contains('output-hole')));
  assert(await page.locator('.execution-stream .output-block').nth(2).evaluate(n=>n.classList.contains('output-hole')));
  await step(8);assert.equal(await page.locator('.execution-stream .output-block:visible').count(),5);
  await page.evaluate(()=>globalThis.outputShapes=[...document.querySelectorAll('.execution-bottom .output-block')]);
  assert.equal(await page.locator('.execution-stream .output-filled:visible').count(),1,'only static shell sent before the deferred patch phase');
  await step(9);assert(await rows.nth(1).evaluate(n=>n.classList.contains('node-patching')));
  assert.equal(await page.locator('.execution-stream .output-block').nth(1).innerText(),'','a patch replaces its placeholder label');
  await step(10);assert(await page.locator('.execution-stream .output-block').nth(3).evaluate(n=>n.classList.contains('output-filled')));
  assert(await page.locator('.execution-stream .output-block').nth(2).evaluate(n=>n.classList.contains('output-hole')),'later sibling can patch before earlier sibling');
  if(name==='chromium')await page.screenshot({path:out+'/streaming.png',fullPage:true});
  await step(12);
  assert.equal(await page.locator('.execution-bottom .output-hole:visible').count(),0);
  assert.equal(await page.locator('.execution-stream .output-filled:visible').count(),6);
  assert(await page.evaluate(()=>outputShapes.every((n,i)=>n===document.querySelectorAll('.execution-bottom .output-block')[i])),'results fill retained placeholders');
  await page.clock.install();await page.getByRole('button',{name:'Reset',exact:true}).click();await page.getByRole('button',{name:'Play',exact:true}).click();await page.clock.runFor(1105);assert.equal(await phase(),1,'generic clock advances Goose state');await page.getByRole('button',{name:'Pause',exact:true}).click();await page.clock.runFor(2500);assert.equal(await phase(),1,'Pause stops timer delivery');await page.getByRole('button',{name:'Step',exact:true}).click();assert.equal(await phase(),2);
  await page.setViewportSize({width:390,height:900});assert(await page.evaluate(()=>document.documentElement.scrollWidth<=innerWidth+1),'diagram fits mobile');
  if(name==='chromium')await page.screenshot({path:out+'/mobile.png',fullPage:true});
  await page.emulateMedia({reducedMotion:'reduce'});assert.equal(await page.locator('.request-flight').first().evaluate(n=>getComputedStyle(n).animationName),'none');
  assert(!requests.some(url=>new URL(url).pathname.startsWith('/api/')),'no invented real API requests');assert.deepEqual(errors,[]);
  let retainedSidebarNavigation=false,iframeHeight=false;
  if(!fixture){
    await page.goto(origin+'/learn/concepts/reactivity');
    await page.evaluate(()=>{globalThis.animationNavMarker='retained';globalThis.animationSidebar=document.querySelector('.docs-sidebar');});
    const illustrationLink=page.locator('.docs-sidebar a[href="/learn/concepts/async-dispatch"]');
    await illustrationLink.evaluate(link=>{for(let parent=link.parentElement;parent;parent=parent.parentElement)if(parent.tagName==='DETAILS')parent.open=true;});
    await illustrationLink.click();
    await page.waitForURL('**/learn/concepts/async-dispatch');
    assert.equal(await page.evaluate(()=>globalThis.animationNavMarker),'retained');
    assert(await page.evaluate(()=>animationSidebar===document.querySelector('.docs-sidebar')));
    const frame=page.locator('.async-illustration-frame');await frame.scrollIntoViewIfNeeded();
    await page.waitForFunction(()=>{const f=document.querySelector('.async-illustration-frame');return f?.style.height&&Number.parseInt(f.style.height)>400;});
    const embedded=await (await frame.elementHandle()).contentFrame();
    await embedded.waitForFunction(()=>globalThis.gooseSolid?.accepted);
    const content=page.frameLocator('.async-illustration-frame');
    await content.locator('.execution-demo').waitFor();
    await content.getByRole('button',{name:'Step',exact:true}).click();
    assert.equal(await embedded.evaluate(()=>Number(gooseSolid.exports.read(0))),1);
    retainedSidebarNavigation=true;iframeHeight=true;
  }
  reports.push({engine:name,requestFanout:4,nodes:6,dependentReadySameFrame:true,orderedSerialization:true,sharedDeadlineHoles:true,outOfOrderPatches:true,retainedOutputShapes:true,playPauseStep:true,mobileWidth:390,reducedMotion:true,realApiRequests:0,retainedSidebarNavigation,iframeHeight});
 }finally{await browser.close();}
}}finally{if(server){server.closeAllConnections();server.close();await once(server,'close');}}
const hashes={};for(const file of ['website/visualizations/async-execution.gsx','website/visualizations/async-execution.css','website/public/document-clock.js'])hashes[file]=createHash('sha256').update(readFileSync(file)).digest('hex');
writeFileSync(out+(fixture?'/fixture-checks.json':'/site-checks.json'),JSON.stringify({origin,fixture,hashes,reports,simulation:true,compilerStreamingRecorded:false,fullSuiteRun:false},null,2)+'\n');console.log(JSON.stringify({reports}));

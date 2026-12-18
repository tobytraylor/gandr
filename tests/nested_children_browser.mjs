// Actual generated nested Show state and browser DOM, with controlled responses.
import assert from 'node:assert/strict';
import {readFileSync,mkdirSync,writeFileSync} from 'node:fs';
import {chromium,firefox} from 'playwright';
import {createServer} from 'node:http';
import {once} from 'node:events';
import {execFileSync} from 'node:child_process';
const checks=[];let origin=process.env.GANDR_SITE_URL||'http://127.0.0.1:5575',server;
if(process.argv.includes('--fixture')){
 execFileSync('python3',['scripts/build-nested-children.py'],{stdio:'inherit'});
 const folder='build/async-core-batch/children';
 const html='<!doctype html><html><head><meta charset="utf-8"></head><body><span id="solid-boot">Server rendered</span><div id="solid-view">'+readFileSync(folder+'/body.html','utf8')+'</div><script id="solid-state" type="application/octet-stream" data-wasm="/nested-children.wasm">'+readFileSync(folder+'/state.bin').toString('base64')+'</script><script type="module" src="/solid-bridge.js"></script></body></html>';
 const files=new Map([['/nested-children.wasm',['build/public/nested-children.wasm','application/wasm']]]);
 for(const file of ['solid-bridge.js','task-bridge.js','stream-clock.js','vendor/runtime.js','vendor/memory.js','vendor/std.js','vendor/float.js','vendor/math.js'])files.set('/'+file,['packages/browser/'+file,'text/javascript']);
 server=createServer((req,res)=>{if(req.url==='/nested-children'){res.writeHead(200,{'content-type':'text/html'});res.end(html);return;}const file=files.get(req.url);if(!file){res.writeHead(404);res.end();return;}res.writeHead(200,{'content-type':file[1]});res.end(readFileSync(file[0]));});
 server.listen(5589,'127.0.0.1');await once(server,'listening');origin='http://127.0.0.1:5589';
}
try{
for(const[name,engine]of[['chromium',chromium],['firefox',firefox]]){
 const browser=await engine.launch({headless:true});
 try{
  const page=await browser.newPage();const errors=[],pending=[];
  page.on('pageerror',e=>errors.push(e.message));
  await page.route('**/compiled-async/input/**',async route=>{pending.push(route);});
  await page.goto(origin+'/nested-children');await page.waitForFunction(()=>globalThis.gooseSolid?.accepted);
  const content=page.locator('#solid-view');const parent=content.getByRole('button',{name:'Toggle parent',exact:true}),child=content.getByRole('button',{name:'Toggle child',exact:true});
  assert.equal(pending.length,0);assert.equal(await content.locator('p').count(),0);
  await parent.click();await page.waitForFunction(()=>gooseSolid.tasks.pending()===2);
  assert.equal(pending.length,2);assert.equal(await content.locator('p').count(),0);
  const answer=async routes=>{for(const route of routes){const key=new URL(route.request().url()).pathname.split('/').at(-1);try{await route.fulfill({status:200,body:key});}catch(error){if(!/closed|canceled|cancelled|intercept/i.test(error.message))throw error;}}};
  await answer(pending.splice(0));await content.getByText('18',{exact:true}).waitFor();
  checks.push(name+': nested work starts on parent mount and renders after both results');
  const parentNode=await parent.elementHandle();
  await child.click();await page.waitForFunction(()=>document.querySelector('#solid-view p')===null);
  assert(await parentNode.evaluate(n=>n.isConnected));
  await child.click();await page.waitForFunction(()=>gooseSolid.tasks.pending()===2);assert.equal(pending.length,2);
  const stale=pending.splice(0);await parent.click();await page.waitForFunction(()=>gooseSolid.tasks.pending()===0);
  await answer(stale);assert.equal(await content.locator('p').count(),0);
  checks.push(name+': child remount starts fresh work; hiding parent prevents late DOM publication');
  await parent.click();await page.waitForFunction(()=>gooseSolid.tasks.pending()===2);assert.equal(pending.length,2);
  await answer(pending.splice(0));await content.getByText('18',{exact:true}).waitFor();
  assert(await parentNode.evaluate(n=>n.isConnected));assert.deepEqual(errors,[]);
  checks.push(name+': reopening the parent restores a working fresh nested lifetime');
 }finally{await browser.close();}
}
}finally{if(server){server.closeAllConnections();server.close();await once(server,'close');}}
mkdirSync('build/async-core-batch/children',{recursive:true});
writeFileSync('build/async-core-batch/children/browser-checks.json',JSON.stringify({checks,fullSuiteRun:false},null,2)+'\n');
console.log('PASS nested children: '+checks.length+' browser checks');

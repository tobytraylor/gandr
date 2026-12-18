import assert from 'node:assert/strict';
import {existsSync,readFileSync,readdirSync,writeFileSync} from 'node:fs';
import os from 'node:os';
import path from 'node:path';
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
const manifest=JSON.parse(readFileSync('build/errored/manifest.json','utf8'));
const retryEvent=manifest.events.find(e=>e.instructions.some(i=>i.kind==='reset-error'));
function record(engine,check){checks.push({engine,check});console.log('PASS',engine,check);}
for(const[name,type]of [['chromium',chromium],['firefox',firefox]]){
  const browser=await type.launch({headless:true,executablePath:executable(name,type)}),pending=[];
  try{
    const page=await browser.newPage({viewport:{width:1440,height:1000},reducedMotion:'reduce'}),errors=[];
    page.on('pageerror',e=>errors.push(String(e)));
    for(const route of ['/learn/concepts/errored','/reference/errored']){
      assert.equal((await page.goto(origin+route)).status(),200);
      await page.waitForSelector('#docs-outline [aria-current="location"]');
      if(route.endsWith('/concepts/errored'))assert.equal(await page.locator('pre code.language-gsx').first().textContent(),readFileSync('examples/async/Errored.gsx','utf8'));
      await page.locator('.nav-source').click();
      const source=JSON.parse(readFileSync('build/website-source/build/gandr/manifest.json','utf8')).routes.find(r=>r.path===route);
      assert.deepEqual(await page.locator('.source-input pre code').allTextContents(),routeSourceBytes(process.cwd(),source));
    }
    record(name,'Learn/Reference publish current docs and exact source/layout inputs');
    assert.equal((await page.request.get(origin+'/roadmap/implemented')).status(),404);
    assert.equal((await page.goto(origin+'/roadmap')).status(),200);assert.equal(await page.locator('#R04 a[href="/reference/errored"]').count(),1);
    record(name,'Completed capability archive remains private while the roadmap gate stays visible');
    await page.route('**/compiled-async/input/*',r=>{pending.push(r);});
    assert.equal((await page.goto(origin+'/examples/errored')).status(),200);
    assert.equal(await page.locator('#example-code-panel > pre > code').textContent(),readFileSync('examples/async/Errored.gsx','utf8'));
    await page.waitForFunction(()=>globalThis.gooseSolid?.accepted);
    await page.getByRole('button',{name:'Preview',exact:true}).click();
    const iframe=page.locator('#example-preview-panel iframe');await iframe.waitFor({state:'visible'});
    await iframe.evaluate(node=>new Promise((resolve,reject)=>{let tries=0;const tick=()=>{if(node.contentDocument?.URL.endsWith('/errored-boundaries')&&node.contentDocument.readyState==='complete')resolve();else if(++tries>500)reject(Error('preview not ready'));else setTimeout(tick,10);};tick();}));
    const frame=await(await iframe.elementHandle()).contentFrame();await frame.waitForFunction(()=>globalThis.gooseSolid?.accepted);
    const guard=frame.locator('#solid-view > main > section').nth(0),sibling=frame.locator('#solid-view > main > section').nth(1);
    assert.equal(pending.length,0);assert.equal(await guard.locator('article').count(),1);assert.equal(await sibling.locator('article').count(),1);
    assert.equal(await frame.evaluate(()=>gooseSolid.metrics.branchWrites.length),0);assert.equal(await frame.evaluate(()=>gooseSolid.metrics.textWrites.length),0);
    record(name,'completed native SSR resumes the real iframe without refetch or DOM rewrites');
    const siblingNode=await sibling.locator('article').elementHandle();
    async function count(n){for(let i=0;i<400&&pending.length<n;i++)await page.waitForTimeout(5);assert.equal(pending.length,n);}
    async function release(routes,status=200){for(const r of routes)try{await r.fulfill({status,contentType:'text/plain',body:new URL(r.request().url()).pathname.split('/').pop()});}catch(e){if(!/already handled|closed/.test(String(e)))throw e;}}
    await guard.getByRole('button',{name:'Update panel',exact:true}).click();await frame.waitForFunction(()=>gooseSolid.exports.read(3)===1n);
    const guardNode=await guard.locator('article').elementHandle();
    await frame.evaluate(()=>{
      globalThis.errorEffectChecks=[];let output='';const log=console.log;
      console.log=(...args)=>{output+=args.join('');let end;while((end=output.indexOf('\n'))>=0){const line=output.slice(0,end);output=output.slice(end+1);if(line==='panel=-398')errorEffectChecks.push(document.querySelector('#solid-view > main > section:first-of-type article')?.textContent.includes('-398')===true);}log(...args);};
    });
    await frame.getByRole('button',{name:'Fail panel',exact:true}).click();await count(2);
    assert(await guardNode.evaluate(n=>n.isConnected));assert.equal(await guard.getByRole('alert').count(),0);
    record(name,'pending failed refresh retains ready DOM and local state');
    await release(pending.slice(0,1),500);await guard.getByRole('alert').waitFor();
    assert.equal(await guard.locator('article').count(),0);assert.match(await guard.getByRole('alert').textContent(),/network request failed/);assert(await siblingNode.evaluate(n=>n.isConnected));
    const old=await frame.evaluate(i=>gooseSolid.exports.component_generation(i),retryEvent.instance);
    record(name,'failed work replaces only its guarded range with a safe typed fallback');
    const at=pending.length;
    await sibling.getByRole('button',{name:'Refresh panel',exact:true}).click();await count(at+2);await release(pending.slice(at));
    await frame.getByRole('button',{name:'Update shell (0)',exact:true}).click();await frame.waitForFunction(()=>gooseSolid.exports.read(2)===1n);
    assert.equal(await guard.getByRole('alert').count(),1);assert(await siblingNode.evaluate(n=>n.isConnected));
    record(name,'sibling and shell updates remain usable during an error');
    let start=pending.length;await guard.getByRole('button',{name:'Try again',exact:true}).click();await count(start+2);assert.equal(await guard.getByRole('alert').count(),1);
    await guard.getByRole('button',{name:'Try again',exact:true}).click();await page.waitForTimeout(15);assert.equal(pending.length,start+2);
    await release(pending.slice(start,start+1),500);
    await frame.waitForFunction(({instance,old})=>gooseSolid.exports.component_generation(instance)>old,{instance:retryEvent.instance,old});
    assert.equal(await frame.evaluate(({event,old})=>gooseSolid.exports.event_component(event,old),{event:retryEvent.id,old}),0n);
    assert.deepEqual(await frame.evaluate(()=>errorEffectChecks),[]);
    record(name,'failed retry renews fallback generation and rejects duplicate or stale reset');
    start=pending.length;await guard.getByRole('button',{name:'Try again',exact:true}).click();await count(start+2);await release(pending.slice(start));
    await guard.locator('article').waitFor();assert.equal(await guard.getByRole('alert').count(),0);assert.match(await guard.locator('article').textContent(),/local:\s*1/);assert(await siblingNode.evaluate(n=>n.isConnected));
    record(name,'successful retry restores content with retained local state and stable sibling DOM');
    assert.deepEqual(await frame.evaluate(()=>errorEffectChecks),[true]);
    record(name,'hidden content effects stay silent and recovery DOM exists before its effect');
    start=pending.length;await frame.getByRole('button',{name:'Change shared input',exact:true}).click();await count(start+4);await release(pending.slice(start));
    await frame.waitForFunction(()=>gooseSolid.exports.read(0)===4n);
    assert.equal(await guard.getByRole('alert').count(),0);assert.equal(await guard.locator('article').count(),1);
    record(name,'shared input starts guard and sibling requests concurrently and publishes coherently');
    // Native initial error waits for its sibling and transfers a completed safe image.
    const response=await page.goto(origin+'/errored-boundaries/error');assert.equal(response.status(),200);
    await page.waitForFunction(()=>globalThis.gooseSolid?.accepted);
    assert.equal(await page.getByRole('alert').count(),1);assert.equal(await page.locator('#solid-view > main > section').nth(1).locator('article').count(),1);
    assert.equal(pending.length,start+4);assert.equal(await page.evaluate(()=>gooseSolid.metrics.branchWrites.length),0);assert.equal(await page.evaluate(()=>gooseSolid.tasks.trace.length),0);
    record(name,'completed native error SSR resumes without refetch while its sibling renders normally');
    start=pending.length;await page.getByRole('button',{name:'Restore input',exact:true}).click();await count(start+2);await release(pending.slice(start));
    await page.locator('#solid-view > main > section').nth(0).locator('article').waitFor();assert.equal(await page.getByRole('alert').count(),0);
    record(name,'a changed input recovers a resumed error image through fresh work');
    assert.deepEqual(errors,[]);
  }finally{for(const r of pending)try{await r.abort();}catch{}await browser.close();}
}
writeFileSync('build/errored/browser-checks.json',JSON.stringify({checks,fullSuiteRun:false},null,2)+'\n');
console.log(`${checks.length} Errored browser publication checks passed`);

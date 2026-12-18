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
const record=(engine,check)=>{checks.push({engine,check});console.log('PASS',engine,check);};
for(const[name,type]of[['chromium',chromium],['firefox',firefox]]){
  const browser=await type.launch({headless:true,executablePath:executable(name,type)});
  const pending=[];
  try{
    const page=await browser.newPage({viewport:{width:1440,height:1000},reducedMotion:'reduce'}),errors=[];
    page.on('pageerror',error=>errors.push(String(error)));
    for(const route of ['/learn/concepts/loading','/reference/loading']){
      assert.equal((await page.goto(origin+route)).status(),200);await page.waitForSelector('#docs-outline [aria-current="location"]');
      await page.locator('.nav-source').click();
      const source=JSON.parse(readFileSync('build/website-source/build/gandr/manifest.json','utf8')).routes.find(r=>r.path===route);
      assert.deepEqual(await page.locator('.source-input pre code').allTextContents(),routeSourceBytes(process.cwd(),source));
    }
    record(name,'Learn and Reference expose the actual Markdown/layout sources and current bounded contract');
    await page.route('**/compiled-async/input/*',route=>{pending.push(route);});
    await page.goto(origin+'/examples/loading');
    assert.equal(await page.locator('#example-code-panel > pre > code').textContent(),readFileSync('examples/async/Loading.gsx','utf8'));
    await page.waitForFunction(()=>globalThis.gooseSolid?.accepted);assert.equal(pending.length,0);
    await page.getByRole('button',{name:'Preview',exact:true}).click();
    const iframe=page.locator('#example-preview-panel iframe');await iframe.waitFor({state:'visible'});
    await iframe.evaluate(node=>new Promise((resolve,reject)=>{let tries=0;const tick=()=>{if(node.contentDocument?.URL.endsWith('/loading-boundaries')&&node.contentDocument.readyState==='complete')resolve();else if(++tries>200)reject(Error('preview not ready'));else setTimeout(tick,10);};tick();}));
    const frame=await(await iframe.elementHandle()).contentFrame();await frame.waitForFunction(()=>globalThis.gooseSolid?.accepted);
    const details=frame.locator('#solid-view > main > section').nth(0),sibling=frame.locator('#solid-view > main > section').nth(1);
    assert.equal(await details.locator('article').count(),0);assert.equal(await sibling.locator('article').count(),1);assert.equal(pending.length,0);
    assert.equal(await frame.evaluate(()=>gooseSolid.metrics.branchWrites.length),0);assert.equal(await frame.evaluate(()=>gooseSolid.metrics.textWrites.length),0);
    const siblingNode=await sibling.locator('article').elementHandle();
    record(name,'completed native SSR resumes with its ready sibling, no client refetch and no DOM rewrites');
    await frame.evaluate(()=>{
      globalThis.loadingEffectChecks=[];const log=console.log;let output='';
      console.log=(...args)=>{
        // Goose print may write text, number and newline as separate chunks.
        output+=args.join('');let end;
        while((end=output.indexOf('\n'))>=0){
          const line=output.slice(0,end);output=output.slice(end+1);
          if(line==='loading-panel=14')loadingEffectChecks.push(document.querySelectorAll('#solid-view > main > section:first-of-type article').length===1&&document.querySelectorAll('#solid-view > main > section:first-of-type [role="status"]').length===0);
        }
        log(...args);
      };
    });
    async function count(n){for(let i=0;i<200&&pending.length<n;i++)await page.waitForTimeout(5);assert.equal(pending.length,n);}
    async function release(routes,status=200){for(const route of routes)await route.fulfill({status,contentType:'text/plain',body:new URL(route.request().url()).pathname.split('/').pop()});}
    await frame.getByRole('button',{name:'Open details',exact:true}).click();await count(2);
    assert.equal(await details.getByRole('status').textContent(),'Loading details…');assert.equal(await details.locator('article').count(),0);
    const generation=await frame.evaluate(()=>gooseSolid.exports.component_generation(2));
    assert.equal(await frame.evaluate(gen=>gooseSolid.exports.event_component(0,gen),generation),0n);
    record(name,'a new child starts both requests immediately and displays fallback without accepting hidden-content events');
    await frame.getByRole('button',{name:'Update shell',exact:true}).click();await frame.waitForFunction(()=>gooseSolid.exports.read(2)===1n);
    await sibling.getByRole('button',{name:'Update this panel',exact:true}).click();await count(4);await release(pending.slice(2,4));
    await frame.waitForFunction(()=>gooseSolid.exports.read(6)===98n);assert.equal(await details.getByRole('status').count(),1);assert(await siblingNode.evaluate(node=>node.isConnected));
    record(name,'shell and unrelated sibling updates publish while another boundary is in first readiness');
    await release(pending.slice(0,1));await page.waitForTimeout(10);assert.equal(await details.getByRole('status').count(),1);
    await release(pending.slice(1,2));await details.locator('article').waitFor();
    assert.equal(await details.getByRole('status').count(),0);assert.equal(await frame.evaluate(()=>gooseSolid.exports.read(4)),14n);
    assert.equal(await frame.evaluate(()=>gooseSolid.exports.component_generation(2)),generation);
    assert.deepEqual(await frame.evaluate(()=>loadingEffectChecks),[true]);
    record(name,'all required results reveal the same child generation and its DOM exists before the first effect');
    const detailsNode=await details.locator('article').elementHandle();let at=pending.length;
    await details.getByRole('button',{name:'Update this panel',exact:true}).click();await count(at+2);
    assert(await detailsNode.evaluate(node=>node.isConnected));assert.equal(await details.getByRole('status').count(),0);assert.equal(await frame.evaluate(()=>gooseSolid.exports.read(3)),0n);
    await release(pending.slice(at));await frame.waitForFunction(()=>gooseSolid.exports.read(3)===1n&&gooseSolid.exports.read(4)===18n);
    assert(await detailsNode.evaluate(node=>node.isConnected));
    record(name,'input-driven refresh retains the exact content DOM and publishes local/result values together');
    at=pending.length;await details.getByRole('button',{name:'Refresh this panel',exact:true}).click();await count(at+2);
    assert.equal(await details.getByRole('status').count(),0);assert(await detailsNode.evaluate(node=>node.isConnected));
    await release(pending.slice(at,at+1),500);await frame.waitForFunction(()=>gooseSolid.exports.status()===3);
    assert.equal(await frame.evaluate(()=>gooseSolid.exports.read(4)),18n);assert.equal(await details.getByRole('status').count(),0);
    at=pending.length;await details.getByRole('button',{name:'Refresh this panel',exact:true}).click();await count(at+2);await release(pending.slice(at));
    await frame.waitForFunction(()=>gooseSolid.exports.status()===2);assert(await detailsNode.evaluate(node=>node.isConnected));
    record(name,'a failed same-input refresh retains ready DOM and explicit retry recovers');
    at=pending.length;await frame.getByRole('button',{name:'Update shared input',exact:true}).click();await count(at+4);
    await release(pending.slice(at,at+2));await page.waitForTimeout(10);assert.equal(await frame.evaluate(()=>gooseSolid.exports.read(1)),3n);
    assert.equal(await details.getByRole('status').count(),0);await release(pending.slice(at+2,at+4));
    await frame.waitForFunction(()=>gooseSolid.exports.read(1)===4n&&gooseSolid.exports.read(4)===22n&&gooseSolid.exports.read(6)===102n);
    assert(await detailsNode.evaluate(node=>node.isConnected));assert(await siblingNode.evaluate(node=>node.isConnected));
    record(name,'shared-input updates execute concurrently and publish both retained boundaries coherently');
    await frame.getByRole('button',{name:'Close details',exact:true}).click();await frame.waitForFunction(()=>document.querySelectorAll('#solid-view > main > section:first-of-type article').length===0);
    at=pending.length;await frame.getByRole('button',{name:'Open details',exact:true}).click();await count(at+2);
    assert.equal(await details.getByRole('status').count(),1);assert((await frame.evaluate(()=>gooseSolid.exports.component_generation(2)))>generation);
    assert.equal(await frame.evaluate(gen=>gooseSolid.exports.event_component(0,gen),generation),0n);
    await frame.getByRole('button',{name:'Close details',exact:true}).click();await frame.waitForFunction(()=>gooseSolid.tasks.pending()===0);
    assert.equal(await details.getByRole('status').count(),0);assert.equal(await details.locator('article').count(),0);assert(await siblingNode.evaluate(node=>node.isConnected));
    at=pending.length;await frame.getByRole('button',{name:'Open details',exact:true}).click();await count(at+2);await release(pending.slice(at));
    await details.locator('article').waitFor();assert.equal(await frame.evaluate(()=>gooseSolid.exports.read(3)),0n);
    await page.getByRole('button',{name:'Code',exact:true}).click();await page.getByRole('button',{name:'Preview',exact:true}).click();
    assert.equal(await frame.evaluate(()=>gooseSolid.exports.read(1)),4n);assert.deepEqual(errors,[]);
    record(name,'remount resets first readiness, pending removal cancels work, stale events reject and Preview retains its owner');
  }finally{
    for(const route of pending)try{await route.abort();}catch{}
    await browser.close();
  }
}
writeFileSync('build/loading/browser-checks.json',JSON.stringify({date:new Date().toISOString(),checks,count:checks.length,fullSuiteRun:false},null,2)+'\n');
console.log(`${checks.length} Loading publication checks passed`);

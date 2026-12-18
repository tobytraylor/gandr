import assert from 'node:assert/strict';
import {existsSync,readFileSync,readdirSync,writeFileSync} from 'node:fs';
import os from 'node:os';
import path from 'node:path';
import {routeSourceBytes} from './route_sources.mjs';
import {chromium,firefox} from 'playwright';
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
  try{
    const page=await browser.newPage({viewport:{width:1440,height:1000},reducedMotion:'reduce'}),errors=[],pending=[];
    page.on('pageerror',error=>errors.push(String(error)));
    const manifest=JSON.parse(readFileSync('build/website-source/build/gandr/manifest.json','utf8'));
    for(const route of ['/','/learn/concepts/loading','/reference/loading']){
      await page.goto(origin+route);await page.locator('.nav-source').click();
      const source=manifest.routes.find(r=>r.path===route);
      assert.deepEqual(await page.locator('.source-input pre code').allTextContents(),routeSourceBytes(process.cwd(),source));
      assert.equal(await page.getByRole('heading',{name:'site.css',exact:true}).count(),1);
    }
    record(name,'index and Markdown/layout Source buttons expose exact associated CSS once');
    for(const route of ['/source','/source/site','/source/docs','/source/components','/source/styles']){
      await page.goto(origin+route);assert.equal(await page.getByRole('heading',{name:'site.css',exact:true}).count(),1);
      assert.equal(await page.locator('.source-input').filter({has:page.getByRole('heading',{name:'site.css',exact:true})}).locator('pre code').textContent(),readFileSync('website/site.css','utf8'));
    }
    assert.equal(await(await page.request.get(origin+'/site.css')).text(),readFileSync('website/site.css','utf8'));
    assert.equal((await page.request.get(origin+'/source/page/unknown')).status(),404);
    record(name,'legacy/shared Source views and served stylesheet match the captured build snapshot');
    await page.route('**/compiled-async/input/*',route=>pending.push(route));
    await page.goto(origin+'/examples/nested-loading');
    assert.equal(await page.locator('#example-code-panel > pre > code').textContent(),readFileSync('examples/async/NestedLoading.gsx','utf8'));
    await page.waitForFunction(()=>globalThis.gooseSolid?.accepted);await page.getByRole('button',{name:'Preview',exact:true}).click();
    const iframe=page.locator('#example-preview-panel iframe');await iframe.waitFor({state:'visible'});
    await iframe.evaluate(node=>new Promise((resolve,reject)=>{let n=0;const tick=()=>{if(node.contentDocument?.URL.endsWith('/nested-loading')&&node.contentDocument.readyState==='complete')resolve();else if(++n>300)reject(Error('preview timeout'));else setTimeout(tick,10);};tick();}));
    const frame=await(await iframe.elementHandle()).contentFrame();await frame.waitForFunction(()=>globalThis.gooseSolid?.accepted);
    assert.equal(pending.length,0);assert.equal(await frame.evaluate(()=>gooseSolid.metrics.branchWrites.length),0);
    record(name,'actual nested example resumes completed native SSR without refetch or DOM rewrites');
    await frame.evaluate(()=>{
      globalThis.nestedEffectChecks=[];let output='';const original=console.log;
      console.log=(...args)=>{output+=args.join('');let at;while((at=output.indexOf('\n'))>=0){const line=output.slice(0,at);output=output.slice(at+1);if(/^(inner|outer)-ready=/.test(line))nestedEffectChecks.push({line,outer:!!document.querySelector('#solid-view section'),inner:!!document.querySelector('#solid-view article')});}original(...args);};
    });
    async function count(n){for(let i=0;i<300&&pending.length<n;i++)await page.waitForTimeout(5);assert.equal(pending.length,n);}
    async function release(routes){for(const route of routes)await route.fulfill({status:200,contentType:'text/plain',body:new URL(route.request().url()).pathname.split('/').pop()});}
    const outer=frame.locator('#solid-view section'),inner=frame.locator('#solid-view article');
    await frame.getByRole('button',{name:'Open nested content',exact:true}).click();await count(4);
    assert.equal(await frame.getByRole('status').textContent(),'Waiting for outer…');assert.equal(await outer.count(),0);
    assert.equal(await frame.evaluate(()=>gooseSolid.exports.event_component(0,gooseSolid.exports.component_generation(3))),0n);
    record(name,'opening starts outer and inner requests together while only outer fallback exists');
    await release(pending.slice(0,2));await outer.waitFor();
    assert.equal(await frame.getByRole('status').textContent(),'Waiting for inner…');assert.equal(await inner.count(),0);
    assert.deepEqual(await frame.evaluate(()=>nestedEffectChecks),[{line:'outer-ready=14',outer:true,inner:false}]);
    record(name,'outer-first completion reveals outer DOM and inner fallback before the outer effect');
    const outerNode=await outer.elementHandle();await release(pending.slice(2,4));await inner.waitFor();
    assert(await outerNode.evaluate(n=>n.isConnected));
    assert.deepEqual(await frame.evaluate(()=>nestedEffectChecks),[{line:'outer-ready=14',outer:true,inner:false},{line:'inner-ready=54',outer:true,inner:true}]);
    record(name,'inner completion replaces only its own fallback and runs its effect after DOM placement');
    const innerNode=await inner.elementHandle();let at=pending.length;
    await frame.getByRole('button',{name:'Update shared input',exact:true}).click();await count(at+4);
    assert.equal(await frame.getByRole('status').count(),0);await release(pending.slice(at+2,at+4));await page.waitForTimeout(20);
    assert.equal(await frame.evaluate(()=>gooseSolid.exports.read(1)),3n);await release(pending.slice(at,at+2));await frame.waitForFunction(()=>gooseSolid.exports.read(1)===4n&&gooseSolid.exports.read(3)===18n&&gooseSolid.exports.read(5)===58n);
    assert(await outerNode.evaluate(n=>n.isConnected));assert(await innerNode.evaluate(n=>n.isConnected));
    record(name,'shared refresh retains exact nested DOM and atomically publishes related values');
    await frame.getByRole('button',{name:'Close nested content',exact:true}).click();await outer.waitFor({state:'detached'});
    await frame.evaluate(()=>{nestedEffectChecks=[];gooseSolid.metrics.branchWrites.length=0;});at=pending.length;
    await frame.getByRole('button',{name:'Open nested content',exact:true}).click();await count(at+4);
    const before=await frame.evaluate(()=>gooseSolid.metrics.branchWrites.length);await release(pending.slice(at+2,at+4));
    await frame.waitForFunction(()=>gooseSolid.exports.read(5)===58n);
    assert.equal(await outer.count(),0);assert.equal(await frame.getByRole('status').textContent(),'Waiting for outer…');
    assert.equal(await frame.evaluate(()=>gooseSolid.metrics.branchWrites.length),before);assert.deepEqual(await frame.evaluate(()=>nestedEffectChecks),[]);
    record(name,'inner-first completion behind outer fallback causes no DOM operation or visible effect');
    await release(pending.slice(at,at+2));await inner.waitFor();assert.equal(await frame.getByRole('status').count(),0);
    const placements=await frame.evaluate(()=>gooseSolid.metrics.branchWrites.filter(w=>w.kind==='place').map(w=>w.id));
    assert.deepEqual(placements,['0','1']);
    assert.deepEqual(await frame.evaluate(()=>nestedEffectChecks),[{line:'outer-ready=18',outer:true,inner:true},{line:'inner-ready=58',outer:true,inner:true}]);
    record(name,'outer reveal includes completed inner content once without a second inner placement');
    await frame.getByRole('button',{name:'Close nested content',exact:true}).click();await outer.waitFor({state:'detached'});at=pending.length;
    await frame.getByRole('button',{name:'Open nested content',exact:true}).click();await count(at+4);
    const generation=await frame.evaluate(()=>gooseSolid.exports.component_generation(3));await frame.getByRole('button',{name:'Close nested content',exact:true}).click();await frame.waitForFunction(()=>gooseSolid.tasks.pending()===0);
    assert.equal(await frame.getByRole('status').count(),0);at=pending.length;await frame.getByRole('button',{name:'Open nested content',exact:true}).click();await count(at+4);
    assert((await frame.evaluate(()=>gooseSolid.exports.component_generation(3)))>generation);
    assert.equal(await frame.evaluate(g=>gooseSolid.exports.event_component(0,g),generation),0n);await release(pending.slice(at));await inner.waitFor();
    assert.deepEqual(errors,[]);record(name,'ancestor removal cancels both scopes and remount rejects old-generation events');
    await page.getByRole('button',{name:'Code',exact:true}).click();await page.getByRole('button',{name:'Preview',exact:true}).click();assert.equal(await frame.evaluate(()=>gooseSolid.exports.read(1)),4n);
  }finally{await browser.close();}
}
writeFileSync('build/nested_loading/browser-checks.json',JSON.stringify({checks,count:checks.length,fullSuiteRun:false},null,2)+'\n');
console.log(checks.length,'nested/CSS browser publication checks passed');

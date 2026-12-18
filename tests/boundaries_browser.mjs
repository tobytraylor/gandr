import assert from 'node:assert/strict';
import {readFileSync,writeFileSync,existsSync,readdirSync} from 'node:fs';
import {fileURLToPath} from 'node:url';
import os from 'node:os';import path from 'node:path';import {createHash} from 'node:crypto';
import {chromium,firefox} from 'playwright';
import {profilePlan,writeProfileEvidence} from './profile_evidence.mjs';
import {profiles,verifyBoundary} from './boundaries.mjs';
const root=fileURLToPath(new URL('../',import.meta.url)),origin='http://127.0.0.1:'+JSON.parse(readFileSync(root+'/config/ports.json')).development.reactor;
function executable(name,type){if(existsSync(type.executablePath()))return type.executablePath();const cache=path.join(os.homedir(),'.cache/ms-playwright');for(const d of readdirSync(cache).filter(x=>x.startsWith(name==='chromium'?'chromium_headless_shell-':'firefox-')).sort((a,b)=>b.localeCompare(a,undefined,{numeric:true}))){const f=path.join(cache,d,name==='chromium'?'chrome-headless-shell-linux64/chrome-headless-shell':'firefox/firefox');if(existsSync(f))return f;}}
const reports=[];
for(const slug of profiles){
 const captured=profilePlan(root,slug),passed=(await verifyBoundary(root,slug,captured.plan.namespace)).checks,observations=[];
 for(const [engine,type]of [['chromium',chromium],['firefox',firefox]]){
  const browser=await type.launch({headless:true,executablePath:executable(engine,type)});
  try{
   const page=await browser.newPage({viewport:{width:1280,height:1000},reducedMotion:'reduce'}),errors=[],pending=[];page.on('pageerror',e=>errors.push(String(e)));
   const wasm=await page.request.get(origin+'/'+slug+'.wasm');assert.equal(wasm.status(),200);assert.equal(createHash('sha256').update(await wasm.body()).digest('hex'),createHash('sha256').update(readFileSync(root+'/'+captured.plan.publicWasm)).digest('hex'));
   assert.equal((await page.goto(origin+'/'+slug)).status(),200);await page.waitForFunction(()=>globalThis.gooseSolid?.accepted);assert.equal(await page.evaluate(()=>gooseSolid.tasks.trace.length),0);assert.equal(await page.evaluate(()=>gooseSolid.metrics.branchWrites.length),0);
   await page.evaluate(()=>{const fixed=performance.now();Object.defineProperty(performance,'now',{configurable:true,value:()=>fixed});});await page.route('**/compiled-async/input/*',r=>{pending.push(r);});
   const count=async n=>{for(let i=0;i<400&&pending.length<n;i++)await new Promise(r=>setTimeout(r,5));assert.equal(pending.length,n);};
   const release=async(routes,status=200)=>{const before=await page.evaluate(()=>gooseSolid.tasks.trace.filter(t=>t.accepted===true).length);await Promise.all(routes.map(r=>r.fulfill({status,body:status===200?new URL(r.request().url()).pathname.split('/').pop():'private transport diagnostic'})));await page.waitForFunction(n=>gooseSolid.tasks.trace.filter(t=>t.accepted===true).length>=n,before+routes.length);};
   if(slug==='boundary-children'){
    assert.equal(await page.locator('article').count(),2);await page.getByRole('button',{name:'Update both panels',exact:true}).click();await count(4);assert.equal(await page.getByRole('status').count(),0);
    await release(pending.slice(2));assert.match(await page.locator('article').nth(1).textContent(),/54/);await release(pending.slice(0,2));assert.match(await page.locator('article').first().textContent(),/18/);assert.match(await page.locator('article').nth(1).textContent(),/58/);
    observations.push(engine+': direct boundary wrappers resume and retain coherent refresh');
   }else{
    const isReveal=slug==='reveal-errored';const button=isReveal?'Fail first panel':'Fail guarded panel';
    const sibling=await page.locator('article').last().elementHandle();await page.getByRole('button',{name:button,exact:true}).click();await count(2);await release(pending.slice(0,1),500);await page.getByRole('alert').waitFor();assert(!String(await page.getByRole('alert').textContent()).includes('private transport diagnostic'));assert.equal(await page.getByRole('status').count(),0);assert(await sibling.evaluate(n=>n.isConnected));
    let at=pending.length;await page.getByRole('button',{name:'Try again',exact:true}).click();await count(at+2);assert.equal(await page.getByRole('alert').count(),1);await release(pending.slice(at));await page.getByRole('alert').waitFor({state:'detached'});assert.equal(await page.locator('article').count(),2);assert(await sibling.evaluate(n=>n.isConnected));
    at=pending.length;await page.getByRole('button',{name:'Use working input',exact:true}).click();await count(at+2);await release(pending.slice(at));
    at=pending.length;await page.getByRole('button',{name:button,exact:true}).click();await count(at+2);await release(pending.slice(at,at+1),500);await page.getByRole('alert').waitFor();
    at=pending.length;await page.getByRole('button',{name:'Use working input',exact:true}).click();await count(at+2);await release(pending.slice(at));await page.getByRole('alert').waitFor({state:'detached'});assert.equal(await page.getByRole('status').count(),0);
    observations.push(engine+': handled failure/retry/source repair materialize one correct range and retain sibling DOM');
   }
   assert.deepEqual(errors,[]);await page.unroute('**/compiled-async/input/*');
   if(slug!=='boundary-children'){
    assert.equal((await page.goto(origin+'/'+slug+'/error')).status(),200);await page.waitForFunction(()=>globalThis.gooseSolid?.accepted);assert.equal(await page.getByRole('alert').count(),1);assert.equal(await page.evaluate(()=>gooseSolid.tasks.trace.length),0);observations.push(engine+': actual completed-error native response resumes without I/O');
   }
   if(!process.argv.includes('--runtime-only')){
    assert.equal((await page.goto(origin+'/examples/'+slug)).status(),200);assert.equal(await page.locator('#example-code-panel > pre > code').textContent(),readFileSync(root+'/'+captured.plan.entry,'utf8'));await page.waitForFunction(()=>globalThis.gooseSolid?.accepted);await page.getByRole('button',{name:'Preview',exact:true}).click();const iframe=page.locator('#example-preview-panel iframe');await iframe.waitFor({state:'visible'});await iframe.evaluate(n=>new Promise((resolve,reject)=>{let tries=0;const tick=()=>{if(n.contentDocument?.URL.endsWith('/'+n.getAttribute('src').split('/').pop())&&n.contentDocument.readyState==='complete')resolve();else if(++tries>500)reject(Error('preview not ready'));else setTimeout(tick,10);};tick();}));const frame=await(await iframe.elementHandle()).contentFrame();await frame.waitForFunction(()=>globalThis.gooseSolid?.accepted);assert.equal(await frame.locator('article').count(),2);observations.push(engine+': canonical Source and actual Preview match');
   }
   assert.deepEqual(errors,[]);passed.push(engine+'-boundary-controls');
  }finally{await browser.close();}
 }
 passed.push('served-model-match');
 if(!process.argv.includes('--runtime-only'))writeProfileEvidence(root,captured,passed,[`${captured.plan.out}/conformance`,`${captured.plan.out}/conformance.wasm`,`${captured.plan.out}/conformance-asan`,`${captured.plan.out}/ready.bin`,`${captured.plan.out}/native-output.txt`,...slug==='boundary-children'?[]:[`${captured.plan.out}/error.bin`]]);
 reports.push({slug,passed,observations});console.log('PASS',slug,passed.join(', '));
}
writeFileSync(root+'/build/boundary-browser-checks.json',JSON.stringify({reports,fullSuiteRun:false},null,2)+'\n');

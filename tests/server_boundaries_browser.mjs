import assert from 'node:assert/strict';
import {readFileSync,writeFileSync,existsSync,readdirSync} from 'node:fs';
import {createHash} from 'node:crypto';
import {execFileSync} from 'node:child_process';
import {verifyDashboardStandalone} from './dashboard_standalone.mjs';
import {fileURLToPath} from 'node:url';
import path from 'node:path';import os from 'node:os';
import {chromium,firefox} from 'playwright';
import {verifyServerBoundary} from './server_boundaries.mjs';
import {profilePlan,writeProfileEvidence} from './profile_evidence.mjs';
const root=fileURLToPath(new URL('../',import.meta.url));const origin='http://127.0.0.1:'+JSON.parse(readFileSync(root+'config/ports.json')).development.reactor;
function executable(name,type){if(existsSync(type.executablePath()))return type.executablePath();const cache=path.join(os.homedir(),'.cache/ms-playwright');for(const d of readdirSync(cache).filter(x=>x.startsWith(name==='chromium'?'chromium_headless_shell-':'firefox-')).sort((a,b)=>b.localeCompare(a,undefined,{numeric:true}))){const f=path.join(cache,d,name==='chromium'?'chrome-headless-shell-linux64/chrome-headless-shell':'firefox/firefox');if(existsSync(f))return f;}}
const reports=[];
for(const slug of ['server-loading','server-errored','server-reveal','dashboard']){
 const dashboard=slug==='dashboard';const folder=dashboard?'build/apps/dashboard':'build/'+slug;const url=dashboard?'/apps/dashboard/':'/'+slug;const namespace=dashboard?'dashboard_model':slug.replaceAll('-','_');
 const captured=process.argv.includes('--runtime-only')?null:profilePlan(root,slug);const checks=(await verifyServerBoundary(slug,folder)).checks;const observations=[];
 const tasks=readFileSync(root+folder+'/'+namespace+'_browser_tasks.goose','utf8');assert(!tasks.includes('privateAdjustment')&&!tasks.includes('GANDR_PRIVATE_DASHBOARD_BACKEND_b133'));assert(!tasks.includes(namespace+'_support'));assert(!WebAssembly.Module.imports(new WebAssembly.Module(readFileSync(root+(dashboard?'build/public/apps/dashboard/app.wasm':'build/public/'+slug+'.wasm')))).some(i=>i.module.includes('support')));checks.push('private-native-browser-separation');
 const registry=JSON.parse(readFileSync(root+folder+'/server-functions.json'));const endpoints=registry.functions;assert.equal(registry.format,5);const endpoint=endpoints.find(f=>f.name==='readValue').url;const lookupEndpoint=endpoints.find(f=>f.name==='metricByName').url;
 const headers={'Content-Type':'application/octet-stream','X-GSX-RPC':'1'};
 assert.equal((await fetch(origin+endpoint)).status,405);
 for(const body of ['','01','true','1\n2','9223372036854775808'])assert.equal((await fetch(origin+endpoint,{method:'POST',headers,body})).status,400);
 assert.equal((await fetch(origin+endpoint,{method:'POST',headers:{...headers,Origin:'https://foreign.example'},body:'GSXA1\n3\n'})).status,403);
 const success=await fetch(origin+endpoint,{method:'POST',headers,body:'GSXA1\n9\n'});assert.equal(success.status,200);assert.equal(await success.text(),'26');
 const failure=await fetch(origin+endpoint,{method:'POST',headers,body:'GSXA1\n-1\n'});assert.equal(failure.status,502);assert.equal(await failure.text(),'server function failed');observations.push('HTTP: strict codecs/origin/method and generic safe backend failure preserve the existing RPC contract');
 const textBody=value=>'GSXA1\n'+Buffer.byteLength(value,'utf8')+':'+value+'\n';
 for(const [value,expected]of [['revenue','20'],['orders','30'],['','0'],['🪿'.repeat(64),'0']]){const response=await fetch(origin+lookupEndpoint,{method:'POST',headers,body:textBody(value)});assert.equal(response.status,200);assert.equal(await response.text(),expected);}
 for(const body of ['GSXA1\n07:revenue\n','GSXA1\n7:revenue','GSXA1\n7:revenue\nextra',textBody('x'.repeat(257)),Buffer.concat([Buffer.from('GSXA1\n1:'),Buffer.from([255]),Buffer.from('\n')])])assert.equal((await fetch(origin+lookupEndpoint,{method:'POST',headers,body})).status,400);
 assert.equal((await fetch(origin+lookupEndpoint,{method:'POST',headers,body:textBody('x'.repeat(400))})).status,413);checks.push('owned-string-rpc');observations.push('HTTP: framed Unicode/empty arguments and strict invalid/oversize rejection');
 const m=JSON.parse(readFileSync(root+folder+'/manifest.json'));const reset=m.events.find(e=>e.instructions.some(i=>i.kind==='reset-error'));
 for(const [name,type]of [['chromium',chromium],['firefox',firefox]]){
  const browser=await type.launch({headless:true,executablePath:executable(name,type)});
  try{
   const page=await browser.newPage({viewport:{width:1280,height:1000}}),errors=[],pending=[],requests=[];page.on('pageerror',e=>errors.push(String(e)));page.on('request',r=>{if(r.url().includes('/_gsx/rpc/'))requests.push(r);});
   assert.equal((await page.goto(origin+url)).status(),200);await page.waitForFunction(()=>globalThis.gooseSolid?.accepted);assert.equal(requests.length,0);assert.equal(await page.evaluate(()=>gooseSolid.tasks.trace.length),0);assert.equal(await page.evaluate(()=>gooseSolid.metrics.branchWrites.length),0);
   const wasmUrl=await page.locator('#solid-state').getAttribute('data-wasm');const served=await page.request.get(origin+wasmUrl);assert.equal(served.status(),200);assert.equal(createHash('sha256').update(await served.body()).digest('hex'),createHash('sha256').update(readFileSync(root+(dashboard?'build/public/apps/dashboard/app.wasm':'build/public/'+slug+'.wasm'))).digest('hex'));
   await page.evaluate(()=>{const now=performance.now();Object.defineProperty(performance,'now',{configurable:true,value:()=>now});});await page.route('**/_gsx/rpc/**',r=>pending.push(r));
   const count=async n=>{for(let i=0;i<600&&pending.length<n;i++)await new Promise(r=>setTimeout(r,5));assert.equal(pending.length,n);};
   const release=async routes=>{const before=await page.evaluate(()=>gooseSolid.tasks.trace.filter(t=>t.accepted===true).length);await Promise.all(routes.map(async r=>{assert.equal(r.request().method(),'POST');assert.match(r.request().postData(),/^GSXA1\n/);const response=await r.fetch();assert(!String(await response.text()).includes('private demo backend detail'));await r.fulfill({response});}));await page.waitForFunction(n=>gooseSolid.tasks.trace.filter(t=>t.accepted===true).length>=n,before+routes.length);};
   const refresh=dashboard?'Refresh revenue':'Refresh panel';
   if(slug!=='server-reveal'){
    await page.getByRole('button',{name:dashboard?'Adjust locally':'Update local',exact:true}).first().click();
    const old=await page.locator('article').first().elementHandle();await page.getByRole('button',{name:refresh,exact:true}).first().click();await count(2);assert.equal(await page.getByRole('status').count(),0);await release(pending.slice(0,1));assert(await old.evaluate(n=>n.isConnected));await release(pending.slice(1,2));assert.match(await page.locator('article').first().textContent(),dashboard?/Local adjustments: 1/:/Local: 1/);
    observations.push(name+': concurrent same-input real RPC refresh retains local state and existing DOM');
   }
   if(slug!=='server-loading'){
    const peer=await page.locator('article').last().elementHandle();let at=pending.length;await page.getByRole('button',{name:dashboard?'Fail revenue':slug==='server-reveal'?'Fail first panel':'Fail guarded panel',exact:true}).click();await count(at+2);await release(pending.slice(at,at+1));await page.getByRole('alert').waitFor();assert(await peer.evaluate(n=>n.isConnected));assert.equal(await page.getByRole('status').count(),0);assert(!String(await page.getByRole('alert').textContent()).includes('private demo backend detail'));
    const generation=await page.evaluate(i=>gooseSolid.exports.component_generation(i),reset.instance);
    at=pending.length;await page.getByRole('button',{name:'Try again',exact:true}).click();await count(at+2);await page.getByRole('button',{name:'Try again',exact:true}).click();assert.equal(pending.length,at+2);await release(pending.slice(at,at+1));await page.waitForFunction(({id,generation})=>gooseSolid.exports.component_generation(id)>generation,{id:reset.instance,generation});assert.equal(await page.evaluate(({id,generation})=>gooseSolid.exports.event_component(id,generation),{id:reset.id,generation}),0n);
    at=pending.length;await page.getByRole('button',{name:dashboard?'Restore revenue':'Use working input',exact:true}).click();await count(at+2);await release(pending.slice(at));await page.getByRole('alert').waitFor({state:'detached'});assert(await peer.evaluate(n=>n.isConnected));
    observations.push(name+': real backend failure projects safe output, retry renews authority and source repair retains sibling DOM');
   }
   const at=pending.length;await page.getByRole('button',{name:dashboard?'Update other panels':'Update sibling',exact:true}).click();await count(at+(dashboard?6:2));await release(pending.slice(at));observations.push(name+': independent server work is dispatched concurrently');
   if(dashboard){
    const input=page.getByRole('searchbox',{name:'Metric name',exact:true});const peer=await page.locator('article').first().elementHandle();
    let at=pending.length;await input.fill('orders');await count(at+1);assert.match(pending[at].request().postData(),/6:orders\n$/);await release(pending.slice(at));await page.waitForFunction(()=>gooseSolid.exports.read(8)===30n);assert(await peer.evaluate(n=>n.isConnected));
    at=pending.length;await input.fill('visitors');await count(at+1);await input.fill('inventory');await count(at+2);await release(pending.slice(at+1));await page.waitForFunction(()=>gooseSolid.exports.read(8)===50n);try{await pending[at].abort();}catch{}assert.equal(await page.evaluate(()=>gooseSolid.exports.read(8)),50n);
    await input.evaluate(n=>n.setSelectionRange(2,4));at=pending.length;await input.dispatchEvent('input');await page.waitForTimeout(20);assert.equal(pending.length,at);assert.deepEqual(await input.evaluate(n=>[n.selectionStart,n.selectionEnd]),[2,4]);
    await input.fill('🪿'.repeat(64));await count(at+1);await release(pending.slice(at));await page.waitForFunction(()=>gooseSolid.exports.read(8)===0n);at=pending.length;await input.fill('x'.repeat(257));await page.waitForTimeout(20);assert.equal(pending.length,at);assert.equal(await page.evaluate(()=>gooseSolid.metrics.rejectedInputs),1);
    await page.getByRole('button',{name:'Clear lookup',exact:true}).click();await count(at+1);await release(pending.slice(at));await page.waitForFunction(()=>document.querySelector('input[type=search]').value==='');assert.equal(await page.evaluate(()=>gooseSolid.exports.read(8)),0n);observations.push(name+': actual editable lookup uses owned Unicode RPC, supersedes stale queries, preserves selection and rejects overflow');
   }
   await page.unroute('**/_gsx/rpc/**');const beforeCancel=await(await page.request.get(origin+'/stats')).json();
   await page.getByRole('button',{name:dashboard?'Update other panels':'Update sibling',exact:true}).click();await page.waitForFunction(()=>gooseSolid.tasks.pending()>0);
   let active=false;for(let i=0;i<30;i++){const stats=await(await page.request.get(origin+'/stats')).json();if(stats.active_ops>0){active=true;break;}}assert(active,'real native backend work must be active before disposal');
   await page.evaluate(()=>gooseSolid.dispose());assert.equal(await page.evaluate(()=>gooseSolid.tasks.pending()),0);let cancelled=false;for(let i=0;i<100;i++){const stats=await(await page.request.get(origin+'/stats')).json();if(stats.cancelled_ops>beforeCancel.cancelled_ops){cancelled=true;break;}await new Promise(r=>setTimeout(r,5));}assert(cancelled,'browser abort must cancel actual native backend work');observations.push(name+': disposal aborts real RPC and cancels native backend work');
   if(slug!=='server-loading'){const before=requests.length;assert.equal((await page.goto(origin+(dashboard?'/apps/dashboard/error':url+'/error'))).status(),200);await page.waitForFunction(()=>globalThis.gooseSolid?.accepted);assert.equal(await page.getByRole('alert').count(),1);assert.equal(requests.length,before);assert.equal(await page.evaluate(()=>gooseSolid.tasks.trace.length),0);observations.push(name+': completed safe-error native SSR resumes without RPC');}
   if(!process.argv.includes('--runtime-only')){
    const sourcePath=dashboard?'/samples/dashboard':'/examples/'+slug;await page.goto(origin+sourcePath);await page.waitForFunction(()=>globalThis.gooseSolid?.accepted);
    if(dashboard){
     const config=JSON.parse(readFileSync(root+'examples/apps/dashboard/app.json'));const tabs=page.getByRole('group',{name:'Project source files'});assert.equal(await tabs.getByRole('button').count(),config.exampleFiles.length);
     for(const [i,file]of config.exampleFiles.entries()){await tabs.getByRole('button',{name:file,exact:true}).click();const panel=page.locator('#example-file-panel-'+i);await panel.waitFor({state:'visible'});assert.equal(await panel.locator('pre code').textContent(),readFileSync(root+'examples/apps/dashboard/'+file,'utf8'));}
     const zip=await page.request.get(origin+'/downloads/samples/dashboard-source.zip');assert.equal(zip.status(),200);assert.deepEqual(await zip.body(),readFileSync(root+'build/dashboard-downloads/dashboard-source.zip'));
     execFileSync('python3',['-c','from pathlib import Path; import json,zipfile; app=Path("examples/apps/dashboard"); files=json.loads((app/"app.json").read_text())["exampleFiles"]; z=zipfile.ZipFile("build/dashboard-downloads/dashboard-source.zip"); assert all(z.read("examples/apps/dashboard/"+p)==(app/p).read_bytes() for p in files)'],{cwd:root});observations.push(name+': all project tabs and exact downloadable source match the actual built files');
     observations.push(name+': '+await verifyDashboardStandalone(browser,root));
    }else{assert.equal(await page.locator('#example-code-panel > pre > code').textContent(),readFileSync(root+captured.plan.entry,'utf8'));}
    await page.getByRole('button',{name:'Preview',exact:true}).click();const iframe=page.locator('#example-preview-panel iframe');await iframe.waitFor({state:'visible'});const handle=await iframe.elementHandle();let frame;for(let i=0;i<300;i++){frame=await handle.contentFrame();if(frame&&await frame.evaluate(()=>globalThis.gooseSolid?.accepted===true))break;await new Promise(r=>setTimeout(r,10));}assert(await frame.evaluate(()=>globalThis.gooseSolid?.accepted===true));assert.equal(await frame.locator('article').count(),dashboard?5:2);observations.push(name+': source explorer embeds the actual resumed application');
   }
   assert.deepEqual(errors,[]);
   checks.push(name+'-server-boundaries');
  }finally{await browser.close();}
 }
 checks.push('served-model-match');if(dashboard&&!process.argv.includes('--runtime-only'))checks.push('standalone-native-app','project-source-download');
 if(!process.argv.includes('--runtime-only')){
  const extras=[...['_tasks.goose','_owner.goose','_browser.goose','_browser_tasks.goose','_browser_owner.goose','_rpc.goose'].map(s=>folder+'/'+namespace+s),folder+'/server-functions.json',...['native','browser'].flatMap(t=>['conformance','conformance.wasm','conformance-asan','native-output.txt','ready.bin',...(slug==='server-loading'?[]:['error.bin'])].map(f=>folder+'/probe-'+t+'/'+f))];
  if(dashboard)extras.push(folder+'/dashboard','build/dashboard-downloads/dashboard-source.zip','build/dashboard-downloads/manifest.json');writeProfileEvidence(root,captured,checks,extras);
 }
 reports.push({slug,checks,observations});console.log('PASS',slug,observations.length,'browser observations');
}
writeFileSync(root+'build/server-boundary-browser-checks.json',JSON.stringify({reports,fullSuiteRun:false},null,2)+'\n');

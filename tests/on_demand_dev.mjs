// Focused real-coordinator/browser proof; owns only reserved port 5590.
import assert from 'node:assert/strict';
import {spawn,execFileSync} from 'node:child_process';
import {readFileSync as read,writeFileSync as write,mkdirSync,existsSync,readdirSync,renameSync,rmSync,statSync} from 'node:fs';
import path from 'node:path';
import os from 'node:os';
import {createHash} from 'node:crypto';
import {chromium} from 'playwright';
const repo=process.cwd(),out=process.env.GANDR_DEMAND_TEST_OUTPUT||path.join(repo,'build/on-demand-dev/proof'),project=path.join(out,'project'),origin='http://127.0.0.1:5590';
const launcher=process.env.GANDR_DEMAND_TEST_LAUNCHER||path.join(repo,'scripts/gandr');
const pause=ms=>new Promise(r=>setTimeout(r,ms));
try{await fetch(origin+'/health');throw Error('5590 is occupied');}catch(e){if(!String(e).includes('fetch failed'))throw e;}
rmSync(out,{recursive:true,force:true});mkdirSync(path.join(project,'routes'),{recursive:true});
write(path.join(project,'build.goose'),'import std;import os;fn main(){assert(write_file_atomic("build/gandr/build-selection","profile=filesystem-site\\nroutes=routes\\nshared=website/components.gsx\\ninputs=compiler-inputs.json\\n"));}\n');
mkdirSync(path.join(project,'website'),{recursive:true});
write(path.join(project,'website/components.gsx'),'fn Shared(){return <span>Shared text</span>;}\n');
write(path.join(project,'app.css'),'body { color: rgb(10,20,30); }\n');
const home=title=>`fn Page(){signal count=0;return <main><h1>${title}</h1><Shared/><strong>{count}</strong><button onClick={()=>count++}>Increment</button><a href="/other/?mode=preview#top">Open other</a></main>;}\n`;
const source=path.join(project,'routes/index.gsx'),other=path.join(project,'routes/other.gsx'),spare=path.join(project,'routes/spare.gsx');
write(source,home('First export'));write(other,'fn Page(){return <main><h1>Other ready</h1><Shared/></main>;}\n');write(spare,'fn Page(){return <h1>{notDefined}</h1>;}\n');
const generationFile=path.join(project,'source-generation'), compilerInputs=path.join(project,'compiler-inputs.json');
const writePlan=generation=>write(compilerInputs,JSON.stringify({format:1,generation,generationFile:'source-generation'}));
writePlan('first');write(generationFile,'first\n');
const ccDir=path.join(out,'cc');
mkdirSync(ccDir);
const cc=path.join(ccDir,'gcc');
write(cc,`#!/bin/sh
if [ "$GANDR_COORDINATED" = 1 ] && [ ! -e "$GANDR_TEST_DISCOVERY_GATE/entered" ]; then
  touch "$GANDR_TEST_DISCOVERY_GATE/entered"
  while [ ! -e "$GANDR_TEST_DISCOVERY_GATE/release" ]; do sleep 0.02; done
fi
exec "$GANDR_TEST_DISCOVERY_CC" "$@"
`,{mode:0o755});
const nativeCC=process.env.GOOSE_CC||execFileSync('sh',['-c','command -v gcc || command -v cc'],{encoding:'utf8'}).trim();
let log='',browser,passed=false;const child=spawn(launcher,['dev','--watch',project],{cwd:repo,env:{...process.env,GANDR_DEV_PORT:'5590',GOOSE_CC:'',PATH:ccDir+path.delimiter+process.env.PATH,GANDR_TEST_DISCOVERY_GATE:out,GANDR_TEST_DISCOVERY_CC:nativeCC},detached:true,stdio:['ignore','pipe','pipe']});
for(const stream of [child.stdout,child.stderr])stream.on('data',b=>{log+=b;write(path.join(out,'watch.log'),log);});
async function until(fn,label){for(let i=0;i<1500;i++){if(await fn())return;if(child.exitCode!==null)break;await pause(100);}throw Error(label+'\n'+log);}
const generated=path.join(project,'build/gandr'),json=p=>JSON.parse(read(p,'utf8'));
const plan=()=>json(path.join(generated,'plan.json')),moduleFor=route=>plan().routes.find(r=>r.path===route).module;
const receipt=route=>json(path.join(generated,'development/status',moduleFor(route)+'.json'));
const native=route=>json(path.join(generated,moduleFor(route),'native-module.json')),inputs=()=>json(path.join(generated,'development/inputs.json'));
const checks=[];
try{
 await until(()=>existsSync(path.join(out,'entered')),'first discovery reached native compilation');
 write(generationFile,'pending\n');write(source,home('Home ready'));writePlan('second');
 write(path.join(out,'release'),'');
 await until(()=>log.includes('source export changed during startup; retrying discovery'),'discovery notices replacement export');
 write(generationFile,'second\n');
 await until(async()=>{try{return(await fetch(origin+'/health')).ok;}catch{return false;}},'host readiness');
 checks.push('cold discovery waits for the replacement export and starts without publishing the superseded plan');
 const revision=read(path.join(generated,'development/current'),'utf8');assert.equal(json(path.join(generated,'development/snapshots',revision+'.json')).format,3);
 assert.equal(plan().routes.length,3);assert(plan().routes.every(r=>!existsSync(path.join(generated,r.module,'manifest.json'))));checks.push('cold startup compiles no routes, including invalid unopened page');
 const cold=await (await fetch(origin+'/')).text();
 assert.match(cold,/<html[^>]*class="gandr-dev-cold"/);assert.match(cold,/background: #121318/);assert.match(cold,/class="gandr-dev-spinner"/);
 checks.push('cold navigation starts with dark, inline loading styles');
 let executablePath=chromium.executablePath();if(!existsSync(executablePath))executablePath=readdirSync(path.join(os.homedir(),'.cache/ms-playwright')).filter(n=>n.startsWith('chromium_headless_shell-')).sort().reverse().map(n=>path.join(os.homedir(),'.cache/ms-playwright',n,'chrome-headless-shell-linux64/chrome-headless-shell')).find(existsSync);
 browser=await chromium.launch({headless:true,executablePath});const page=await browser.newPage(),errors=[];page.on('pageerror',e=>errors.push(String(e)));
 const routeChecks=[];let notificationWait;
 page.on('request',request=>{
   const url=new URL(request.url());
   if(url.pathname==='/__gandr_dev/route/')routeChecks.push(performance.now());
   if(/^\/__gandr_dev\/change\/[1-9][0-9]*\/$/.test(url.pathname))notificationWait=request;
 });
 const second=await browser.newPage();await Promise.all([page.goto(origin+'/'),second.goto(origin+'/')]);await page.getByRole('heading',{name:'Home ready',exact:true}).waitFor({timeout:60000});
 await second.getByRole('heading',{name:'Home ready',exact:true}).waitFor({timeout:60000});await second.close();
 assert.equal((log.match(/Gandr watch: requested \/\n/g)||[]).length,1);
 await page.getByRole('button',{name:'Increment'}).click();await page.locator('strong').getByText('1',{exact:true}).waitFor();
 const wasmHash=native('/').wasm, wasmFile=path.join(generated,'native-assets',wasmHash+'.wasm'), wasmUrl=origin+'/_pages/'+wasmHash+'.wasm';
 const wasmBytes=read(wasmFile);
 const wasmResponse=await fetch(wasmUrl);
 assert.equal(wasmResponse.status,200);assert.deepEqual(Buffer.from(await wasmResponse.arrayBuffer()),wasmBytes);
 try {
   write(wasmFile,Buffer.from('different bytes'));
   assert.equal((await fetch(wasmUrl)).status,404);
 } finally {
   write(wasmFile,wasmBytes);
 }
 assert.deepEqual(Buffer.from(await (await fetch(wasmUrl)).arrayBuffer()),wasmBytes);
 checks.push('watched Wasm replies match the artifact and reject a mismatched content hash');
 const library=native('/').library;
 renameSync(library,library+'.saved');
 try {
   write(library,'different library bytes');
   assert.equal((await fetch(origin+'/')).status,500);
 } finally {
   renameSync(library+'.saved',library);
 }
 assert.equal((await fetch(origin+'/')).status,200);
 checks.push('a later request revalidates the library even when its slot is already loaded');
 assert(!existsSync(path.join(generated,moduleFor('/other'),'manifest.json')));checks.push('first demand builds renderer/Wasm once and resumes browser interaction');
 const runtimeFolder=path.join(generated,'native-runtime',readdirSync(path.join(generated,'native-runtime'))[0]);
 const runtimeObject=path.join(runtimeFolder,'runtime.o'),runtimeStamp=statSync(runtimeObject).mtimeMs;
 const exports=execFileSync('nm',['-D','--defined-only',native('/').library],{encoding:'utf8'});
 assert.match(exports,/\bgoose_init$/m);assert.match(exports,/\broute_prepare$/m);assert.doesNotMatch(exports,/\bgs_/);
 const original=native('/').identity,before=inputs().version;
 const requestedBefore=(log.match(/Gandr watch: requested \/\n/g)||[]).length;
 write(other,'fn Page(){return <main><h1>Other changed</h1><Shared/></main>;}\n');
 // An already-queued old-generation request must wait for source settling,
 // rather than adding a redundant build before normal browser freshness.
 write(path.join(generated,'development/requests',moduleFor('/')+'.txt'),before+'\n/');
 await until(()=>inputs().version!==before&&inputs().state==='ready','unused invalidation');
 await until(()=>{try{return receipt('/').version===inputs().version&&receipt('/').state==='ready';}catch{return false;}},'automatic freshness request');
 assert.equal((log.match(/Gandr watch: requested \/\n/g)||[]).length,requestedBefore+1);
 checks.push('source settling discards old-generation queued demand before dispatch');
 assert.equal(native('/').identity,original);assert.equal(await page.locator('strong').textContent(),'1');assert(!existsSync(path.join(generated,moduleFor('/other'),'manifest.json')));checks.push('unopened edit stays unbuilt; unaffected page retains state');
 await until(()=>notificationWait&&routeChecks.length>0,'browser opens notification request');
 const idleChecks=routeChecks.length;
 await pause(650);
 assert.equal(routeChecks.length,idleChecks,'idle browser does not poll the route');
 const waiting=notificationWait;
 const statusUrl=origin+'/__gandr_dev/route/';
 let releaseStatus;
 const heldStatus=new Promise(resolve=>{releaseStatus=resolve;});
 await page.route(statusUrl,async route=>{await heldStatus;await route.continue();});
 try {
   const oldVersion=inputs().version;
   write(source,home('Superseded edit'));write(source,home('Home edited'));
   const changed=await waiting.response();assert(changed?.ok());
   assert.notEqual((await changed.text()).trim(),waiting.url().split('/').at(-2));
   await until(()=>inputs().version!==oldVersion&&receipt('/').version===inputs().version&&receipt('/').state==='ready','open-route build publishes while browser status is held');
 } finally { releaseStatus(); }
 await page.getByRole('heading',{name:'Home edited',exact:true}).waitFor({timeout:60000});
 await page.unroute(statusUrl);
 checks.push('filesystem notification builds an open route before any browser status request and reloads the published page');
 assert.equal(statSync(runtimeObject).mtimeMs,runtimeStamp);
 write(source,home('Home edited').replace('signal count=0;','signal count=notDefined;'));
 await page.locator('#gandr-dev-status').filter({hasText:/notDefined|unknown|undefined|name/i}).waitFor({timeout:60000});
 assert.equal(await page.getByRole('heading',{name:'Home edited',exact:true}).count(),1);assert.equal(receipt('/').state,'error');
 write(runtimeObject,'corrupt cached runtime object');
 write(source,home('Home recovered'));await page.getByRole('heading',{name:'Home recovered',exact:true}).waitFor({timeout:60000});checks.push('compile error retains last-good page and repair reloads');
 const runtimeDigest=createHash('sha256').update(read(runtimeObject)).digest('hex');
 assert.match(read(path.join(runtimeFolder,'cache'),'utf8'),new RegExp('output='+runtimeDigest+'\\n'));
 assert.equal(read(runtimeObject).subarray(0,4).toString(),'\x7fELF');
 checks.push('private runtime object reused across edits, hidden from module exports and rebuilt after corruption');
 const offset=log.length;write(source,home('Transient save'));
 await until(()=>log.slice(offset).includes('invalidating changed inputs'),'transient input detected');
 const transient=inputs().version;write(source,home('Home recovered'));
 await until(()=>inputs().state==='ready'&&inputs().version!==transient,'reverted inputs prepare again');
 await until(()=>{try{return receipt('/').version===inputs().version&&receipt('/').state==='ready';}catch{return false;}},'reverted page request completes');
 await page.getByRole('heading',{name:'Home recovered',exact:true}).waitFor({timeout:60000});checks.push('save/revert during preparation does not strand pending demand');
 let releaseOther;const holdReady=new Promise(resolve=>{releaseOther=resolve;});
 await page.route(url=>url.pathname.startsWith('/__gandr_dev/route/other'),async route=>{
   const response=await route.fetch();
   if((await response.json()).state==='ready')await holdReady;
   await route.fulfill({response});
 });
 try {
   await page.emulateMedia({reducedMotion:'reduce'});
   await page.getByRole('button',{name:'Increment'}).click();
   const retainedCount=await page.locator('strong').textContent();
   await page.getByRole('link',{name:'Open other'}).click();
   await page.locator('#gandr-dev-overlay[data-state="building"]').waitFor({timeout:60000});
   assert.equal(page.url(),origin+'/');
   assert.equal(await page.getByRole('heading',{name:'Home recovered',exact:true}).count(),1);
   assert.equal(await page.locator('strong').textContent(),retainedCount);
   assert.equal(await page.locator('.gandr-dev-spinner').evaluate(node=>getComputedStyle(node).animationName),'none');
 } finally { releaseOther(); }
 await page.getByRole('heading',{name:'Other changed',exact:true}).waitFor({timeout:60000});
 assert.equal(page.url(),origin+'/other/?mode=preview#top');
 assert.equal(await page.locator('#gandr-dev-overlay').count(),0);
 checks.push('uncached navigation dims the current page and preserves its state until the destination is ready');
 assert(!existsSync(path.join(generated,moduleFor('/spare'),'manifest.json')));checks.push('later navigation builds only the requested page');
 const priorHome=native('/').identity,sharedBytes='fn Shared(){return <span>Shared revised</span>;}\n';
 write(path.join(project,'website/components.gsx'),sharedBytes);
 await page.getByText('Shared revised',{exact:true}).waitFor({timeout:60000});
 assert.equal(native('/').identity,priorHome);
 const sharedRevision=read(path.join(generated,'development/current'),'utf8');
 const sharedSnapshot=json(path.join(generated,'development/snapshots',sharedRevision+'.json'));
 const sharedSource=sharedSnapshot.sources.find(s=>s.file==='website/components.gsx');
 assert.equal(sharedSource.sha256,createHash('sha256').update(sharedBytes).digest('hex'));
 assert.equal(read(path.join(generated,'development/sources',sharedSource.sha256),'utf8'),sharedBytes);
 await page.goto(origin+'/');await page.getByText('Shared revised',{exact:true}).waitFor({timeout:60000});
 checks.push('shared dependency changes skip stale unopened manifests and publish exact current Source bytes');
 const added=path.join(project,'routes/added.gsx');let previous=inputs().version;
 write(added,'fn Page(){return <h1>Added route</h1>;}\n');
 await until(()=>inputs().state==='ready'&&inputs().version!==previous,'new route discovery');
 assert(plan().routes.some(r=>r.path==='/added'));assert(!existsSync(path.join(generated,moduleFor('/added'),'manifest.json')));
 previous=inputs().version;rmSync(added);
 await until(()=>inputs().state==='ready'&&inputs().version!==previous,'removed route discovery');
 assert(!plan().routes.some(r=>r.path==='/added'));assert.equal((await fetch(origin+'/added')).status,404);
 checks.push('route additions/removals retain full discovery and unvisited builds stay deferred');
 const adapter=path.join(project,'packages/adapter');mkdirSync(adapter,{recursive:true});
 write(path.join(adapter,'adapter.goose'),'namespace adapter; fn value()->i64 { return 42; }\n');
 write(path.join(project,'routes/adapter.gsx'),'import adapter from "../packages/adapter"; fn Page(){return <p>Goose helper {adapter::value()}</p>;}\n');
 await until(()=>inputs().state==='ready'&&plan().routes.some(r=>r.path==='/adapter'),'adapter route discovery');
 await page.goto(origin+'/adapter');await page.getByText('Goose helper 42',{exact:true}).waitFor({timeout:60000});
 const adapterLog=read(path.join(generated,'development',moduleFor('/adapter')+'.log'),'utf8');
 assert.doesNotMatch(adapterLog,/native runtime (built|reused)/);
 assert(!existsSync(path.join(path.dirname(native('/adapter').library),'page.c')));
 checks.push('ordinary Goose helper packages retain the full shared build driver');assert.deepEqual(errors,[]);
 passed=true;
}finally{
 if(browser)await browser.close();try{process.kill(-child.pid,'SIGTERM');}catch{}
 await Promise.race([new Promise(r=>child.on('exit',r)),pause(6000)]);if(child.exitCode===null){try{process.kill(-child.pid,'SIGKILL');}catch{}}
 write(path.join(out,'watch.log'),log);
}

if(passed){
 write(spare,'fn Page(){return <h1>Spare production</h1>;}\n');
 const output=execFileSync(launcher,['build',project],{cwd:repo,encoding:'utf8',stdio:['ignore','pipe','pipe']});
 write(path.join(out,'production-build.log'),output);
 assert(plan().routes.every(r=>existsSync(path.join(generated,r.module,'manifest.json'))));
 checks.push('normal production build still compiles every route');
 write(path.join(out,'checks.json'),JSON.stringify({passed:true,checks,browser:'chromium',fullSuite:false},null,2)+'\n');
 console.log('PASS request-driven dev:',checks.join('; '));
}

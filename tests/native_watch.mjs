// Source-backed installed consumer watch proof; no precision timings/full suite.
import assert from 'node:assert/strict';
import {execFileSync,spawn} from 'node:child_process';
import {existsSync,readdirSync,readFileSync,writeFileSync,mkdirSync,rmSync,symlinkSync,statSync,readlinkSync} from 'node:fs';
import path from 'node:path';
import os from 'node:os';
import {fileURLToPath} from 'node:url';
import {chromium,firefox} from 'playwright';
import {testPort} from './ports.mjs';
const repo=fileURLToPath(new URL('../',import.meta.url)),base=process.env.GANDR_WATCH_TEST_OUTPUT||path.join(repo,'build/native-watch/proof');
mkdirSync(base,{recursive:true});
const launcher=process.env.GANDR_WATCH_TEST_LAUNCHER||path.join(repo,'build/tool-dist/gandr');
const origin='http://127.0.0.1:5590';testPort(5590,5590);
try{await fetch(origin+'/health');throw Error('5590 is occupied; refusing to replace another listener');}catch(e){if(!String(e).includes('fetch failed'))throw e;}
const bin=path.join(base,'system-bin');mkdirSync(bin,{recursive:true});
for(const name of ['bash','gcc','cc','as','ld','ar','pkg-config','mkdir','cp','rm','mktemp','uname','dirname','cat','readlink']){
 const real=execFileSync('/bin/sh',['-c',`command -v ${name}`],{encoding:'utf8'}).trim(),dest=path.join(bin,name);
 if(!existsSync(dest))symlinkSync(real,dest);
}
const env={...process.env,PATH:bin,GANDR_TEST_RESULTS_DIR:'build'};delete env.GANDR_DEV_STATE;
const checks=[],sdkVersion=readFileSync(path.join(path.dirname(launcher),'VERSION'),'utf8').trim();
function executable(name,type){if(existsSync(type.executablePath()))return type.executablePath();for(const d of readdirSync(path.join(os.homedir(),'.cache/ms-playwright')).sort().reverse()){if(!d.startsWith(name==='chromium'?'chromium_headless_shell-':'firefox-'))continue;const p=path.join(os.homedir(),'.cache/ms-playwright',d,name==='chromium'?'chrome-headless-shell-linux64/chrome-headless-shell':'firefox/firefox');if(existsSync(p))return p;}throw Error('missing browser');}
const pause=ms=>new Promise(r=>setTimeout(r,ms));
for(const profile of ['filesystem-site','minimal']){
 env.GANDR_WATCH_BACKEND=profile==='minimal'?'poll':'notifications';
 const project=path.join(base,profile);rmSync(project,{recursive:true,force:true});
 execFileSync(launcher,['new',project,'--template',profile],{cwd:repo,env});
 if(profile==='filesystem-site'){
  rmSync(path.join(project,'routes'),{recursive:true});mkdirSync(path.join(project,'routes'));
  writeFileSync(path.join(project,'routes/index.gsx'),'fn Page(){signal count=0;return <main><h1>Watch original</h1><p>{count}</p><button onClick={()=>count++}>Increment</button></main>;}\n');
  writeFileSync(path.join(project,'routes/other.gsx'),'fn Page(){signal count=0;return <main><p>{count}</p><button onClick={()=>count++}>Other</button></main>;}\n');
 }else writeFileSync(path.join(project,'src/App.gsx'),'fn App(){signal count=0;return <main><h1>Watch original</h1><p>{count}</p><button onClick={()=>count++}>Increment</button></main>;}\n');
 writeFileSync(path.join(project,'app.css'),'body { --watch-proof: first; }\n');
 const source=path.join(project,profile==='minimal'?'src/App.gsx':'routes/index.gsx'),original=readFileSync(source,'utf8');
 let log='';const coordinator=spawn(launcher,['dev','--watch',project],{cwd:repo,env,stdio:['ignore','pipe','pipe']});
 for(const stream of [coordinator.stdout,coordinator.stderr])stream.on('data',b=>{log+=b;});
 async function until(fn,label){for(let i=0;i<900;i++){if(await fn())return;if(coordinator.exitCode!==null)break;await pause(100);}throw Error(`${label}\n${log}`);}
 const revision=async()=>{try{const r=await fetch(origin+'/__gandr_dev/build-revision');return r.ok?await r.text():null;}catch{return null;}};
 function serverPid(){const queue=[coordinator.pid];while(queue.length){const pid=queue.shift();try{const executable=readlinkSync(`/proc/${pid}/exe`).replace(/ \(deleted\)$/,'');if(executable===path.join(project,'build/gandr/native'))return pid;const children=readFileSync(`/proc/${pid}/task/${pid}/children`,'utf8').trim();if(children)queue.push(...children.split(/\s+/).map(Number));}catch{}}throw Error('native child not found');}
 function compilerPid(){const queue=[coordinator.pid];while(queue.length){const pid=queue.shift();try{const argv=readFileSync(`/proc/${pid}/cmdline`,'utf8').split('\0');if(argv.includes('--serve-fd'))return pid;const children=readFileSync(`/proc/${pid}/task/${pid}/children`,'utf8').trim();if(children)queue.push(...children.split(/\s+/).map(Number));}catch{}}throw Error('resident compiler child not found');}
 const browsers=[],pages=[];
 try{
  await until(async()=>Boolean(await revision()),'initial watch startup');
  for(const[name,type]of[['chromium',chromium],['firefox',firefox]]){const browser=await type.launch({headless:true,executablePath:executable(name,type)});browsers.push(browser);const page=await browser.newPage();pages.push(page);await page.goto(origin);await page.waitForFunction(()=>globalThis.gooseSolid?.accepted);await page.getByRole('button',{name:'Increment',exact:true}).click();await page.waitForFunction(()=>document.querySelector('#solid-view p')?.textContent==='1');await page.evaluate(()=>window.watchOriginal=document.querySelector('#solid-view'));}
  assert(log.includes(`detection=${profile==='minimal'?'polling':'notifications'} quiet=25ms`));
  checks.push({profile,check:'25ms quiet window with '+(profile==='minimal'?'polling fallback':'filesystem notifications')});
  const originalCompilerPid=profile==='filesystem-site'?compilerPid():null;
  const originalPid=serverPid(),originalNative=readFileSync(path.join(project,'build/gandr/native')),originalNativeMtime=statSync(path.join(project,'build/gandr/native')).mtimeMs;
  const first=await revision(),builds=()=>log.split('Gandr watch: rebuilding changed inputs').length-1;
  const idle=builds();await pause(1100);assert.equal(builds(),idle);checks.push({profile,check:'idle does not rebuild'});
  writeFileSync(path.join(project,'app.css'),'body { --watch-proof: second; }\n');
  for(const page of pages){await page.waitForFunction(()=>getComputedStyle(document.body).getPropertyValue('--watch-proof').trim()==='second');assert(await page.evaluate(()=>window.watchOriginal===document.querySelector('#solid-view')));assert.equal(await page.locator('#solid-view p').textContent(),'1');}
  assert.equal(await revision(),first);checks.push({profile,check:'CSS refresh retains DOM, values and backend revision in both browsers'});
  let other=[];if(profile==='filesystem-site'){const plan=JSON.parse(readFileSync(path.join(project,'build/gandr/plan.json')));const module=plan.routes.find(r=>r.path==='/other').module;for(const name of ['client.goose',`${module}.goose`,'manifest.json']){const p=path.join(project,'build/gandr',module,name);other.push([p,statSync(p).mtimeNs??statSync(p).mtimeMs,readFileSync(p)]);}const p=path.join(project,'build/gandr/public/pages',`${module}.wasm`);other.push([p,statSync(p).mtimeMs,readFileSync(p)]);}
  writeFileSync(source,original.replace('Watch original','Watch rebuilt'));
  await until(async()=>{const next=await revision();return next&&next!==first;},'successful rebuild');
  for(const page of pages){await page.waitForFunction(()=>document.querySelector('h1')?.textContent==='Watch rebuilt',{},{timeout:60000});await page.waitForFunction(()=>globalThis.gooseSolid?.accepted);assert.equal(await page.locator('#solid-view p').textContent(),'0');}
  if(profile==='filesystem-site'){assert.equal(serverPid(),originalPid);assert(readFileSync(path.join(project,'build/gandr/native')).equals(originalNative));assert.equal(statSync(path.join(project,'build/gandr/native')).mtimeMs,originalNativeMtime);checks.push({profile,check:'route replacement retains native host PID, executable bytes and mtime'});}
  for(const[p,mtime,bytes]of other){assert.equal(statSync(p).mtimeMs,mtime);assert(readFileSync(p).equals(bytes));}
  checks.push({profile,check:'source edit reloads both browsers; unrelated route code/Wasm unchanged'});
  if(profile==='filesystem-site'){
   const previous=await revision(),offset=log.length;
   writeFileSync(source,original.replace('Watch original','Intermediate edit'));
   await until(()=>log.slice(offset).includes('Gandr watch: rebuilding changed inputs'),'in-flight build');
   writeFileSync(source,original.replace('Watch original','Watch queued'));
   await until(()=>log.slice(offset).includes('sources changed during build; retrying before publication'),'changed-during-build retry');
   await until(async()=>{const next=await revision();return next&&next!==previous;},'latest queued build');
   const sequence=log.slice(offset).split('\n').filter(line=>/Gandr watch: rebuilding|sources changed during build|Gandr watch: build published/.test(line));
   assert(sequence[0].includes('rebuilding'));assert(sequence[1].includes('sources changed during build'));assert(sequence[2].includes('rebuilding'));assert(sequence[3].includes('build published'));
   for(const page of pages)await page.waitForFunction(()=>document.querySelector('h1')?.textContent==='Watch queued');
   checks.push({profile,check:'edit during build is queued; stale candidate withheld; one serialized follow-up publishes'});
  }
  const good=await revision(),offset=log.length;writeFileSync(source,'fn Broken(\n');
  await until(()=>log.slice(offset).includes('rebuild failed; retaining current server'),'failed edit retained');
  assert.equal(await revision(),good);for(const page of pages)assert.equal(await page.locator('h1').textContent(),profile==='filesystem-site'?'Watch queued':'Watch rebuilt');checks.push({profile,check:'failed compilation retains last good native/Wasm build'});
  writeFileSync(source,original.replace('Watch original','Watch repaired'));
  await until(async()=>{const next=await revision();return next&&next!==good;},'repair rebuild');
  for(const page of pages){await page.waitForFunction(()=>document.querySelector('h1')?.textContent==='Watch repaired',{},{timeout:60000});await page.waitForFunction(()=>globalThis.gooseSolid?.accepted);await page.getByRole('button',{name:'Increment',exact:true}).click();await page.waitForFunction(()=>document.querySelector('#solid-view p')?.textContent==='1');}
  checks.push({profile,check:'repair publishes and resumed events work in both browsers'});
  if(profile==='filesystem-site'){
   const previous=await revision();writeFileSync(path.join(project,'routes/added.gsx'),'fn Page(){return <h1>New route</h1>;}\n');await until(async()=>{const next=await revision();return next&&next!==previous;},'route addition');assert.equal((await fetch(origin+'/added')).status,200);
   const added=await revision();rmSync(path.join(project,'routes/added.gsx'));await until(async()=>{const next=await revision();return next&&next!==added;},'route deletion');assert.equal((await fetch(origin+'/added')).status,404);assert.equal(serverPid(),originalPid);checks.push({profile,check:'route discovery handles addition and removal without host restart'});
   mkdirSync(path.join(project,'helpers/deep'),{recursive:true});
   writeFileSync(path.join(project,'helpers/numbers.goose'),'namespace numbers; import detail from "./deep"; fn transform(value:i64)->i64 {detail::scale(value)+1}\n');
   const detail=path.join(project,'helpers/deep/detail.goose');writeFileSync(detail,'namespace detail; fn scale(value:i64)->i64 {value*3}\n');
   const beforeHelper=await revision();writeFileSync(path.join(project,'routes/helper.gsx'),'import numbers from "../helpers"; fn Page(){signal count=1;signal amount=numbers::transform(count);return <main><h1>Helper</h1><p>{amount}</p><button onClick={()=>count++}>Increment</button></main>;}\n');
   await until(async()=>{const next=await revision();return next&&next!==beforeHelper;},'helper route addition');
   const helperRevision=await revision();for(const page of pages){await page.waitForFunction(expected=>document.querySelector('script[src="/dev-watch.js"]')?.dataset.gandrWatchRevision===expected,helperRevision);await page.goto(origin+'/helper');await page.waitForFunction(()=>globalThis.gooseSolid?.accepted);assert.equal(await page.locator('#solid-view p').textContent(),'4');await page.getByRole('button',{name:'Increment',exact:true}).click();await page.waitForFunction(()=>document.querySelector('#solid-view p')?.textContent==='7');}
   const beforeDependency=await revision();writeFileSync(detail,'namespace detail; fn scale(value:i64)->i64 {value*5}\n');
   await until(async()=>{const next=await revision();return next&&next!==beforeDependency;},'transitive helper edit');
   for(const page of pages){await page.waitForFunction(()=>document.querySelector('#solid-view p')?.textContent==='6');await page.waitForFunction(()=>globalThis.gooseSolid?.accepted);await page.getByRole('button',{name:'Increment',exact:true}).click();await page.waitForFunction(()=>document.querySelector('#solid-view p')?.textContent==='11');}
   assert.equal(serverPid(),originalPid);for(const[p,mtime,bytes]of other){assert.equal(statSync(p).mtimeMs,mtime);assert(readFileSync(p).equals(bytes));}
   checks.push({profile,check:'transitive Goose helper edit updates native SSR and both browser clients without host restart or unrelated route rebuild'});
   const beforeLarge=await revision();writeFileSync(path.join(project,'routes/large.gsx'),'fn Page(){return <main>'+Array.from({length:300},(_,i)=>`<p>Long documentation paragraph ${i}: signals, native modules, request-time rendering and bounded development reload.</p>`).join('')+'</main>;}\n');
   await until(async()=>{const next=await revision();return next&&next!==beforeLarge;},'large route addition');
   const large=await(await fetch(origin+'/large')).text();assert(large.includes('Long documentation paragraph 299'));assert(large.length>30000);assert.equal(serverPid(),originalPid);
   checks.push({profile,check:'larger generated page renders over 30KB through the same persistent host'});
   assert.equal(compilerPid(),originalCompilerPid);
   const requests=log.split('\n').filter(line=>line.startsWith('compiler {')).map(line=>JSON.parse(line.slice(9)));
   assert(requests.length>=5);assert.equal(requests[0].prefixReused,false);assert(requests.slice(1).every(r=>r.prefixReused));assert(requests.every(r=>r.prefixParses===1));
   assert(requests.at(-1).requests>requests[0].requests);
   checks.push({profile,check:'one resident compiler retains the shared parse across initial routes, edits, failed requests, additions and transitive helper changes',residentPid:originalCompilerPid,requests:requests.at(-1).requests,prefixParses:1});

  }
 }finally{for(const b of browsers)await b.close();if(coordinator.exitCode===null&&coordinator.signalCode===null){const stopped=new Promise(r=>coordinator.once('exit',r));coordinator.kill('SIGTERM');await stopped;}writeFileSync(path.join(base,profile+'.log'),log);}
}
writeFileSync(path.join(base,'report.json'),JSON.stringify({checks,sdkVersion,launcher,consumerPython:false,consumerNode:false,fullSuiteRun:false},null,2)+'\n');console.log('PASS',checks.length,'installed native watch observations');

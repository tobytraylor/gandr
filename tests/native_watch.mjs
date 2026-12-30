// Source-backed installed consumer watch proof; no precision timings/full suite.
import assert from 'node:assert/strict';
import {execFileSync,spawn} from 'node:child_process';
import {existsSync,readdirSync,readFileSync,writeFileSync,mkdirSync,rmSync,symlinkSync} from 'node:fs';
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
// Filesystem pages now use the request-driven proof instead of eager-revision
// assumptions. Keep this script's existing minimal-profile CSS/reload checks.
execFileSync(process.execPath,[path.join(repo,'tests/on_demand_dev.mjs')],{cwd:repo,
 env:{...env,GANDR_DEMAND_TEST_LAUNCHER:launcher,GANDR_DEMAND_TEST_OUTPUT:path.join(base,'on-demand')},stdio:'inherit'});
for(const profile of ['minimal']){
 env.GANDR_WATCH_BACKEND=profile==='minimal'?'poll':'notifications';
 const project=path.join(base,profile);rmSync(project,{recursive:true,force:true});
 execFileSync(launcher,['new',project,'--template',profile],{cwd:repo,env});
 writeFileSync(path.join(project,'src/App.gsx'),'fn App(){signal count=0;return <main><h1>Watch original</h1><p>{count}</p><button onClick={()=>count++}>Increment</button></main>;}\n');
 writeFileSync(path.join(project,'app.css'),'body { --watch-proof: first; }\n');
 const source=path.join(project,profile==='minimal'?'src/App.gsx':'routes/index.gsx'),original=readFileSync(source,'utf8');
 let log='';const coordinator=spawn(launcher,['dev','--watch',project],{cwd:repo,env,stdio:['ignore','pipe','pipe']});
 for(const stream of [coordinator.stdout,coordinator.stderr])stream.on('data',b=>{log+=b;});
 async function until(fn,label){for(let i=0;i<900;i++){if(await fn())return;if(coordinator.exitCode!==null)break;await pause(100);}throw Error(`${label}\n${log}`);}
 const revision=async()=>{try{const r=await fetch(origin+'/__gandr_dev/build-revision');return r.ok?await r.text():null;}catch{return null;}};
 const browsers=[],pages=[];
 try{
  await until(async()=>Boolean(await revision()),'initial watch startup');
  for(const[name,type]of[['chromium',chromium],['firefox',firefox]]){const browser=await type.launch({headless:true,executablePath:executable(name,type)});browsers.push(browser);const page=await browser.newPage();pages.push(page);await page.goto(origin);await page.waitForFunction(()=>globalThis.gooseSolid?.accepted);await page.getByRole('button',{name:'Increment',exact:true}).click();await page.waitForFunction(()=>document.querySelector('#solid-view p')?.textContent==='1');await page.evaluate(()=>window.watchOriginal=document.querySelector('#solid-view'));}
  assert(log.includes(`detection=${profile==='minimal'?'polling':'notifications'} quiet=25ms`));
  checks.push({profile,check:'25ms quiet window with '+(profile==='minimal'?'polling fallback':'filesystem notifications')});
  const first=await revision(),builds=()=>log.split('Gandr watch: rebuilding changed inputs').length-1;
  const idle=builds();await pause(1100);assert.equal(builds(),idle);checks.push({profile,check:'idle does not rebuild'});
  writeFileSync(path.join(project,'app.css'),'body { --watch-proof: second; }\n');
  for(const page of pages){await page.waitForFunction(()=>getComputedStyle(document.body).getPropertyValue('--watch-proof').trim()==='second');assert(await page.evaluate(()=>window.watchOriginal===document.querySelector('#solid-view')));assert.equal(await page.locator('#solid-view p').textContent(),'1');}
  assert.equal(await revision(),first);checks.push({profile,check:'CSS refresh retains DOM, values and backend revision in both browsers'});
  writeFileSync(source,original.replace('Watch original','Watch rebuilt'));
  await until(async()=>{const next=await revision();return next&&next!==first;},'successful rebuild');
  for(const page of pages){await page.waitForFunction(()=>document.querySelector('h1')?.textContent==='Watch rebuilt',{},{timeout:60000});await page.waitForFunction(()=>globalThis.gooseSolid?.accepted);assert.equal(await page.locator('#solid-view p').textContent(),'0');}
  checks.push({profile,check:'source edit reloads both browsers'});

  const good=await revision(),offset=log.length;writeFileSync(source,'fn Broken(\n');
  await until(()=>log.slice(offset).includes('rebuild failed; retaining current server'),'failed edit retained');
  assert.equal(await revision(),good);for(const page of pages)assert.equal(await page.locator('h1').textContent(),'Watch rebuilt');checks.push({profile,check:'failed compilation retains last good native/Wasm build'});
  writeFileSync(source,original.replace('Watch original','Watch repaired'));
  await until(async()=>{const next=await revision();return next&&next!==good;},'repair rebuild');
  for(const page of pages){await page.waitForFunction(()=>document.querySelector('h1')?.textContent==='Watch repaired',{},{timeout:60000});await page.waitForFunction(()=>globalThis.gooseSolid?.accepted);await page.getByRole('button',{name:'Increment',exact:true}).click();await page.waitForFunction(()=>document.querySelector('#solid-view p')?.textContent==='1');}
  checks.push({profile,check:'repair publishes and resumed events work in both browsers'});

 }finally{for(const b of browsers)await b.close();if(coordinator.exitCode===null&&coordinator.signalCode===null){const stopped=new Promise(r=>coordinator.once('exit',r));coordinator.kill('SIGTERM');await stopped;}writeFileSync(path.join(base,profile+'.log'),log);}
}
writeFileSync(path.join(base,'report.json'),JSON.stringify({checks,sdkVersion,launcher,consumerPython:false,consumerNode:false,fullSuiteRun:false},null,2)+'\n');console.log('PASS',checks.length,'installed native watch observations');

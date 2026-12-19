import {ports} from './ports.mjs';
import assert from 'node:assert/strict';
import { spawn, spawnSync, execFileSync } from 'node:child_process';
import { once } from 'node:events';
import { readFileSync,writeFileSync,existsSync,readdirSync } from 'node:fs';
import { fileURLToPath } from 'node:url';
import { createHash } from 'node:crypto';
import os from 'node:os';
import path from 'node:path';
import { chromium,firefox } from 'playwright';
import { createGooseImports } from '../packages/browser/vendor/runtime.js';
import { createMemoryAccess } from '../packages/browser/vendor/memory.js';
import { createTasks } from '../packages/browser/task-bridge.js';
const root=fileURLToPath(new URL('../',import.meta.url));
const checks=[], engines=[];
const check=(name,target='host',evidence={})=>{checks.push({name,target,...evidence});console.log(`PASS ${target}: ${name}`);};
const wait=async(fn,timeout=4000)=>{const until=performance.now()+timeout;while(!fn()){if(performance.now()>until)throw Error('Timed out waiting for tasks');await new Promise(r=>setTimeout(r,10));}};
const native=execFileSync(path.join(root,'build/tasks-conformance'),{encoding:'utf8'});
for(const line of native.split('\n').filter(l=>l.startsWith('PASS ')))check(line.slice(5),'native');
let output='';
const state={memory:null,memory64:false,reserve:null};
const imports=createGooseImports(createMemoryAccess(state),{writeStdout:b=>{output+=new TextDecoder().decode(b);},writeStderr:b=>{throw Error(new TextDecoder().decode(b));}});
const conformance=readFileSync(path.join(root,'build/tasks-conformance.wasm'));
const {instance}=await WebAssembly.instantiate(conformance,{goose:imports});
state.memory=instance.exports.memory;state.reserve=instance.exports['goose.reserve'];instance.exports._start();assert.equal(output,native);
for(const line of output.split('\n').filter(l=>l.startsWith('PASS ')))check(line.slice(5),'wasm');
check('identical native and Wasm task results, errors and cancellation semantics');
output='';instance.exports.run();const warm=state.memory.buffer.byteLength;
for(let i=0;i<10;i++){output='';assert.equal(instance.exports.run(),26n);}
assert.equal(state.memory.buffer.byteLength,warm);check('repeated typed scopes and result stores reuse warmed Wasm memory');

const bad=path.join(root,'build/task-type-error.goose');
writeFileSync(bad,`import async_tasks from ${JSON.stringify(path.join(root,'packages/runtime/tasks'))};\nfn main() { var s=async_tasks::scope(); var ints=async_tasks::store(s,0 as i64); var flags=async_tasks::store(s,false); let task=async_tasks::start(s,flags,async_tasks::request(1,"x")); async_tasks::read(s,ints,task); }\n`);
const tool=path.join(root,'.tools/goose-to-wasm-v2026.6-10-linux-x64');
for(const [target,command,args] of [
  ['native',path.join(root,'scripts/goose'),['check',bad]],
  ['wasm',path.join(tool,'bin/goosew'),[bad,'--stdlib',path.join(tool,'stdlib-web'),'-o',path.join(root,'build/task-type-error.wasm')]],
]){
  const result=spawnSync(command,args,{encoding:'utf8'});assert.equal(result.status,1,result.stderr);assert.match(result.stderr,/overload|argument|type/);
  check('compile-time result types reject a bool task read through an integer store',target);
}

function executable(name,type){
  const explicit=process.env[`PROTOTYPE_${name.toUpperCase()}_EXECUTABLE`];if(explicit)return explicit;
  if(existsSync(type.executablePath()))return type.executablePath();
  const cache=path.join(os.homedir(),'.cache/ms-playwright');
  for(const dir of readdirSync(cache).filter(d=>d.startsWith(name==='chromium'?'chromium_headless_shell-':'firefox-')).sort((a,b)=>b.localeCompare(a,undefined,{numeric:true}))){
    const file=path.join(cache,dir,name==='chromium'?'chrome-headless-shell-linux64/chrome-headless-shell':'firefox/firefox');if(existsSync(file))return file;
  }
}
const origin=`http://127.0.0.1:${ports.tasks}`;
const server=spawn(path.join(root,'build/reactor'),[String(ports.tasks)],{cwd:root,stdio:['ignore','pipe','pipe']});
let log='';server.stdout.on('data',b=>{log+=b;});server.stderr.on('data',b=>{log+=b;});
const module=new WebAssembly.Module(readFileSync(path.join(root,'build/public/tasks.wasm')));
try{
  let ready=false;for(let i=0;i<100;i++){
    if(server.exitCode!==null)throw Error(log);
    try{ready=(await fetch(origin+'/health')).ok;}catch{}
    if(ready)break;await new Promise(r=>setTimeout(r,30));
  }assert(ready,log);
  let start=performance.now();const responsePromise=fetch(origin+'/typed-tasks/join');
  await new Promise(r=>setTimeout(r,100));const during=await(await fetch(origin+'/stats')).json();
  const response=await responsePromise,result=await response.json();
  assert.equal(response.status,200);assert.equal(result.total,42);assert(during.active_ops>=4);
  check('native reactor dispatches both typed HTTP tasks concurrently and joins their results','native-http',{elapsedMs:performance.now()-start,activeOps:during.active_ops});
  for(const [route,http,status,error] of [['fail',502,3,2],['deadline',504,5,4],['collect',200,2,0],['decode',502,3,3]]){
    const response=await fetch(origin+'/typed-tasks/'+route),data=await response.json();
    assert.equal(response.status,http,JSON.stringify(data));assert.equal(data.status,status);assert.equal(data.error,error);
    if(route==='collect')assert(data.first===2&&data.second===3);
    check(`native HTTP ${route} follows the shared task contract`,'native-http');
  }
  const controller=new AbortController();const stopped=fetch(origin+'/typed-tasks/join',{signal:controller.signal}).catch(()=>null);
  await new Promise(r=>setTimeout(r,60));controller.abort();await stopped;
  let drained=false;for(let i=0;i<100;i++){const stats=await(await fetch(origin+'/stats')).json();if(stats.active_ops===0){drained=true;break;}await new Promise(r=>setTimeout(r,20));}
  assert(drained);check('disconnect disposes the native task scope and drains real I/O','native-http');

  const app=await createTasks(module,{fetch:(url,options)=>fetch(new URL(url,origin),options)});
  app.begin(0);await wait(()=>app.exports.status()!==1);assert.equal(app.exports.total(),42n);
  const good=app.trace.slice(0,2);assert.equal(good.length,2);assert(good[0].started<good[1].finished&&good[1].started<good[0].finished);
  check('Wasm starts real HTTP reads in parallel and decodes heterogeneous typed results','wasm-http');
  app.begin(0);app.begin(0);await wait(()=>app.exports.status()!==1);assert.equal(app.exports.total(),42n);
  assert(app.trace.some(r=>r.cancelled));app.dispose();await wait(()=>app.pending()===0);
  assert(app.trace.every(r=>!r.hostError));check('superseding a Wasm scope cancels old fetches and cannot overwrite the replacement','wasm-http');

  const pending=[];
  const stubborn=await createTasks(module,{fetch:(url,options)=>new Promise(resolve=>pending.push({url,options,resolve}))});
  stubborn.begin(0);stubborn.begin(0);assert.equal(pending.length,4);
  pending[0].resolve(new Response('999'));pending[1].resolve(new Response('999'));
  await new Promise(r=>setTimeout(r,10));assert.equal(stubborn.exports.status(),1);
  pending[2].resolve(new Response('17'));pending[3].resolve(new Response('25'));
  await wait(()=>stubborn.exports.status()!==1);assert.equal(stubborn.exports.total(),42n);
  assert(stubborn.trace.slice(0,2).every(r=>r.accepted===false));stubborn.dispose();
  check('an adapter ignoring abort still cannot publish stale typed completions','wasm-host');

  const oversized=await createTasks(module,{fetch:async()=>new Response('x'.repeat(20000))});
  oversized.begin(0);await wait(()=>oversized.exports.status()!==1);assert.equal(oversized.exports.status(),3);oversized.dispose();
  check('browser adapter bounds response bodies before typed decoding','wasm-host');

  for(const [name,type]of[['chromium',chromium],['firefox',firefox]]){
    const browser=await type.launch({headless:true,executablePath:executable(name,type)});engines.push({name,version:browser.version()});
    try{
      const page=await browser.newPage(),errors=[];page.on('pageerror',e=>errors.push(e.message));
      await page.goto(origin+'/typed-tasks');await page.waitForFunction(()=>globalThis.gooseTasks);
      await page.click('[data-task-mode="0"]');await page.waitForFunction(()=>gooseTasks.exports.status()===2);
      assert.equal(await page.evaluate(()=>Number(gooseTasks.exports.total())),42);
      check('browser joins real HTTP record/integer tasks',name);
      for(const [mode,status,error]of[[1,3,2],[2,5,4],[3,2,0],[4,3,3]]){
        await page.click(`[data-task-mode="${mode}"]`);await page.waitForFunction(()=>gooseTasks.exports.status()!==1);
        assert.deepEqual(await page.evaluate(()=>[gooseTasks.exports.status(),gooseTasks.exports.error()]),[status,error]);
      }
      check('browser fail-fast, deadline, collect-all and decoding errors use the same runtime',name);
      await page.evaluate(()=>{gooseTasks.begin(0);gooseTasks.begin(0);});await page.waitForFunction(()=>gooseTasks.exports.status()===2);
      assert(await page.evaluate(()=>gooseTasks.trace.some(r=>r.cancelled)));assert.equal(await page.evaluate(()=>Number(gooseTasks.exports.total())),42);
      check('browser supersession cancels obsolete requests without generation counters in application code',name);
      await page.click('[data-task-mode="0"]');await page.click('#task-dispose');
      const frozen=await page.locator('#task-result').textContent();await page.waitForTimeout(100);
      assert.equal(await page.locator('#task-result').textContent(),frozen);assert.equal(await page.evaluate(()=>gooseTasks.pending()),0);
      assert.deepEqual(errors,[]);check('browser disposal aborts pending I/O and prevents later publication',name);
    }finally{await browser.close();}
  }
}finally{
  if(server.exitCode===null){const stopped=once(server,'exit');server.kill('SIGTERM');await stopped;}
  assert.equal(server.exitCode,0,log);assert.doesNotMatch(log,/runtime error:|AddressSanitizer|UndefinedBehaviorSanitizer/);
}
const hashes=Object.fromEntries(['packages/runtime/tasks/async_tasks.goose','packages/runtime/tasks/job_model.goose','packages/runtime/tasks/client.goose','packages/runtime/tasks/task_server.goose','packages/browser/task-bridge.js'].map(name=>[name,createHash('sha256').update(readFileSync(path.join(root,name))).digest('hex')]));
writeFileSync(path.join(root,'results/tasks-checks.json'),JSON.stringify({checks,engines,sourceHashes:hashes},null,2)+'\n');
console.log(`${checks.length} typed task checks passed.`);

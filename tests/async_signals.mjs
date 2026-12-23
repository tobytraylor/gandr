import assert from 'node:assert/strict';
import {spawn,execFileSync} from 'node:child_process';
import {readFileSync,writeFileSync,existsSync,readdirSync} from 'node:fs';
import {fileURLToPath} from 'node:url';
import path from 'node:path';
import os from 'node:os';
import {createHash} from 'node:crypto';
import {chromium,firefox} from 'playwright';
import {ports} from './ports.mjs';
import {createSolid} from '../packages/browser/solid-bridge.js';
import {createGooseImports} from '../packages/browser/vendor/runtime.js';
import {createMemoryAccess} from '../packages/browser/vendor/memory.js';
const root=fileURLToPath(new URL('../',import.meta.url)),checks=[],engines=[];
const runtimeOnly=process.env.GANDR_ASYNC_SIGNALS_RUNTIME_ONLY==='1';
const check=(name,target,evidence={})=>{checks.push({name,target,...evidence});console.log(`PASS ${target}: ${name}`);};
const wait=async fn=>{for(let i=0;i<500;i++){if(fn())return;await new Promise(r=>setTimeout(r,10));}throw Error('Async signal check timed out');};
const imagePath=path.join(root,'build/async_signals/state.bin');
const invalidReadyPath=path.join(root,'build/async_signals/invalid-ready.frame');
const invalidSchemaPath=path.join(root,'build/async_signals/invalid-schema.frame');
for(const folder of ['async_signals','async_signal_dependencies']) {
  const native=execFileSync(path.join(root,'build',folder,'conformance'),folder==='async_signals'?[imagePath,invalidReadyPath,invalidSchemaPath]:[],{encoding:'utf8'});
  for(const line of native.split('\n').filter(line=>line.startsWith('PASS ')))check(line.slice(5),'native');
  let output='';const memory={memory:null,memory64:false,reserve:null};
  const goose=createGooseImports(createMemoryAccess(memory),{writeStdout:b=>output+=new TextDecoder().decode(b),writeStderr:b=>{throw Error(new TextDecoder().decode(b));}});
  const {instance}=await WebAssembly.instantiate(readFileSync(path.join(root,'build',folder,'conformance.wasm')),{goose,env:{gs_os_arg_count:()=>0n,gs_os_arg:()=>{throw Error('unexpected args read');},gs_os_write_file:()=>{throw Error('unexpected guest file write');}}});
  memory.memory=instance.exports.memory;memory.reserve=instance.exports['goose.reserve'];instance.exports._start();assert.equal(output,native);
  for(const line of output.split('\n').filter(line=>line.startsWith('PASS ')))check(line.slice(5),'wasm');
  check(folder+' has identical native/Wasm assertion output','parity');
}
const image=readFileSync(imagePath),module=new WebAssembly.Module(readFileSync(path.join(root,'build/public/async-signals.wasm')));
const held=[],targets=Array.from([17,70,110,180,360,-1],value=>({textContent:String(value)}));let removed=false,output='';const effects=[];
const dom={querySelector(selector){const match=selector.match(/^\[data-gs-text="(\d+)"\]$/);if(match)return targets[Number(match[1])];if(selector==='#solid-view')return {remove(){removed=true;}};return null;}};
const app=await createSolid(module,image,{document:dom,fetch:(url,options)=>new Promise(resolve=>held.push({url,options,resolve})),writeStdout:b=>{output+=new TextDecoder().decode(b);if(output.endsWith('\n'))effects.push({output,values:targets.map(t=>t.textContent)});}});
assert(app.accepted);assert.equal(held.length,0);assert.equal(app.metrics.copies,1);assert.equal(app.metrics.textWrites.length,0);
check('completed native image activates the generated async owner without requests or DOM rewrites','wasm-host');
const resolve=jobs=>{for(const job of jobs)job.resolve(new Response(job.url.split('/').at(-1)));};
app.exports.event(0);app.exports.event(0);await wait(()=>held.length===4);
assert.equal(app.exports.read(0),17n);assert.equal(app.exports.read_latest(0),19n);
resolve(held.slice(0,3));await wait(()=>app.tasks.trace.slice(0,3).every(t=>t.accepted===true));assert.equal(app.metrics.textWrites.length,0);assert.equal(effects.length,1);
resolve(held.slice(3,4));await wait(()=>app.exports.status()===2);
assert.deepEqual(targets.map(t=>t.textContent),['19','78','118','196','392','-1']);
assert.deepEqual(effects.at(-1).values,targets.map(t=>t.textContent));
check('microtask batching holds source and async bindings until all data and memos are coherent; effects run after DOM','wasm-host');
app.exports.event(0);await wait(()=>held.length===8);const obsolete=held.slice(4,8);
app.exports.event(6);await wait(()=>app.exports.status()===2&&app.tasks.pending()===0);
assert.equal(app.exports.read(0),19n);resolve(obsolete);await wait(()=>app.tasks.trace.slice(4,8).every(t=>t.accepted===false));
assert.equal(app.exports.read(3),196n);
check('restoring a held source cancels obsolete I/O and late results cannot change the published view','wasm-host');
app.exports.event(0);await wait(()=>held.length===12);app.dispose();assert(removed);assert.equal(app.tasks.pending(),0);resolve(held.slice(8));
assert.equal(app.exports.event(0),0n);
check('component disposal cancels shared host capabilities and queued publication','wasm-host');
for(const [name,bytes] of [['unready',readFileSync(invalidReadyPath)],['truncated',image.subarray(0,-1)],['wrong schema',readFileSync(invalidSchemaPath)]]) {
  const rejected=await createSolid(module,bytes,{document:dom,fetch:()=>{throw Error('rejected state fetched');},writeStdout:()=>{throw Error('rejected state ran effects');}});assert(!rejected.accepted);rejected.dispose();
  check(name+' snapshots cannot activate async readers','wasm-host');
}
if (!runtimeOnly) {
const origin=`http://127.0.0.1:${ports.site}`,server=spawn(path.join(root,'build/reactor'),[String(ports.site)],{cwd:root,stdio:['ignore','pipe','pipe']});let log='';server.stdout.on('data',b=>log+=b);server.stderr.on('data',b=>log+=b);
function executable(name,type){if(existsSync(type.executablePath()))return type.executablePath();const cache=path.join(os.homedir(),'.cache/ms-playwright');for(const dir of readdirSync(cache).filter(d=>d.startsWith(name==='chromium'?'chromium_headless_shell-':'firefox-')).sort((a,b)=>b.localeCompare(a,undefined,{numeric:true}))){const file=path.join(cache,dir,name==='chromium'?'chrome-headless-shell-linux64/chrome-headless-shell':'firefox/firefox');if(existsSync(file))return file;}}
try {
  let ready=false;for(let i=0;i<100;i++){if(server.exitCode!==null)throw Error(log);try{ready=(await fetch(origin+'/health')).ok;}catch{}if(ready)break;await new Promise(r=>setTimeout(r,30));}assert(ready,log);
  const response=await fetch(origin+'/async-signals');const html=await response.text();assert.equal(response.status,200,html+'\n'+log);assert.match(html.replace(/<[^>]*>/g,''),/Total:\s*180/);
  const served=Buffer.from(html.match(/id="solid-state"[^>]*>([^<]+)</)[1],'base64');assert.deepEqual(served,image);
  check('nonblocking native SSR renders the same completed state image and derived values','native-http');
  for(const [name,type]of[['chromium',chromium],['firefox',firefox]]) {
    const browser=await type.launch({headless:true,executablePath:executable(name,type)});engines.push({name,version:browser.version()});
    try {
      const staticContext=await browser.newContext({javaScriptEnabled:false});const plain=await staticContext.newPage();await plain.goto(origin+'/async-signals');assert.equal(await plain.locator('section > p:nth-of-type(4) > span').textContent(),'180');await staticContext.close();
      check('initial async component is complete without JavaScript',name);
      const page=await browser.newPage();const errors=[];page.on('pageerror',e=>errors.push(e.message));await page.goto(origin+'/async-signals');await page.waitForFunction(()=>globalThis.gooseSolid?.accepted);
      assert.equal(await page.evaluate(()=>gooseSolid.tasks.trace.length),0);assert.equal(await page.evaluate(()=>gooseSolid.metrics.textWrites.length),0);
      await page.getByRole('button',{name:'Next input',exact:true}).click();await page.getByRole('button',{name:'Next twice',exact:true}).click();
      await page.waitForFunction(()=>document.querySelector('section > p:nth-of-type(1) > strong').textContent==='20');assert.equal(await page.locator('section > p:nth-of-type(4) > span').textContent(),'204');
      assert(await page.evaluate(()=>gooseSolid.tasks.trace.some(t=>t.cancelled)));
      check('real browser refresh coalesces held writes and aborts superseded HTTP work',name);
      await page.getByRole('button',{name:'Fail input',exact:true}).click();await page.waitForFunction(()=>gooseSolid.exports.status()===3);assert.equal(await page.locator('section > p:nth-of-type(4) > span').textContent(),'204');
      await page.getByRole('button',{name:'Load input 40',exact:true}).click();await page.waitForFunction(()=>gooseSolid.exports.status()===2);assert.equal(await page.locator('section > p:nth-of-type(4) > span').textContent(),'364');
      check('failed refresh retains a coherent DOM and a new source input recovers',name);
      await page.getByRole('button',{name:'Next input',exact:true}).click();await page.locator('#solid-dispose').click();await page.waitForFunction(()=>gooseSolid.tasks.pending()===0);assert.equal(await page.locator('#solid-view').count(),0);
      assert.deepEqual(errors,[]);check('disposing the compiled component cancels pending browser work without errors',name);
    } finally {await browser.close();}
  }
} finally {server.kill('SIGTERM');await new Promise(r=>server.once('exit',r));}
}
const sources=['packages/compiler/async_view.goose','packages/compiler/async.goose','packages/compiler/lower.goose','packages/compiler/emit.goose','examples/async/Signals.gsx','examples/async/Parallel.gsx','examples/async/signal-capabilities.goose','examples/async/signal-server.goose','packages/browser/solid-bridge.js','packages/browser/task-bridge.js'];
writeFileSync(path.join(root,(process.env.GANDR_TEST_RESULTS_DIR||'build')+'/async-signals-checks.json'),JSON.stringify({date:new Date().toISOString(),checks,engines,runtimeOnly,snapshotBytes:image.length,wasmBytes:readFileSync(path.join(root,'build/public/async-signals.wasm')).length,scope:runtimeOnly?'Runtime-only native/Wasm/bridge checks; server/browser checks skipped':'One static scalar owner; no Loading/Errored/dynamic children/streaming SSR',sourcesSha256:Object.fromEntries(sources.map(file=>[file,createHash('sha256').update(readFileSync(path.join(root,file))).digest('hex')]))},null,2)+'\n');
console.log(`${checks.length} async signal checks passed`);

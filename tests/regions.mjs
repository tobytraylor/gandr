import {ports} from './ports.mjs';
import assert from 'node:assert/strict';
import {execFileSync,spawn} from 'node:child_process';
import {readFileSync,writeFileSync,existsSync,readdirSync} from 'node:fs';
import {fileURLToPath} from 'node:url';
import path from 'node:path';
import os from 'node:os';
import {gzipSync} from 'node:zlib';
import {chromium,firefox} from 'playwright';
import {createGooseImports} from '../packages/browser/vendor/runtime.js';
import {createMemoryAccess} from '../packages/browser/vendor/memory.js';
import {createTasks} from '../packages/browser/task-bridge.js';
const root=fileURLToPath(new URL('../',import.meta.url));
const checks=[],engines=[];
const check=(name,target='host',evidence={})=>{checks.push({name,target,...evidence});console.log(`PASS ${target}: ${name}`);};
const wait=async(fn,timeout=5000)=>{const end=performance.now()+timeout;while(!fn()){if(performance.now()>end)throw Error('Timed out waiting for regions');await new Promise(r=>setTimeout(r,10));}};
const native=execFileSync(path.join(root,'build/regions-conformance'),{encoding:'utf8'});
for(const line of native.split('\n').filter(l=>l.startsWith('PASS ')))check(line.slice(5),'native');
let output='';const state={memory:null,memory64:false,reserve:null};
const imports=createGooseImports(createMemoryAccess(state),{writeStdout:b=>{output+=new TextDecoder().decode(b);},writeStderr:b=>{throw Error(new TextDecoder().decode(b));}});
const {instance}=await WebAssembly.instantiate(readFileSync(path.join(root,'build/regions-conformance.wasm')),{goose:imports});
state.memory=instance.exports.memory;state.reserve=instance.exports['goose.reserve'];instance.exports._start();
assert.equal(output,native);
for(const line of output.split('\n').filter(l=>l.startsWith('PASS ')))check(line.slice(5),'wasm');
check('native and Wasm agree on all region scheduling, stream and placement cases');
output='';const count=instance.exports.run(),warm=state.memory.buffer.byteLength;
for(let i=0;i<10;i++){output='';assert.equal(instance.exports.run(),count);}
assert.equal(state.memory.buffer.byteLength,warm);
check('repeated region construction and teardown reuse warmed Wasm memory','wasm',{cases:Number(count),memoryBytes:warm});
const module=new WebAssembly.Module(readFileSync(path.join(root,'build/public/regions.wasm')));
const pending=[],packets=[];
const app=await createTasks(module,{fetch:(url,options)=>new Promise(resolve=>pending.push({url,options,resolve})),onResult:text=>packets.push(JSON.parse(text))});
app.begin(0);assert.equal(pending.length,3);assert(packets.some(p=>p.kind===1));
assert(!packets.some(p=>p.kind===2));
check('region invocation fans out real host operations before output consumption or completion','wasm-host');
await wait(()=>packets.some(p=>p.kind===5));
const html=packets.filter(p=>p.kind===1).map(p=>new TextDecoder().decode(new Uint8Array(p.bytes))).join('');
assert.match(html,/<main><h1>Dashboard<\/h1>/);assert.match(html,/<footer>Example Company<\/footer><\/main>/);
assert.equal((html.match(/data-region=/g)||[]).length,2);
assert.equal(app.pending(),3);
check('shared render deadline releases shell and slots while fetches remain active','wasm-host');
pending[2].resolve(new Response('25'));await wait(()=>packets.some(p=>p.kind===4&&p.slot===3));
assert(!packets.some(p=>p.kind===4&&p.slot===2));
pending[1].resolve(new Response('7'));pending[0].resolve(new Response('17'));
await wait(()=>app.exports.status()===2);assert(packets.some(p=>p.kind===4&&p.slot===2));app.dispose();
check('a later child publishes before an earlier child without a map-stage barrier','wasm-host');

const held=[],stalePackets=[];
const stale=await createTasks(module,{fetch:(url,options)=>new Promise(resolve=>held.push({url,options,resolve})),onResult:text=>stalePackets.push(JSON.parse(text))});
stale.begin(0);stale.begin(0);assert.equal(held.length,6);
for(const job of held.slice(0,3))job.resolve(new Response('999'));
await new Promise(r=>setTimeout(r,15));assert.equal(stale.exports.status(),1);
for(const job of held.slice(3))job.resolve(new Response('1'));
await wait(()=>stale.exports.status()===2);assert(stale.trace.slice(0,3).every(t=>t.cancelled&&t.accepted===false));stale.dispose();
check('superseded regions reject late fetches even when the host ignores abort','wasm-host');

const slowPackets=[];
const slow=await createTasks(module,{fetch:async()=>new Response('1'),onResult:text=>slowPackets.push(JSON.parse(text))});
slow.begin(4);await wait(()=>slow.pending()===0);await new Promise(r=>setTimeout(r,10));
assert(!slowPackets.some(p=>p.kind===1));assert(slow.exports.queued()>0&&slow.exports.queued()<=12);assert(slow.exports.buffered_bytes()<=1920);
let pulls=0;while(slow.exports.status()!==2&&pulls++<100){slow.clock.run(()=>slow.exports.pull(1));await new Promise(r=>setTimeout(r,1));}
assert.equal(slow.exports.status(),2);assert.equal(slow.exports.queued(),0);slow.dispose();
check('paused consumers retain bounded output and resume one packet at a time','wasm-host',{pulls});

function executable(name,type){
  const explicit=process.env[`PROTOTYPE_${name.toUpperCase()}_EXECUTABLE`];if(explicit)return explicit;
  if(existsSync(type.executablePath()))return type.executablePath();
  const cache=path.join(os.homedir(),'.cache/ms-playwright');
  for(const dir of readdirSync(cache).filter(d=>d.startsWith(name==='chromium'?'chromium_headless_shell-':'firefox-')).sort((a,b)=>b.localeCompare(a,undefined,{numeric:true}))){
    const file=path.join(cache,dir,name==='chromium'?'chrome-headless-shell-linux64/chrome-headless-shell':'firefox/firefox');if(existsSync(file))return file;
  }
}
const origin=`http://127.0.0.1:${ports.regions}`;
const server=spawn(path.join(root,'build/reactor'),[String(ports.regions)],{cwd:root,stdio:['ignore','pipe','pipe']});
let log='';server.stdout.on('data',b=>{log+=b;});server.stderr.on('data',b=>{log+=b;});
try{
  let ready=false;for(let i=0;i<100;i++){if(server.exitCode!==null)throw Error(log);try{ready=(await fetch(origin+'/health')).ok;}catch{}if(ready)break;await new Promise(r=>setTimeout(r,30));}assert(ready,log);
  for(const[name,type]of[['chromium',chromium],['firefox',firefox]]){
    const browser=await type.launch({headless:true,executablePath:executable(name,type)});engines.push({name,version:browser.version()});
    try{
      const page=await browser.newPage();const errors=[];page.on('pageerror',e=>errors.push(String(e)));
      await page.goto(origin+'/regions',{waitUntil:'domcontentloaded'});
      await page.waitForFunction(()=>globalThis.gooseRegions?.packets.some(p=>p.kind===5));
      const early=await page.evaluate(()=>({
        heading:gooseRegions.view.document.querySelector('h1')?.textContent,
        footer:gooseRegions.view.document.querySelector('footer')?.textContent,
        slots:gooseRegions.view.document.querySelectorAll('template[data-region]').length,
        pending:gooseRegions.app.pending(),
      }));assert.equal(early.heading,'Dashboard');assert.equal(early.footer,'Example Company');assert.equal(early.slots,2);assert.equal(early.pending,3);
      check('static shell and placeholders reach DOM before child HTTP responses',name);
      await page.waitForFunction(()=>gooseRegions.app.exports.status()===2);
      const result=await page.evaluate(()=>({text:gooseRegions.view.document.body.textContent,slots:gooseRegions.view.document.querySelectorAll('template[data-region]').length,trace:gooseRegions.app.trace,failed:gooseRegions.view.failed}));
      assert.match(result.text,/User 17 \/ badge 25/);assert.match(result.text,/Orders: 25/);assert.equal(result.slots,0);assert.equal(result.failed,false);
      assert.equal(result.trace.length,3);assert(Math.max(...result.trace.map(t=>t.started))<Math.min(...result.trace.map(t=>t.finished)));
      check('concurrent child fetches install escaped HTML in the correct regions',name);
      await page.evaluate(()=>gooseRegions.begin(3));await page.waitForFunction(()=>gooseRegions.app.exports.status()===2);
      const limited=await page.evaluate(()=>({text:gooseRegions.view.document.body.textContent,trace:gooseRegions.app.trace.slice(-3)}));
      assert.match(limited.text,/User 17/);const ordered=limited.trace.sort((a,b)=>a.started-b.started);for(let i=1;i<3;i++)assert(ordered[i].started>=ordered[i-1].finished);
      check('one I/O permit serializes admission without blocking parent or child progress',name);
      await page.evaluate(()=>gooseRegions.begin(1));await page.waitForFunction(()=>gooseRegions.app.exports.status()===2);
      const failed=await page.evaluate(()=>gooseRegions.view.document.body.textContent);assert.match(failed,/Component failed/);assert.match(failed,/Orders: 25/);
      check('failed child terminates its slot while sibling output survives',name);
      await page.evaluate(()=>gooseRegions.begin(4));await page.waitForFunction(()=>gooseRegions.app.exports.status()===2,{timeout:7000});
      assert.equal(await page.evaluate(()=>gooseRegions.view.failed),false);
      check('slow one-packet consumption renders the full page without placement errors',name);
      await page.evaluate(()=>{gooseRegions.begin(0);gooseRegions.app.dispose();});
      await page.waitForTimeout(550);
      const disposed=await page.evaluate(()=>({pending:gooseRegions.app.pending(),text:gooseRegions.view.document.body.textContent}));assert.equal(disposed.pending,0);assert(!disposed.text.includes('User 17'));
      assert.deepEqual(errors,[]);check('disposal aborts real requests and prevents late DOM publication',name);
    }finally{await browser.close();}
  }
}finally{server.kill('SIGTERM');await new Promise(r=>server.once('exit',r));}
const bytes=readFileSync(path.join(root,'build/public/regions.wasm'));
const report={date:new Date().toISOString(),checks,engines,wasmBytes:bytes.length,gzipBytes:gzipSync(bytes).length,
  scope:'Region runtime and explicit producer frames; no general GSX async lowering or native HTTP response streaming claimed.'};
writeFileSync(path.join(root,'results/regions-checks.json'),JSON.stringify(report,null,2)+'\n');
console.log(`${checks.length} region checks passed; ${report.wasmBytes} bytes Wasm (${report.gzipBytes} gzip).`);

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
import {framePayload} from './frame_capture.mjs';
import {createGooseImports} from '../packages/browser/vendor/runtime.js';
import {createMemoryAccess} from '../packages/browser/vendor/memory.js';
const sanitized=process.argv.includes('--sanitize');
const root=fileURLToPath(new URL('../',import.meta.url)),checks=[],engines=[];
const check=(name,target='http')=>{checks.push({name,target});console.log(`PASS ${target}: ${name}`);};
const dir=path.join(root,'build/async_records'),imageFile=path.join(dir,'state.bin');
const output=execFileSync(path.join(dir,'conformance'),[imageFile],{encoding:'utf8'});
for(const line of output.split('\n').filter(s=>s.startsWith('PASS ')))check(line.slice(5),'native');
let wasmOutput='';const memory={memory:null,memory64:false,reserve:null};
const goose=createGooseImports(createMemoryAccess(memory),{writeStdout:b=>wasmOutput+=new TextDecoder().decode(b),writeStderr:b=>{throw Error(new TextDecoder().decode(b));}});
const {instance}=await WebAssembly.instantiate(readFileSync(path.join(dir,'conformance.wasm')),{goose,env:{gs_os_arg_count:()=>0n,gs_os_arg:()=>{throw Error('unexpected Wasm argument read');},gs_os_write_file:()=>{throw Error('unexpected Wasm filesystem write');}}});memory.memory=instance.exports.memory;memory.reserve=instance.exports['goose.reserve'];instance.exports._start();
assert.equal(wasmOutput,output);for(const line of wasmOutput.split('\n').filter(s=>s.startsWith('PASS ')))check(line.slice(5),'wasm');
check('owned record/string fixtures produce identical native and Wasm output','parity');
const manifest=JSON.parse(readFileSync(path.join(dir,'server-functions.json'))),user=manifest.functions.find(f=>f.name==='getUser').url,greeting=manifest.functions.find(f=>f.name==='greeting').url;
const wasm=readFileSync(path.join(root,'build/public/async-records.wasm')),module=new WebAssembly.Module(wasm),initial=readFileSync(imageFile);
assert.equal(framePayload(initial).length,856);
for(const [offset,value]of[[48,257n],[312,2n],[320,-1n]]){
 const corrupt=Buffer.from(initial);framePayload(corrupt).writeBigInt64LE(value,offset);
 const rejected=await createSolid(module,corrupt,{document:{querySelector:()=>null},fetch:()=>{throw Error('corrupted record state fetched');}});assert(!rejected.accepted);rejected.dispose();
}
for(const offset of [56,855]){
 const corrupt=Buffer.from(initial);framePayload(corrupt)[offset]=255;
 const rejected=await createSolid(module,corrupt,{document:{querySelector:()=>null},fetch:()=>{throw Error('corrupted text fetched');}});assert(!rejected.accepted);rejected.dispose();
}
check('Wasm resumption rejects corrupt record booleans, lengths, UTF-8 and string tails before fetching','wasm-host');
for(const file of ['client.goose','record_function_model_browser.goose','record_function_model_browser_tasks.goose','record_function_model_browser_owner.goose']){
 const source=readFileSync(path.join(dir,file),'utf8');assert(!source.includes('lookupNumber')&&!source.includes('record_function_model_support')&&!source.includes('Renée <&> 🦆'));
}
check('shared record layout crosses targets while native function bodies and capabilities remain excluded','build');
const fourDir=path.join(root,'build/record_four'),fourHeld=[];let fourPrinted='';
const fourApp=await createSolid(new WebAssembly.Module(readFileSync(path.join(fourDir,'client.wasm'))),readFileSync(path.join(fourDir,'state.bin')),{document:{querySelector:()=>null},writeStdout:b=>fourPrinted+=new TextDecoder().decode(b),fetch:(_url,options)=>new Promise(resolve=>fourHeld.push({options,resolve}))});
assert(fourApp.accepted);assert(fourPrinted.includes('Renée <&> 🦆'));fourApp.exports.event(0);fourApp.exports.flush();assert.equal(fourHeld.length,4);assert.equal(fourApp.exports.status(),1);
for(const pending of fourHeld.reverse()){const id=Number(pending.options.body);pending.resolve(new Response(`GSX1\n${id}\n0:\ntrue\n`));}
for(let i=0;fourApp.exports.status()===1&&i<100;i++)await new Promise(r=>setTimeout(r,10));assert.equal(fourApp.exports.status(),2);assert.equal(fourApp.exports.read(0),18n);fourApp.dispose();
check('four concurrent rich async signals resume, dispatch and settle within the unchanged Wasm memory limit','wasm-host');
if(process.argv.includes('--native-only')) { const report=path.join(root,process.env.GANDR_TEST_RESULTS_DIR||'build','record-functions-runtime-checks.json'); writeFileSync(report,JSON.stringify({checks,engines:[],nativeOnly:true,snapshotBytes:initial.length},null,2)+'\n'); console.log(`${checks.length} record function native/Wasm runtime checks passed`); process.exit(0); }
const server=spawn(path.join(root,'build',sanitized?'reactor-asan':'reactor'),[String(ports.site)],{cwd:root,stdio:['ignore','pipe','pipe']});let log='';server.stdout.on('data',b=>log+=b);server.stderr.on('data',b=>log+=b);
const origin=`http://127.0.0.1:${ports.site}`,headers={'Content-Type':'application/octet-stream','X-GSX-RPC':'1'};
const post=(url,body)=>fetch(origin+url,{method:'POST',headers,body});
function executable(name,type){if(existsSync(type.executablePath()))return type.executablePath();const cache=path.join(os.homedir(),'.cache/ms-playwright');for(const dir of readdirSync(cache).filter(d=>d.startsWith(name==='chromium'?'chromium_headless_shell-':'firefox-')).sort((a,b)=>b.localeCompare(a,undefined,{numeric:true}))){const file=path.join(cache,dir,name==='chromium'?'chrome-headless-shell-linux64/chrome-headless-shell':'firefox/firefox');if(existsSync(file))return file;}}
const packet=(name,id=18,active=true)=>Buffer.concat([Buffer.from(`GSX1\n${id}\n${Buffer.byteLength(name)}:`),Buffer.from(name),Buffer.from(`\n${active}\n`)]);
try{
 let ready=false;for(let i=0;i<100;i++){if(server.exitCode!==null)throw Error(log);try{ready=(await fetch(origin+'/health')).ok;}catch{}if(ready)break;await new Promise(r=>setTimeout(r,30));}assert(ready,log);
 const before=await(await fetch(origin+'/stats')).json();const response=await fetch(origin+'/async-records');const html=await response.text();assert.equal(response.status,200,html);
 assert(html.includes('Renée &lt;&amp;&gt; 🦆'));assert.deepEqual(Buffer.from(html.match(/id="solid-state"[^>]*>([^<]+)</)[1],'base64'),initial);
 const after=await(await fetch(origin+'/stats')).json();assert.equal(after.accepted-before.accepted,3,'SSR, one backend lookup, and stats; no RPC loopback');
 check('native SSR owns Unicode record fields, escapes HTML and emits the exact pointer-free completed image');
 for(const [input,name,active]of[['17','Renée <&> 🦆',false],['18','東京 "Goose"',true]]){
  const r=await post(user,input);assert.equal(r.status,200);assert.deepEqual(Buffer.from(await r.arrayBuffer()),packet(name,Number(input),active));assert.equal(r.headers.get('cache-control'),'no-store');
 }
 for(const [input,result]of[['17','GSX1\n10:Hello 🌍\n'],['18','GSX1\n0:\n']]){const r=await post(greeting,input);assert.equal(r.status,200);assert.equal(await r.text(),result);}
 check('generated native RPC codecs return schema-ordered records and byte-counted Unicode or empty string values');
 const failure=await post(user,'-10');assert.equal(failure.status,502);assert.equal(await failure.text(),'server function failed');
 check('backend failures do not serialize unready or partial record values');
 for(const[name,type]of[['chromium',chromium],['firefox',firefox]]){
  const browser=await type.launch({headless:true,executablePath:executable(name,type)});engines.push({name,version:browser.version()});
  try{
   const context=await browser.newContext({javaScriptEnabled:false});const plain=await context.newPage();await plain.goto(origin+'/async-records');assert.equal(await plain.locator('section > p:nth-of-type(3) > span').textContent(),'Renée <&> 🦆');assert.equal(await plain.locator('section > p:nth-of-type(5) > span').textContent(),'Hello 🌍');await context.close();check('record and string component renders usable Unicode content without JavaScript',name);
   const page=await browser.newPage(),errors=[];page.on('pageerror',e=>errors.push(e.message));await page.goto(origin+'/async-records');await page.waitForFunction(()=>globalThis.gooseSolid?.accepted);
   assert.equal(await page.evaluate(()=>gooseSolid.tasks.trace.length),0);assert.equal(await page.evaluate(()=>gooseSolid.metrics.textWrites.length),0);check('record/string state resumes with no RPC refetch or initial DOM writes',name);
   const gates=[];let hold=true,bad=null;
   await page.route('**/_gsx/rpc/**',async route=>{if(bad!==null&&route.request().url()===origin+user){await route.fulfill({status:200,contentType:'application/octet-stream',body:bad});return;}if(hold)await new Promise(resolve=>gates.push({route,resolve}));try{await route.continue();}catch(error){if(!page.isClosed())throw error;}});
   await page.getByRole('button',{name:'Next user',exact:true}).click();
   for(let i=0;gates.length<2&&i<100;i++)await page.waitForTimeout(10);assert.equal(gates.length,2);assert.equal(await page.locator('section > p:nth-of-type(1) > span').textContent(),'17');
   gates.find(g=>g.route.request().url()===origin+greeting).resolve();await page.waitForFunction(()=>gooseSolid.tasks.trace.filter(t=>t.accepted).length===1);assert.equal(await page.locator('section > p:nth-of-type(5) > span').textContent(),'Hello 🌍');
   hold=false;gates.find(g=>g.route.request().url()===origin+user).resolve();await page.waitForFunction(()=>document.querySelector('section > p:nth-of-type(1) > span').textContent==='18');assert.equal(await page.locator('section > p:nth-of-type(2) > span').textContent(),'18');assert.equal(await page.locator('section > p:nth-of-type(3) > span').textContent(),'東京 "Goose"');assert.equal(await page.locator('section > p:nth-of-type(4) > span').textContent(),'true');assert.equal(await page.locator('section > p:nth-of-type(5) > span').textContent(),'');check('independent record/string calls overlap and publish Unicode, booleans and empty text in one coherent view',name);
   await page.getByRole('button',{name:'Next user',exact:true}).click();await page.waitForFunction(()=>gooseSolid.tasks.pending()===1);await page.getByRole('button',{name:'Next two users',exact:true}).click();await page.waitForFunction(()=>document.querySelector('section > p:nth-of-type(1) > span').textContent==='21');assert.equal(await page.locator('section > p:nth-of-type(2) > span').textContent(),'21');assert(await page.evaluate(()=>gooseSolid.tasks.trace.some(t=>t.cancelled)));check('supersession keeps accumulated writes and cancels old record requests',name);
   for(const malformed of [Buffer.from('GSX1\n22\n0:\n1\n'),Buffer.from('GSX1\n22\n1:\xff\ntrue\n','latin1'),Buffer.concat([Buffer.from('GSX1\n22\n257:'),Buffer.alloc(257,97),Buffer.from('\ntrue\n')]),Buffer.concat([packet('extra'),Buffer.from('x')]),Buffer.alloc(4097,97)]){
    bad=malformed;await page.getByRole('button',{name:'Next user',exact:true}).click();await page.waitForFunction(()=>gooseSolid.exports.status()===3);assert.equal(await page.locator('section > p:nth-of-type(1) > span').textContent(),'21');assert.equal(await page.locator('section > p:nth-of-type(2) > span').textContent(),'21');assert.equal(await page.locator('section > p:nth-of-type(3) > span').textContent(),'東京 "Goose"');
   }
   bad=null;await page.getByRole('button',{name:'Reset user',exact:true}).click();await page.waitForFunction(()=>document.querySelector('section > p:nth-of-type(1) > span').textContent==='17');assert.equal(await page.locator('section > p:nth-of-type(3) > span').textContent(),'Renée <&> 🦆');check('malformed, overflowing and invalid UTF-8 record responses retain the prior view and recover on new input',name);
   const steady=await page.evaluate(async()=>{for(let i=0;i<4;i++){gooseSolid.exports.event(0);gooseSolid.exports.flush();while(gooseSolid.exports.status()===1)await new Promise(r=>setTimeout(r,5));}const warm=gooseSolid.memory.buffer.byteLength;for(let i=0;i<16;i++){gooseSolid.exports.event(0);gooseSolid.exports.flush();while(gooseSolid.exports.status()===1)await new Promise(r=>setTimeout(r,5));}return{warm,after:gooseSolid.memory.buffer.byteLength};});assert.equal(steady.after,steady.warm);check('repeated record refreshes reuse warmed Wasm memory instead of retaining program arenas',name);
   bad=packet('line\r\nnul\0 <&>',88,true);await page.getByRole('button',{name:'Next user',exact:true}).click();await page.waitForFunction(()=>document.querySelector('section > p:nth-of-type(2) > span').textContent==='88');assert.equal(await page.locator('section > p:nth-of-type(3) > span').textContent(),'line\r\nnul� <&>');check('DOM text preserves carriage returns and uses the same NUL display substitution as native HTML',name);bad=null;
   await page.getByRole('button',{name:'Next user',exact:true}).click();await page.waitForFunction(()=>gooseSolid.tasks.pending()===1);await page.locator('#solid-dispose').click();await page.waitForFunction(()=>gooseSolid.tasks.pending()===0);assert.equal(await page.locator('#solid-view').count(),0);assert.deepEqual(errors,[]);await page.close();check('disposing a record component cancels requests without stale DOM publication',name);
  }finally{await browser.close();}
 }
 let stats;for(let i=0;i<100;i++){stats=await(await fetch(origin+'/stats')).json();if(stats.active_ops===0)break;await new Promise(r=>setTimeout(r,20));}assert.equal(stats.active_ops,0);assert(!log.includes('runtime error'),log);check('native record request ownership drains after browser cancellation');
}finally{server.kill('SIGTERM');await new Promise(r=>server.once('exit',r));}
const sources=['packages/compiler/async.goose','packages/compiler/async_view.goose','packages/compiler/server_functions.goose','packages/compiler/gsxc.goose','packages/compiler/parser.goose','packages/compiler/lower.goose','packages/compiler/emit.goose','packages/compiler/keyed_emit.goose','packages/runtime/tasks/async_frames.goose','packages/runtime/tasks/async_values.goose','examples/async_records/Component.gsx','examples/async_records/Functions.gsx','examples/async_records/Server.gsx','examples/async_records/conformance.goose'];
writeFileSync(path.join(root,sanitized?(process.env.GANDR_TEST_RESULTS_DIR||'build')+'/record-functions-sanitizer-checks.json':(process.env.GANDR_TEST_RESULTS_DIR||'build')+'/record-functions-checks.json'),JSON.stringify({date:new Date().toISOString(),sanitizedReactor:sanitized,checks,engines,wasmBytes:wasm.length,snapshotBytes:initial.length,scope:'Bounded flat records and owned UTF-8 string results; scalar arguments only. No nested records/collections/general strings/rich errors/database/auth/mutations.',sourcesSha256:Object.fromEntries(sources.map(file=>[file,createHash('sha256').update(readFileSync(path.join(root,file))).digest('hex')]))},null,2)+'\n');
console.log(`${checks.length} record/string checks passed`);

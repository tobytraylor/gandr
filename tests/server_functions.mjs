import assert from 'node:assert/strict';
import {spawn,execFileSync} from 'node:child_process';
import {readFileSync,writeFileSync,mkdirSync,existsSync,readdirSync} from 'node:fs';
import {fileURLToPath} from 'node:url';
import path from 'node:path';
import os from 'node:os';
import net from 'node:net';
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
const imageFile=path.join(root,'build/server_functions/state.bin');
const output=execFileSync(path.join(root,'build/server_functions/conformance'),[imageFile],{encoding:'utf8'});
for(const line of output.split('\n').filter(s=>s.startsWith('PASS ')))check(line.slice(5),'native');
const zeroNative=execFileSync(path.join(root,'build/server_functions/zero-conformance'),{encoding:'utf8'});
const zeroMemory={memory:null,memory64:false,reserve:null};let zeroOutput='';
const zeroGoose=createGooseImports(createMemoryAccess(zeroMemory),{writeStdout:b=>zeroOutput+=new TextDecoder().decode(b),writeStderr:b=>{throw Error(new TextDecoder().decode(b));}});
const {instance:zeroInstance}=await WebAssembly.instantiate(readFileSync(path.join(root,'build/server_functions/zero-conformance.wasm')),{goose:zeroGoose});
zeroMemory.memory=zeroInstance.exports.memory;zeroMemory.reserve=zeroInstance.exports['goose.reserve'];zeroInstance.exports._start();assert.equal(zeroOutput,zeroNative);
for(const line of zeroOutput.split('\n').filter(s=>s.startsWith('PASS ')))check(line.slice(5),'native/wasm');
const manifest=JSON.parse(readFileSync(path.join(root,'build/server_functions/server-functions.json')));
const lookup=manifest.functions.find(f=>f.name==='getScore').url,echo=manifest.functions.find(f=>f.name==='echo').url,four=manifest.functions.find(f=>f.name==='sumFour').url,predicate=manifest.functions.find(f=>f.name==='matches').url,echoFlag=manifest.functions.find(f=>f.name==='echoFlag').url,choose=manifest.functions.find(f=>f.name==='choose').url;
const appName=manifest.functions.find(f=>f.name==='applicationName').url,defaultNumber=manifest.functions.find(f=>f.name==='defaultNumber').url;
const native=readFileSync(path.join(root,'build/server_functions/server_function_model_tasks.goose'),'utf8');
for(const file of ['client.goose','server_function_model_browser.goose','server_function_model_browser_tasks.goose','server_function_model_browser_owner.goose']) {
 const source=readFileSync(path.join(root,'build/server_functions',file),'utf8');
 assert(!source.includes('8675309')&&!source.includes('lookupNumber')&&!source.includes('server_function_model_support'));
 assert(!source.includes('import server_function_model;')&&!source.includes('import server_function_model_tasks;'));
}
assert(native.includes('8675309')&&native.includes('lookupNumber'));
const wasm=readFileSync(path.join(root,'build/public/server-functions.wasm'));
assert(!wasm.includes(Buffer.from('SERVER_ONLY_CAPABILITY_7d10b336')));
check('browser source dependency graph excludes private server bodies/helpers/capability adapter','build');
const modelManifest=JSON.parse(readFileSync(path.join(root,'build/server_functions/manifest.json')));
const booleanField=modelManifest.fields.find(f=>f.name==='matched');assert.equal(booleanField.type,'bool');
const corrupt=Buffer.from(readFileSync(imageFile));framePayload(corrupt).writeBigInt64LE(2n,32+8*booleanField.id);
const rejected=await createSolid(new WebAssembly.Module(wasm),corrupt,{document:{querySelector:()=>null},fetch:()=>{throw Error('invalid bool state fetched');}});
assert(!rejected.accepted);rejected.dispose();check('noncanonical boolean state rejects Wasm resumption without fetching','wasm-host');

const server=spawn(path.join(root,'build',sanitized?'reactor-asan':'reactor'),[String(ports.site)],{cwd:root,stdio:['ignore','pipe','pipe']});let log='';server.stdout.on('data',b=>log+=b);server.stderr.on('data',b=>log+=b);
const origin=`http://127.0.0.1:${ports.site}`,headers={'Content-Type':'application/octet-stream','X-GSX-RPC':'1'};
const post=(url,body,extra={})=>fetch(origin+url,{method:'POST',headers:{...headers,...extra},body});
function executable(name,type){if(existsSync(type.executablePath()))return type.executablePath();const cache=path.join(os.homedir(),'.cache/ms-playwright');for(const dir of readdirSync(cache).filter(d=>d.startsWith(name==='chromium'?'chromium_headless_shell-':'firefox-')).sort((a,b)=>b.localeCompare(a,undefined,{numeric:true}))){const file=path.join(cache,dir,name==='chromium'?'chrome-headless-shell-linux64/chrome-headless-shell':'firefox/firefox');if(existsSync(file))return file;}}
const raw=(request,tail='')=>new Promise((resolve,reject)=>{
 const socket=net.connect(ports.site,'127.0.0.1');let bytes='';socket.setTimeout(3000,()=>socket.destroy(Error('raw request timed out')));socket.on('error',reject);socket.on('data',b=>bytes+=b);socket.on('end',()=>resolve(bytes));socket.on('connect',()=>{socket.write(request);if(tail)setTimeout(()=>socket.write(tail),30);});
});
try {
 let ready=false;for(let i=0;i<100;i++){if(server.exitCode!==null)throw Error(log);try{ready=(await fetch(origin+'/health')).ok;}catch{}if(ready)break;await new Promise(r=>setTimeout(r,30));}assert(ready,log);
 const before=await(await fetch(origin+'/stats')).json();const response=await fetch(origin+'/server-functions');const html=await response.text();assert.equal(response.status,200,html);
 assert.match(html.replace(/<[^>]*>/g,''),/Total:\s*17350750/);
 const image=Buffer.from(html.match(/id="solid-state"[^>]*>([^<]+)</)[1],'base64');assert.deepEqual(image,readFileSync(imageFile));
 const after=await(await fetch(origin+'/stats')).json();assert.equal(after.accepted-before.accepted,4,'SSR plus two backend lookups and stats; no RPC loopback');
 check('native SSR calls server functions in process and emits the same completed state image');
 for(const value of ['0','-1','9223372036854775807','-9223372036854775808']) {const r=await post(echo,value);assert.equal(r.status,200);assert.equal(await r.text(),value);assert.equal(r.headers.get('cache-control'),'no-store');}
 check('generated scalar codec round-trips signed i64 boundaries with no shared-cache response');
 for(let position=0;position<4;position++)for(const value of ['9223372036854775807','-9223372036854775808']) {
   const args=['0','0','0','0'];args[position]=value;const r=await post(four,args.join('\n'));assert.equal(r.status,200);assert.equal(await r.text(),value);
 }
 const total=await post(four,'2\n3\n4\n5');assert.equal(total.status,200);assert.equal(await total.text(),'14');
 check('four-parameter codecs preserve every argument position including signed i64 boundaries');


 const defaults=await post(defaultNumber,'');assert.equal(defaults.status,200);assert.equal(await defaults.text(),'7');
 const nameResponse=await post(appName,'');assert.equal(nameResponse.status,200);assert.equal(await nameResponse.text(),'GSX1\n5:Gandr\n');
 check('zero-argument scalar and owned-string server functions accept empty POST bodies');
 for(const url of [appName,defaultNumber])for(const body of ['0','\n',' ','false'])assert.equal((await post(url,body)).status,400);
 check('zero-argument endpoints reject dummy values, whitespace and extra tokens');
 for(const body of ['','+1','01','-0','1\n','1.0','true','false','9223372036854775808','-9223372036854775809','1\0'])assert.equal((await post(echo,body)).status,400,JSON.stringify(body));
 check('noncanonical, malformed and overflowing arguments reject before server execution');
 for(const body of ['17','17\n','17\n3\n4','17\n+3','17\n9223372036854775808'])assert.equal((await post(lookup,body)).status,400,JSON.stringify(body));
 check('multi-parameter codecs reject missing, extra, empty and malformed argument positions');
 for(const [body,expected]of[['17\n17\nfalse','true'],['18\n17\nfalse','false'],['18\n17\ntrue','true']]){
   const r=await post(predicate,body);assert.equal(r.status,200);assert.equal(await r.text(),expected);
 }
 for(const body of ['true','false']){const r=await post(echoFlag,body);assert.equal(r.status,200);assert.equal(await r.text(),body);}
 for(const [body,expected]of[['true\n9223372036854775807\n-9223372036854775808','9223372036854775807'],['false\n9223372036854775807\n-9223372036854775808','-9223372036854775808']]){
   const r=await post(choose,body);assert.equal(r.status,200);assert.equal(await r.text(),expected);
 }
 check('mixed boolean/integer signatures and true/false results round-trip without numeric coercion');
 for(const body of ['0','1','2','TRUE','False',' true','false\n','null'])assert.equal((await post(echoFlag,body)).status,400,body);
 for(const body of ['17\n17\n0','17\ntrue\nfalse','true\n17\nfalse'])assert.equal((await post(predicate,body)).status,400,body);
 check('boolean wire arguments reject numeric, noncanonical and wrong-position values');

 for(const [name,url,extra,status,body]of[
  ['unknown function',echo.slice(0,-24)+'0'.repeat(24),{},404,'17'],
  ['unknown build schema',echo.replace(/rpc\/[a-f0-9]{16}/,'rpc/'+'0'.repeat(16)),{},404,'17'],
  ['private helper by name','/_gsx/rpc/privateScore',{},404,'17'],
  ['foreign origin',echo,{Origin:'https://foreign.example'},403,'17'],
  ['opaque origin',echo,{Origin:'null'},403,'17'],
  ['cross-site metadata',echo,{'Sec-Fetch-Site':'cross-site'},403,'17'],
  ['missing RPC header',echo,{'X-GSX-RPC':''},403,'17'],
  ['form content type',echo,{'Content-Type':'application/x-www-form-urlencoded'},415,'17'],
  ['oversized scalar packet',echo,{},413,'1'.repeat(257)],
 ]) {assert.equal((await post(url,body,extra)).status,status,name);check(name+' is rejected');}
 assert.equal((await fetch(origin+echo)).status,405);check('server functions require POST');
 const base=`POST ${echo} HTTP/1.1\r\nHost: 127.0.0.1:${ports.site}\r\nContent-Type: application/octet-stream\r\nX-GSX-RPC: 1\r\n`;
 assert.match(await raw(base+'Content-Length: 2\r\n\r\n1','7'),/^HTTP\/1.1 200[^]*\r\n\r\n17$/);
 check('fragmented POST body waits for its complete declared payload');
 for(const [name,fields,payload,status]of[
  ['missing length','', '17',400],
  ['duplicate length','Content-Length: 2\r\nContent-Length: 2\r\n','17',400],
  ['transfer encoding','Transfer-Encoding: chunked\r\n','0\r\n\r\n',400],
  ['extra body bytes','Content-Length: 1\r\n','17',400],
  ['duplicate origin','Content-Length: 2\r\nOrigin: '+origin+'\r\nOrigin: '+origin+'\r\n','17',403],
 ]){assert.match(await raw(base+fields+'\r\n'+payload),new RegExp('^HTTP/1.1 '+status));check(name+' framing is rejected');}
 const healthy=await post(lookup,'17\n3');assert.equal(healthy.status,200);assert.equal(await healthy.text(),'8675360');
 const failed=await post(lookup,'-1\n3');assert.equal(failed.status,502);assert.equal(await failed.text(),'server function failed');
 check('real async backend success and failure pass through generated dispatch without internal error details');
 for(const[name,type]of[['chromium',chromium],['firefox',firefox]]) {
  const browser=await type.launch({headless:true,executablePath:executable(name,type)});engines.push({name,version:browser.version()});
  try {
   const context=await browser.newContext({javaScriptEnabled:false});const plain=await context.newPage();await plain.goto(origin+'/server-functions');assert.equal(await plain.locator('section > p:nth-of-type(6) > span').textContent(),'17350750');await context.close();
   check('server-function component is complete without JavaScript',name);
   const page=await browser.newPage();const errors=[];page.on('pageerror',e=>errors.push(e.message));await page.goto(origin+'/server-functions');await page.waitForFunction(()=>globalThis.gooseSolid?.accepted);
   assert.equal(await page.evaluate(()=>gooseSolid.tasks.trace.length),0);assert.equal(await page.evaluate(()=>gooseSolid.metrics.textWrites.length),0);
   check('native image resumes in Wasm without refetch or DOM rewriting',name);
   assert.equal(await page.locator('section > p:nth-of-type(1) > span').textContent(),'Gandr');
   check('a zero-argument async signal resumes its owned text without requesting it again',name);
   const gates=[];let hold=true,badBoolean=null;
   await page.route('**/_gsx/rpc/**',async route=>{if(badBoolean!==null&&route.request().url()===origin+predicate){await route.fulfill({status:200,contentType:'application/octet-stream',body:badBoolean});return;}if(hold)await new Promise(resolve=>gates.push({route,resolve}));try{await route.continue();}catch(error){if(!page.isClosed())throw error;}});
   await page.getByRole('button',{name:'Next input',exact:true}).click();
   for(let i=0;gates.length<3&&i<100;i++)await page.waitForTimeout(10);
   assert.equal(gates.length,3);assert.equal(await page.locator('section > p:nth-of-type(2) > strong').textContent(),'17');
   assert(gates.every(g=>g.route.request().method()==='POST'));
   assert.equal(gates.filter(g=>g.route.request().url()===origin+predicate).length,1);
   assert.deepEqual(gates.map(g=>g.route.request().postData()).sort(),['18\n17\nfalse','18\n3','28\n3']);
   gates[0].resolve();await page.waitForFunction(()=>gooseSolid.tasks.trace.filter(t=>t.accepted).length===1);assert.equal(await page.locator('section > p:nth-of-type(2) > strong').textContent(),'17');
   hold=false;for(const gate of gates.slice(1))gate.resolve();await page.waitForFunction(()=>document.querySelector('section > p:nth-of-type(2) > strong').textContent==='18');assert.equal(await page.locator('section > p:nth-of-type(6) > span').textContent(),'17350756');
   assert.equal(await page.locator('section > p:nth-of-type(10) > span').textContent(),'false');
   check('independent typed POST calls overlap and publish their integer/boolean results coherently',name);
   await page.evaluate(()=>[...document.querySelectorAll('button')].find(b=>b.textContent==='Next input').click());
   await page.waitForFunction(()=>gooseSolid.tasks.pending()===2);
   await page.evaluate(()=>[...document.querySelectorAll('button')].find(b=>b.textContent==='Next twice').click());
   await page.waitForFunction(()=>document.querySelector('section > p:nth-of-type(2) > strong').textContent==='21');assert.equal(await page.locator('section > p:nth-of-type(6) > span').textContent(),'17350774');
   assert(await page.evaluate(()=>gooseSolid.tasks.trace.some(t=>t.cancelled)));
   check('superseded RPC calls are aborted and stale results cannot overwrite accumulated writes',name);
   await page.getByRole('button',{name:'Fail lookup',exact:true}).click();await page.waitForFunction(()=>gooseSolid.exports.status()===3);assert.equal(await page.locator('section > p:nth-of-type(6) > span').textContent(),'17350774');
   await page.getByRole('button',{name:'Load input 40',exact:true}).click();await page.waitForFunction(()=>gooseSolid.exports.status()===2);assert.equal(await page.locator('section > p:nth-of-type(6) > span').textContent(),'17350888');
   check('backend failure retains the view and new input recovers through generated RPC',name);
   await page.getByRole('button',{name:'Increase multiplier',exact:true}).click();
   await page.waitForFunction(()=>document.querySelector('section > p:nth-of-type(3) > strong').textContent==='4');
   assert.equal(await page.locator('section > p:nth-of-type(2) > strong').textContent(),'40');assert.equal(await page.locator('section > p:nth-of-type(6) > span').textContent(),'17350978');assert.equal(await page.locator('section > p:nth-of-type(7) > span').textContent(),'160');assert.equal(await page.locator('section > p:nth-of-type(8) > span').textContent(),'160');
   check('changing a second signal passes both parameters and publishes their derived results coherently',name);
   const prior=await page.evaluate(()=>gooseSolid.tasks.trace.length);
   await page.getByRole('button',{name:'Toggle include all',exact:true}).click();
   await page.waitForFunction(()=>document.querySelector('section > p:nth-of-type(9) > span').textContent==='true');
   assert.equal(await page.locator('section > p:nth-of-type(10) > span').textContent(),'true');assert.equal(await page.locator('section > p:nth-of-type(11) > span').textContent(),'true');
   const booleanCalls=await page.evaluate(n=>gooseSolid.tasks.trace.slice(n),prior);assert.equal(booleanCalls.length,1);assert.equal(booleanCalls[0].url,predicate);
   check('boolean source arguments update typed predicates and boolean helper memos without refetching integer calls',name);
   assert.equal(await page.locator('section > p:nth-of-type(1) > span').textContent(),'Gandr');
   assert(!(await page.evaluate(()=>gooseSolid.tasks.trace)).some(t=>t.url===appName));
   check('unrelated source changes do not restart the zero-argument async signal',name);
   for(const malformed of ['1','TRUE','true\n','null']) {
     badBoolean=malformed;
     if(malformed==='1')await page.getByRole('button',{name:'Toggle include all',exact:true}).click();
     else await page.getByRole('button',{name:'Next input',exact:true}).click();
     await page.waitForFunction(()=>gooseSolid.exports.status()===3);
     assert.equal(await page.locator('section > p:nth-of-type(2) > strong').textContent(),'40');assert.equal(await page.locator('section > p:nth-of-type(10) > span').textContent(),'true');
   }
   badBoolean=null;await page.getByRole('button',{name:'Next input',exact:true}).click();
   await page.waitForFunction(()=>document.querySelector('section > p:nth-of-type(2) > strong').textContent==='44');
   assert.equal(await page.locator('section > p:nth-of-type(9) > span').textContent(),'false');assert.equal(await page.locator('section > p:nth-of-type(10) > span').textContent(),'false');assert.equal(await page.locator('section > p:nth-of-type(11) > span').textContent(),'false');
   check('malformed boolean responses fail decoding without publishing and a new input can recover',name);

   await page.evaluate(()=>[...document.querySelectorAll('button')].find(b=>b.textContent==='Next input').click());await page.waitForFunction(()=>gooseSolid.tasks.pending()===2);
   await page.locator('#solid-dispose').click();await page.waitForFunction(()=>gooseSolid.tasks.pending()===0);assert.equal(await page.locator('#solid-view').count(),0);assert.deepEqual(errors,[]);
   await page.close();check('owner disposal cancels browser RPC tasks without errors',name);
  }finally{await browser.close();}
 }
 let stats;for(let i=0;i<100;i++){stats=await(await fetch(origin+'/stats')).json();if(stats.active_ops===0)break;await new Promise(r=>setTimeout(r,20));}
 assert.equal(stats.active_ops,0);assert(stats.cancelled_ops>0);check('aborted browser requests release native owned backend operations');
 assert(!log.includes('runtime error'),log);
}finally{server.kill('SIGTERM');await new Promise(r=>server.once('exit',r));}
const sources=['packages/compiler/server_functions.goose','packages/compiler/async.goose','packages/compiler/gsxc.goose','packages/compiler/lower.goose','packages/compiler/async_view.goose','packages/compiler/emit.goose','packages/runtime/tasks/async_frames.goose','packages/server/transport.c','packages/browser/task-bridge.js','examples/server_functions/Component.gsx','examples/server_functions/Functions.gsx','examples/server_functions/Server.gsx','examples/server_functions/capabilities.goose','examples/server_functions/page.goose','examples/server_functions/conformance.goose','examples/server_functions/zero-arguments-conformance.goose'];
const reportDir=process.env.GANDR_TEST_RESULTS_DIR||path.join(root,'build');
mkdirSync(reportDir,{recursive:true});
writeFileSync(path.join(reportDir,sanitized?'server-functions-sanitizer-checks.json':'server-functions-checks.json'),JSON.stringify({date:new Date().toISOString(),sanitizedReactor:sanitized,leakSanitizer:sanitized?'disabled in this environment; not a leak-free claim':null,checks,engines,wasmBytes:wasm.length,snapshotBytes:readFileSync(imageFile).length,scope:'Existing zero-to-four-argument fixtures and scalar/string/flat-record results; signature-derived arity is checked separately; no database driver, auth integration, mutations, nested payloads or rich error codecs',sourcesSha256:Object.fromEntries(sources.map(file=>[file,createHash('sha256').update(readFileSync(path.join(root,file))).digest('hex')]))},null,2)+'\n');
console.log(`${checks.length} server-function checks passed`);

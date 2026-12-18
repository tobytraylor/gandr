import assert from 'node:assert/strict';
import {execFileSync} from 'node:child_process';
import {chromium,firefox} from 'playwright';
import {existsSync,readdirSync,readFileSync,writeFileSync} from 'node:fs';
import {fileURLToPath} from 'node:url';
import path from 'node:path';
import os from 'node:os';
import {profilePlan,writeProfileEvidence} from './profile_evidence.mjs';
const root=fileURLToPath(new URL('../',import.meta.url));
const origin='http://127.0.0.1:'+JSON.parse(readFileSync(path.join(root,'config/ports.json'))).development.reactor;
const runtimeOnly=process.argv.includes('--runtime-only');
const captured=runtimeOnly?null:profilePlan(root,'auth-reads'),passed=new Set(),checks=[];
const native=execFileSync('python3',['tests/context_reads.py'],{cwd:root,encoding:'utf8'});
assert.match(native,/context reads proof passed/);passed.add('native-owner-context');
const registry=JSON.parse(readFileSync(path.join(root,'build/auth-reads/server-functions.json')));
function executable(name,type){if(existsSync(type.executablePath()))return type.executablePath();const cache=path.join(os.homedir(),'.cache/ms-playwright');for(const entry of readdirSync(cache).filter(x=>x.startsWith(name==='chromium'?'chromium_headless_shell-':'firefox-')).sort().reverse()){const file=path.join(cache,entry,name==='chromium'?'chrome-headless-shell-linux64/chrome-headless-shell':'firefox/firefox');if(existsSync(file))return file;}throw Error('No browser '+name);}
const wire=(...args)=>'GSXA1\n'+args.map(a=>Buffer.byteLength(a)+':'+a+'\n').join('');
for(const[name,type]of[['chromium',chromium],['firefox',firefox]]){
 const browser=await type.launch({headless:true,executablePath:executable(name,type)});
 try{
  const page=await browser.newPage();const errors=[];page.on('pageerror',x=>errors.push(String(x)));
  let response=await page.goto(origin+'/auth-reads');assert.equal(response.status(),200);assert.equal(response.headers()['cache-control'],'no-store');
  await page.waitForFunction(()=>globalThis.gooseSolid?.accepted===true);
  assert.deepEqual(await page.locator('strong').allTextContents(),['0','1','0','0']);
  assert.equal(await page.evaluate(()=>gooseSolid.tasks.trace.length),0);
  passed.add('anonymous-ssr');checks.push({engine:name,check:'Anonymous SSR is no-store and resumes completed reads without refetch'});
  const email='read-'+name+'-'+Date.now()+'@example.test';const password='a context demonstration password';
  const headers={'Origin':origin,'X-Gandr-Auth':'1','Content-Type':'application/octet-stream'};
  assert.equal((await page.request.post(origin+'/_gandr/auth/signup',{headers,data:wire(email,password)})).status(),201);
  assert.equal((await page.request.post(origin+'/_gandr/auth/signin',{headers,data:wire(email,password)})).status(),200);
  response=await page.goto(origin+'/auth-reads');assert.equal(response.headers()['cache-control'],'no-store');
  await page.waitForFunction(()=>globalThis.gooseSolid?.accepted===true);
  const user=Number((await page.locator('strong').allTextContents())[0]);assert(user>0);
  assert.deepEqual(await page.locator('strong').allTextContents(),[String(user),'1',String(user+1),String(user+1)]);
  assert.equal(await page.evaluate(()=>gooseSolid.tasks.trace.length),0);assert.equal(await page.evaluate(()=>gooseSolid.metrics.textWrites.length),0);
  const cookie=(await page.context().cookies()).find(x=>x.name==='gandr_session');assert(cookie?.httpOnly);assert(!(await page.content()).includes(cookie.value));
  const served=await page.request.get(origin+'/auth-reads.wasm');assert.deepEqual(await served.body(),readFileSync(path.join(root,'build/public/auth-reads.wasm')));
  passed.add('signedin-ssr-resumption');passed.add('private-context');checks.push({engine:name,check:'Cookie-backed SSR resolves direct/wrapped reads with matching Wasm, no token or resume refetch'});
  await page.getByRole('button',{name:'Refresh reads',exact:true}).click();
  await page.waitForFunction(u=>document.querySelectorAll('strong')[3]?.textContent===String(u+2),user);
  assert.deepEqual(await page.locator('strong').allTextContents(),[String(user),'2',String(user+2),String(user+2)]);
  passed.add('contextual-refresh');checks.push({engine:name,check:'Browser refresh sends only the public value and obtains server-derived identity through direct/wrapped RPC'});
  const wrapped=registry.functions.find(x=>x.name==='wrappedViewer');assert.deepEqual(wrapped.arguments,['i64']);
  const rpcHeaders={'Origin':origin,'X-GSX-RPC':'1','Content-Type':'application/octet-stream'};
  assert.equal((await page.request.post(origin+wrapped.url,{headers:rpcHeaders,data:'3'})).status(),200);
  assert.equal((await page.request.post(origin+wrapped.url,{headers:rpcHeaders,data:'999\n3'})).status(),400);
  assert.equal((await page.request.post(origin+wrapped.url,{headers:{'X-GSX-RPC':'1','Content-Type':'application/octet-stream'},data:'3'})).status(),403);
  passed.add('rpc-context-admission');checks.push({engine:name,check:'Transitive contextual RPC requires trusted origin and rejects a forged extra identity argument'});
  if(!runtimeOnly){
  await page.goto(origin+'/examples/authenticated-reads');await page.waitForFunction(()=>globalThis.gooseSolid?.accepted===true);
  const files=JSON.parse(readFileSync(path.join(root,'examples/auth_reads/app.json'))).exampleFiles;
  for(const[file,index]of files.map((x,i)=>[x,i])){await page.getByRole('button',{name:file,exact:true}).click();assert.equal(await page.locator('#example-file-panel-'+index+' pre code').textContent(),readFileSync(path.join(root,'examples/auth_reads',file),'utf8'));}
  passed.add('source-publication');
  checks.push({engine:name,check:'All six displayed source/build/host files match authored code'});
  }
  passed.add(name+'-context-controls');assert.deepEqual(errors,[]);
 }finally{await browser.close();}
}
if(!runtimeOnly)writeProfileEvidence(root,captured,[...passed],['build/context-reads/native','build/context-reads/native-output.txt','build/context-reads/checks.json','build/auth-reads/auth_reads_browser.goose','build/auth-reads/auth_reads_browser_owner.goose','build/auth-reads/auth_reads_support.goose','build/auth-reads/server-functions.json','build/auth-reads/auth_reads_tasks.goose','build/auth-reads/auth_reads_owner.goose','build/auth-reads/auth_reads_browser_tasks.goose','build/auth-reads/auth_reads_rpc.goose','build/auth-reads/auth_reads_page.goose']);
writeFileSync(path.join(root,'build/context-reads-review/browser-checks.json'),JSON.stringify({checks,fullSuiteRun:false,benchmarksRun:false},null,2)+'\n');
console.log(checks.length,'context-read browser observations passed');

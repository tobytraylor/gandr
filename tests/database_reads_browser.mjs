// Execute the native workers/owned codec proofs, then the actual SSR/RPC browser UI.
import assert from 'node:assert/strict';
import {execFileSync} from 'node:child_process';
import {chromium,firefox} from 'playwright';
import {existsSync,readdirSync,readFileSync,writeFileSync,mkdirSync} from 'node:fs';
import {fileURLToPath} from 'node:url';
import path from 'node:path';
import os from 'node:os';
import {profilePlan,writeProfileEvidence} from './profile_evidence.mjs';
const root=fileURLToPath(new URL('../',import.meta.url));
const origin=process.env.GANDR_DATABASE_ORIGIN||'http://127.0.0.1:'+JSON.parse(readFileSync(path.join(root,'config/ports.json'))).development.reactor;
const runtimeOnly=process.argv.includes('--runtime-only');
const captured=runtimeOnly?null:profilePlan(root,'database-reads'),passed=new Set(),checks=[];
for(const[script,label,pattern]of [['extensions/db/check_reactor.py','shared-loop-worker',/shared.loop/i],['tests/native_results.py','owned-native-results',/Native capability result proof passed/]]){
 const stdout=execFileSync('python3',[script],{cwd:root,encoding:'utf8'});assert.match(stdout,pattern);passed.add(label);
}
const read=file=>readFileSync(path.join(root,file),'utf8');
const client=read('build/database_reads/database_model_browser_tasks.goose');
assert(!client.includes('database_model_support')&&!client.includes('selectUser')&&!client.includes('native_values'));
const registry=JSON.parse(read('build/database_reads/server-functions.json'));
assert.deepEqual(registry.functions.map(x=>x.name),['loadUser']);passed.add('private-native-boundary');
function executable(name,type){if(existsSync(type.executablePath()))return type.executablePath();const cache=path.join(os.homedir(),'.cache/ms-playwright');for(const entry of readdirSync(cache).filter(x=>x.startsWith(name==='chromium'?'chromium_headless_shell-':'firefox-')).sort().reverse()){const file=path.join(cache,entry,name==='chromium'?'chrome-headless-shell-linux64/chrome-headless-shell':'firefox/firefox');if(existsSync(file))return file;}throw Error('No browser '+name);}
for(const[name,type]of[['chromium',chromium],['firefox',firefox]]){
 const browser=await type.launch({headless:true,executablePath:executable(name,type)});
 try{
 const page=await browser.newPage();const errors=[];page.on('pageerror',x=>errors.push(String(x)));
 const response=await page.goto(origin+'/database-reads');assert.equal(response.status(),200);assert.equal(response.headers()['cache-control'],'no-store');
 await page.waitForFunction(()=>globalThis.gooseSolid?.accepted===true);
 assert.deepEqual(await page.locator('strong').allTextContents(),['1','Ada','true']);
 assert.equal(await page.evaluate(()=>gooseSolid.tasks.trace.length),0);
 assert.deepEqual(await (await page.request.get(origin+'/database-reads.wasm')).body(),readFileSync(path.join(root,'build/public/database-reads.wasm')));
 passed.add('database-ssr-resumption');checks.push({engine:name,check:'Actual SQLite SSR is no-store and resumes matching browser Wasm without refetch'});
 await page.getByRole('button',{name:'Next user',exact:true}).click();
 await page.waitForFunction(()=>document.querySelectorAll('strong')[1]?.textContent==='Grace 🪿');
 assert.deepEqual(await page.locator('strong').allTextContents(),['2','Grace 🪿','false']);
 await page.getByRole('button',{name:'Missing user',exact:true}).click();
 await page.waitForFunction(()=>document.querySelectorAll('strong')[1]?.textContent==='No matching user');
 assert.deepEqual(await page.locator('strong').allTextContents(),['99','No matching user','false']);
 await page.getByRole('button',{name:'Next user',exact:true}).click();await page.waitForFunction(()=>document.querySelectorAll('strong')[1]?.textContent==='Ada');
 const before=await page.evaluate(()=>gooseSolid.tasks.trace.length);
 await page.getByRole('button',{name:'Refresh',exact:true}).click();
 await page.waitForFunction(n=>gooseSolid.tasks.trace.length>n,before);
 await page.waitForFunction(()=>gooseSolid.tasks.pending()===0 && gooseSolid.tasks.trace.at(-1)?.accepted===true);
 assert.deepEqual(await page.locator('strong').allTextContents(),['1','Ada','true']);
 passed.add('database-refresh-missing');checks.push({engine:name,check:'Browser RPC returns an owned Unicode row, typed missing result and explicit refresh'});
 const lookups=[1,2].map(id=>page.request.post(origin+registry.functions[0].url,{headers:{Origin:origin,'X-GSX-RPC':'1','Content-Type':'application/octet-stream'},data:String(id)}));
 const responses=await Promise.all([...lookups,...Array.from({length:8},()=>page.request.get(origin+'/health'))]);
 for(const r of responses)assert.equal(r.status(),200);for(const r of responses.slice(2))assert.equal(await r.text(),'ok');
 passed.add('health-progress');checks.push({engine:name,check:'Independent health requests and two actual SQLite RPC lookups complete concurrently'});
 if(!runtimeOnly){
 await page.goto(origin+'/examples/database-reads');await page.waitForFunction(()=>globalThis.gooseSolid?.accepted===true);
 const files=JSON.parse(read('examples/database_reads/app.json')).exampleFiles;
 for(const[file,index]of files.map((x,i)=>[x,i])){await page.getByRole('button',{name:file,exact:true}).click();assert.equal(await page.locator('#example-file-panel-'+index+' pre code').textContent(),read('examples/database_reads/'+file));}
 await page.goto(origin+'/extensions/database/async-tasks');assert.match(await page.locator('article').textContent(),/shared reactor/);
 passed.add('source-publication');checks.push({engine:name,check:'Six source/build/host tabs match authored files and the extension guide explains shared reactor use'});
 }
 passed.add(name+'-database-controls');assert.deepEqual(errors,[]);
 }finally{await browser.close();}
}
if(!runtimeOnly)writeProfileEvidence(root,captured,[...passed],['build/database_reads/database_model_tasks.goose','build/database_reads/database_model_owner.goose','build/database_reads/database_model_browser.goose','build/database_reads/database_model_browser_owner.goose','build/database_reads/database_model_browser_tasks.goose','build/packages/db/shared-loop.json','build/packages/db/shared-loop.stdout','build/packages/db/dependencies.json','build/native-results/checks.json','build/native-results/native-output.txt','build/database_reads/database_model_native_values.goose','build/database_reads/database_model_support.goose','build/database_reads/database_model_rpc.goose','build/database_reads/database_model_page.goose','build/database_reads/server-functions.json']);
mkdirSync(path.join(root,'build/db-reactor-review'),{recursive:true});
writeFileSync(path.join(root,'build/db-reactor-review/browser-checks.json'),JSON.stringify({checks,fullSuiteRun:false,benchmarksRun:false},null,2)+'\n');
console.log(checks.length,'database-read browser observations passed');

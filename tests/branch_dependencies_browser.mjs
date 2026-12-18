import assert from 'node:assert/strict';
import {execFileSync} from 'node:child_process';
import {chromium,firefox} from 'playwright';
import {existsSync,readdirSync,readFileSync,writeFileSync} from 'node:fs';
import {fileURLToPath} from 'node:url';
import path from 'node:path';
import os from 'node:os';
import {profilePlan,writeProfileEvidence} from './profile_evidence.mjs';
const root=fileURLToPath(new URL('../',import.meta.url));
const origin=process.env.GANDR_BRANCH_ORIGIN||'http://127.0.0.1:'+JSON.parse(readFileSync(path.join(root,'config/ports.json'))).development.reactor;
const runtimeOnly=process.argv.includes('--runtime-only');
const captured=runtimeOnly?null:profilePlan(root,'branch-dependencies'),passed=new Set(),checks=[];
assert.match(execFileSync('python3',['tests/branch_dependencies.py'],{cwd:root,encoding:'utf8'}),/Selected branch native\/Wasm proof passed/);
passed.add('native-branch-ownership');passed.add('wasm-branch-parity');
function executable(name,type){if(existsSync(type.executablePath()))return type.executablePath();const cache=path.join(os.homedir(),'.cache/ms-playwright');for(const entry of readdirSync(cache).filter(x=>x.startsWith(name==='chromium'?'chromium_headless_shell-':'firefox-')).sort().reverse()){const file=path.join(cache,entry,name==='chromium'?'chrome-headless-shell-linux64/chrome-headless-shell':'firefox/firefox');if(existsSync(file))return file;}throw Error('No browser '+name);}
for(const[name,type]of[['chromium',chromium],['firefox',firefox]]){
 const browser=await type.launch({headless:true,executablePath:executable(name,type)});
 try{
 const page=await browser.newPage(),errors=[],held=[];page.on('pageerror',x=>errors.push(String(x)));
 const waitHeld=async count=>{for(let i=0;i<200&&held.length<count;i++)await page.waitForTimeout(5);assert(held.length>=count,'expected intercepted request '+count);};
 assert.equal((await page.goto(origin+'/branch-dependencies')).status(),200);
 await page.waitForFunction(()=>globalThis.gooseSolid?.accepted===true);
 assert.deepEqual(await page.locator('strong').allTextContents(),['true','1','20','10']);
 assert.equal(await page.evaluate(()=>gooseSolid.tasks.trace.length),0);
 assert.deepEqual(await (await page.request.get(origin+'/branch-dependencies.wasm')).body(),readFileSync(path.join(root,'build/public/branch-dependencies.wasm')));
 passed.add('completed-resumption');checks.push({engine:name,check:'Native selected-branch SSR resumes matching Wasm without fetching'});
 await page.route(origin+'/compiled-async/input/*',route=>{held.push(route);});
 await page.getByRole('button',{name:'Change right',exact:true}).click();await page.waitForFunction(()=>document.querySelectorAll('strong')[2]?.textContent==='21');
 assert.equal(held.length,0);
 await page.getByRole('button',{name:'Change left',exact:true}).click();await page.waitForFunction(()=>gooseSolid.tasks.trace.length===1);
 await waitHeld(1);
 await page.getByRole('button',{name:'Change right',exact:true}).click();await page.waitForTimeout(20);
 assert.equal(held.length,1);assert.equal(await page.evaluate(()=>Boolean(gooseSolid.tasks.trace[0].cancelled)),false);
 assert.deepEqual(await page.locator('strong').allTextContents(),['true','1','21','10']);
 await held[0].fulfill({status:200,body:'2'});await page.waitForFunction(()=>gooseSolid.exports.status()===2);
 assert.deepEqual(await page.locator('strong').allTextContents(),['true','2','22','20']);
 passed.add('inactive-request-retention');checks.push({engine:name,check:'Inactive edits start no fetch and retain the same in-flight request with coherent publication'});
 await page.getByRole('button',{name:'Change left',exact:true}).click();await page.waitForFunction(()=>gooseSolid.tasks.trace.length===2);
 await waitHeld(2);await page.getByRole('button',{name:'Switch branch',exact:true}).click();await page.waitForFunction(()=>gooseSolid.tasks.trace.length===3&&gooseSolid.tasks.trace[1].cancelled===true);
 await waitHeld(3);
 await held[2].fulfill({status:200,body:'22'});await page.waitForFunction(()=>gooseSolid.exports.status()===2);
 assert.deepEqual(await page.locator('strong').allTextContents(),['false','3','22','2200']);
 passed.add('branch-cancellation');checks.push({engine:name,check:'Switching branches cancels old browser I/O and publishes only the newly selected result'});
 await page.unrouteAll({behavior:'ignoreErrors'});
 if(!runtimeOnly){
 await page.goto(origin+'/examples/branch-dependencies');await page.waitForFunction(()=>globalThis.gooseSolid?.accepted===true);
 const files=JSON.parse(readFileSync(path.join(root,'examples/branch_dependencies/app.json'))).exampleFiles;
 for(const[file,index]of files.map((x,i)=>[x,i])){await page.getByRole('button',{name:file,exact:true}).click();assert.equal(await page.locator('#example-file-panel-'+index+' pre code').textContent(),readFileSync(path.join(root,'examples/branch_dependencies',file),'utf8'));}
 await page.goto(origin+'/learn/concepts/async');assert.equal(await page.locator('[data-example-player="ExampleBranchDependenciesSource"]').count(),1);
 passed.add('source-publication');checks.push({engine:name,check:'Five source tabs match authored files and Learn embeds the same actual component player'});
 }
 passed.add(name+'-branch-controls');assert.deepEqual(errors,[]);
 }finally{await browser.close();}
}
if(!runtimeOnly)writeProfileEvidence(root,captured,[...passed],['build/branch-dependencies/branch_model_tasks.goose','build/branch-dependencies/branch_model_owner.goose','build/branch-dependencies/branch_support.goose','build/branch-dependencies/branch_server.goose','build/branch-dependencies/conformance','build/branch-dependencies/conformance.wasm','build/branch-dependencies/native-output.txt','build/branch-dependencies/checks.json','build/branch-dependencies/wasm-checks.json']);
writeFileSync(path.join(root,'build/branch-dependencies/browser-checks.json'),JSON.stringify({checks,fullSuiteRun:false,benchmarksRun:false},null,2)+'\n');
console.log(checks.length,'selected-branch browser observations passed');

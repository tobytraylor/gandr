import assert from 'node:assert/strict';
import {spawn} from 'node:child_process';
import {existsSync,readdirSync,writeFileSync} from 'node:fs';
import path from 'node:path';import os from 'node:os';
import {chromium,firefox} from 'playwright';
const out='build/server-boundary-asan',origin='http://127.0.0.1:5590',checks=[];
function executable(name,type){if(existsSync(type.executablePath()))return type.executablePath();const cache=path.join(os.homedir(),'.cache/ms-playwright');for(const d of readdirSync(cache).filter(x=>x.startsWith(name==='chromium'?'chromium_headless_shell-':'firefox-')).sort((a,b)=>b.localeCompare(a,undefined,{numeric:true}))){const f=path.join(cache,d,name==='chromium'?'chrome-headless-shell-linux64/chrome-headless-shell':'firefox/firefox');if(existsSync(f))return f;}}
for(const[name,type]of [['chromium',chromium],['firefox',firefox]]){
 let log='';const server=spawn(out+'/dashboard',['5590'],{cwd:process.cwd(),env:{...process.env,ASAN_OPTIONS:'detect_leaks=0:halt_on_error=1',UBSAN_OPTIONS:'halt_on_error=1:print_stacktrace=1'},stdio:['ignore','pipe','pipe']});server.stdout.on('data',b=>log+=b);server.stderr.on('data',b=>log+=b);let browser;
 try{
  let healthy=false;for(let i=0;i<300;i++){if(server.exitCode!==null)throw Error(log);try{if((await fetch(origin+'/health')).ok){healthy=true;break;}}catch{}await new Promise(r=>setTimeout(r,10));}assert(healthy,log);
  browser=await type.launch({headless:true,executablePath:executable(name,type)});const page=await browser.newPage();const errors=[];page.on('pageerror',e=>errors.push(String(e)));
  await page.goto(origin+'/apps/dashboard/');await page.waitForFunction(()=>globalThis.gooseSolid?.accepted);assert.equal(await page.evaluate(()=>gooseSolid.tasks.trace.length),0);checks.push(name+': sanitized native SSR resumes without refetch');
  await page.getByRole('button',{name:'Adjust locally',exact:true}).click();await page.getByRole('button',{name:'Update other panels',exact:true}).click();await page.waitForFunction(()=>gooseSolid.exports.read(4)===126n&&gooseSolid.exports.read(5)===166n&&gooseSolid.exports.read(6)===206n);assert.equal(await page.evaluate(()=>gooseSolid.exports.read(3)),1n);checks.push(name+': six real RPC/backend calls publish coherently while local state survives');
  await page.getByRole('button',{name:'Fail revenue',exact:true}).click();await page.getByRole('alert').waitFor();await page.getByRole('button',{name:'Try again',exact:true}).click();await page.waitForFunction(()=>gooseSolid.tasks.pending()===0);await page.getByRole('button',{name:'Restore revenue',exact:true}).click();await page.getByRole('alert').waitFor({state:'detached'});assert.equal(await page.evaluate(()=>gooseSolid.exports.read(3)),1n);checks.push(name+': sanitized failure/retry/repair retains owned state');
  await page.getByRole('searchbox',{name:'Metric name',exact:true}).fill('orders');await page.waitForFunction(()=>gooseSolid.exports.read(8)===30n);checks.push(name+': sanitized native string RPC lookup');
  await page.goto(origin+'/apps/dashboard/error');await page.waitForFunction(()=>globalThis.gooseSolid?.accepted);assert.equal(await page.getByRole('alert').count(),1);assert.equal(await page.evaluate(()=>gooseSolid.tasks.trace.length),0);assert.deepEqual(errors,[]);checks.push(name+': sanitized completed-error native image resumes without new work');
 }finally{if(browser)await browser.close();if(server.exitCode===null){server.kill('SIGTERM');await new Promise(resolve=>server.once('exit',resolve));}writeFileSync(out+'/'+name+'.log',log);assert.equal(server.exitCode,0,log);assert(!/AddressSanitizer|runtime error:/.test(log),log);}
}
writeFileSync(out+'/checks.json',JSON.stringify({checks,asan:true,ubsan:true,leakSanitizer:false,fullSuiteRun:false},null,2)+'\n');console.log(checks.length+' sanitized native dashboard HTTP/browser checks passed');

import assert from 'node:assert/strict';
import {spawn} from 'node:child_process';
import {readFileSync,writeFileSync,existsSync,readdirSync,mkdirSync} from 'node:fs';
import path from 'node:path';
import os from 'node:os';
import {createHash} from 'node:crypto';
import {chromium,firefox} from 'playwright';
const root=process.cwd();
const bundle=path.resolve(process.argv[2]??'build/dist');
const ports=JSON.parse(readFileSync(path.join(root,'config/ports.json')));
const port=ports.development.alternate,origin=`http://127.0.0.1:${port}`;
try {await fetch(origin+'/health');throw Error('reserved staging port is occupied');}catch(e){if(e.message==='reserved staging port is occupied')throw e;}
const server=spawn(path.join(bundle,'run'),[String(port)],{cwd:'/tmp',stdio:['ignore','pipe','pipe']});
let log='';server.stdout.on('data',b=>log+=b);server.stderr.on('data',b=>log+=b);
function executable(name,type){
 if(existsSync(type.executablePath()))return type.executablePath();
 const cache=path.join(os.homedir(),'.cache/ms-playwright');
 for(const entry of readdirSync(cache).sort().reverse()){
  if(!entry.startsWith(name==='chromium'?'chromium_headless_shell-':'firefox-'))continue;
  const p=path.join(cache,entry,name==='chromium'?'chrome-headless-shell-linux64/chrome-headless-shell':'firefox/firefox');if(existsSync(p))return p;
 }
 throw Error(`missing ${name}`);
}
const checks=[];
try{
 let ready=false;
 for(let i=0;i<100;i++){assert.equal(server.exitCode,null,log);try{ready=(await fetch(origin+'/health')).ok;}catch{}if(ready)break;await new Promise(r=>setTimeout(r,50));}assert(ready,log);
 for(const[name,type]of[['chromium',chromium],['firefox',firefox]]){
  const browser=await type.launch({headless:true,executablePath:executable(name,type)});
  try{
   const page=await browser.newPage();const errors=[];page.on('pageerror',e=>errors.push(String(e)));
   const response=await page.goto(origin+'/');assert.equal(response.status(),200);await page.waitForFunction(()=>globalThis.gooseSolid?.accepted);
   assert.deepEqual(await page.evaluate(()=>({copies:gooseSolid.metrics.copies,text:gooseSolid.metrics.textWrites.length,attrs:gooseSolid.metrics.attributeWrites.length})),{copies:1,text:0,attrs:0});
   await page.locator('.live-preview > div > button:first-of-type').click();await page.locator('.live-preview > div > button:first-of-type').click();
   await page.waitForFunction(()=>document.querySelector('.live-preview > div > div > span:first-child')?.textContent==='2');
   assert.equal(await page.locator('.live-preview > div > div > span:nth-child(2) > strong').innerText(),'4');
   await page.locator('.live-preview > div > button:last-of-type').click();await page.waitForFunction(()=>document.querySelector('.live-preview > div > div > span:first-child')?.textContent==='0');
   checks.push({browser:name,check:'native resumption without initial writes; counter/memo/reset'});
   for(const route of ['/learn','/reference/effect']){
    const r=await page.goto(origin+route);assert.equal(r.status(),200);await page.waitForFunction(()=>globalThis.gooseSolid?.accepted);assert(await page.locator('main').count());assert.equal(await page.locator('script#solid-state').count(),1);checks.push({browser:name,route,check:'documentation layout and source/player state resume'});
   }
   assert.deepEqual(errors,[]);await page.close();
  }finally{await browser.close();}
 }
 const out=path.join(root,'build/static-html-dec17');mkdirSync(out,{recursive:true});writeFileSync(path.join(out,'browser-checks.json'),JSON.stringify({bundleManifestSha256:createHash('sha256').update(readFileSync(path.join(bundle,'manifest.json'))).digest('hex'),checks,port,fullSuiteRun:false},null,2)+'\n');console.log('PASS static HTML bundle: six Chromium/Firefox landing/docs checks');
}finally{
 if(server.exitCode===null){server.kill('SIGTERM');await new Promise(resolve=>server.once('exit',resolve));}
}

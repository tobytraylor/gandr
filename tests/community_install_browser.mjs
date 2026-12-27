import assert from 'node:assert/strict';
import {readFileSync,writeFileSync,existsSync,readdirSync} from 'node:fs';
import {spawn} from 'node:child_process';
import path from 'node:path';import os from 'node:os';
import {chromium,firefox} from 'playwright';
const output=path.resolve(process.env.GANDR_COMMUNITY_TEST_OUT||'build/community-adoption');
const proof=JSON.parse(readFileSync(path.join(output,'installed-checks.json'),'utf8'));
const config=JSON.parse(readFileSync('config/ports.json','utf8'));const port=config.development.alternate;
function executable(name,type){if(existsSync(type.executablePath()))return type.executablePath();const cache=path.join(os.homedir(),'.cache/ms-playwright');for(const entry of readdirSync(cache).filter(x=>x.startsWith(name==='chromium'?'chromium_headless_shell-':'firefox-')).sort().reverse()){const file=path.join(cache,entry,name==='chromium'?'chrome-headless-shell-linux64/chrome-headless-shell':'firefox/firefox');if(existsSync(file))return file;}throw Error('Missing browser '+name);}
const checks=[];
for(const project of ['minimal','utf8','site']){
 let output='';const server=spawn(path.join(proof.bundle,'gandr'),['dev',proof[project]],{cwd:proof.work,env:{...process.env,PATH:path.join(proof.work,'prerequisites')},stdio:['ignore','pipe','pipe']});server.stdout.on('data',b=>output+=b);server.stderr.on('data',b=>output+=b);
 try{
  for(const[name,type]of[['chromium',chromium],['firefox',firefox]]){
   const browser=await type.launch({headless:true,executablePath:executable(name,type)});
   try{
    const page=await browser.newPage();const errors=[];page.on('pageerror',e=>errors.push(String(e)));
    let response;
    for(let attempt=0;attempt<60;attempt++){
     assert.equal(server.exitCode,null,output);
     try{response=await page.goto(`http://127.0.0.1:${port}/`,{waitUntil:'domcontentloaded',timeout:500});break;}catch{await new Promise(r=>setTimeout(r,100));}
    }
    assert(response&&response.status()===200,output);
    if(project!=='site')await page.waitForFunction(()=>globalThis.gooseSolid?.accepted===true);
    if(project==='minimal'){
     await page.getByRole('button').click();await page.waitForFunction(()=>document.querySelector('button')?.textContent.includes('Count: 3'));
     assert.match(await page.getByRole('button').innerText(),/Doubled:\s*6/);
    }else if(project==='utf8'){
     assert.equal(await page.locator('p').innerText(),'café 🦢');await page.getByRole('button',{name:'Change'}).click();await page.waitForFunction(()=>document.querySelector('p')?.textContent==='世界');
    }else{
     await page.goto(`http://127.0.0.1:${port}/counter`);await page.waitForFunction(()=>globalThis.gooseSolid?.accepted===true);
     assert.equal(await page.locator('[data-count]').innerText(),'0');await page.getByRole('button',{name:'Increment'}).click();await page.waitForFunction(()=>document.querySelector('[data-count]')?.textContent==='1');
     assert.equal((await page.request.get(`http://127.0.0.1:${port}/learn/article`)).status(),200);
    }
    assert.deepEqual(errors,[]);checks.push({project,engine:name,browserVersion:browser.version(),headless:true,status:'passed'});console.log('PASS installed browser',project,name);
   }finally{await browser.close();}
  }
 }finally{
  if(server.exitCode===null){server.kill('SIGTERM');await new Promise(r=>server.once('exit',r));}
 }
}
writeFileSync(path.join(output,'installed-browser-checks.json'),JSON.stringify({checks,fullSuiteRun:false},null,2)+'\n');
console.log('Installed CLI dev and real browser controls:',checks.length,'checks passed');

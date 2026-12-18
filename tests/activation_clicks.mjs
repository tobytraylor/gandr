import assert from 'node:assert/strict';
import {readFileSync, existsSync, readdirSync} from 'node:fs';
import {spawn} from 'node:child_process';
import os from 'node:os';
import path from 'node:path';
import {chromium, firefox} from 'playwright';

const root=path.resolve('.'); const port=5590;
function executable(name,type){if(existsSync(type.executablePath()))return type.executablePath();const cache=path.join(os.homedir(),'.cache/ms-playwright');for(const d of readdirSync(cache).filter(x=>x.startsWith(name==='chromium'?'chromium_headless_shell-':'firefox-')).sort().reverse()){const f=path.join(cache,d,name==='chromium'?'chrome-headless-shell-linux64/chrome-headless-shell':'firefox/firefox');if(existsSync(f))return f;}throw Error(`Missing ${name}`);}
const appDir=path.join(root,'build/activation-consumer/build/gandr'); const app=path.join(appDir,'native');assert(existsSync(app));
const server=spawn(app,[String(port)],{cwd:appDir,stdio:['ignore','pipe','pipe']});
const checks=[];
try {
  for(const [name,type] of [['chromium',chromium],['firefox',firefox]]){
    const browser=await type.launch({headless:true,executablePath:executable(name,type)});
    try {
      const page=await browser.newPage(); let release;
      const wasm=readFileSync(path.join(appDir,'app.wasm'));
      await page.route('**/app.wasm',route=>new Promise(resolve=>{release=async()=>{await route.fulfill({status:200,contentType:'application/wasm',body:wasm});resolve();};}));
      await page.goto(`http://127.0.0.1:${port}/`,{waitUntil:'domcontentloaded'});
      const button=page.getByRole('button'); await page.waitForFunction(()=>document.querySelector('button')?.textContent.includes('Count: 2'));
      assert.equal(await page.locator('#solid-state').getAttribute('data-gs-replay-clicks'),'1');
      for(let i=0;i<3;i++)await button.click();
      assert.match(await button.innerText(),/Count:\s*2/);
      await release();
      await page.waitForFunction(()=>document.querySelector('button')?.textContent.includes('Count: 5'),null,{timeout:5000});
      assert.match(await button.innerText(),/Doubled:\s*10/);
      checks.push({browser:name,status:'passed',queuedClicks:3,result:'2→5'});
    } finally { await browser.close(); }
  }
} finally { server.kill('SIGTERM'); await new Promise(resolve=>server.once('exit',resolve)); }
console.log(`${checks.length} activation click replay checks passed`,JSON.stringify(checks));

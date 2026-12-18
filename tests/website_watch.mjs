// Run against a native watcher consuming a private exported website source tree.
// Edits are restored; the test never changes the authored checkout.
import assert from 'node:assert/strict';
import {chromium,firefox} from 'playwright';
import {readFileSync,writeFileSync,existsSync,readdirSync,unlinkSync,realpathSync,mkdirSync,statSync} from 'node:fs';
import path from 'node:path';import os from 'node:os';import {fileURLToPath} from 'node:url';
import {testPort} from './ports.mjs';
const root=fileURLToPath(new URL('../',import.meta.url));
assert(process.env.GANDR_WATCH_ROOT,'Set GANDR_WATCH_ROOT to the private exported website project');
const project=realpathSync(process.env.GANDR_WATCH_ROOT),relative=path.relative(path.join(root,'build'),project);
assert(relative&&!relative.startsWith('..')&&!path.isAbsolute(relative),'Refusing to mutate authored checkout');
const origin=process.env.GANDR_SITE_ORIGIN??'http://127.0.0.1:5590';testPort(new URL(origin).port,5590);
const watchLog=process.env.GANDR_WATCH_LOG??path.join(root,'build/website-dev/compiler.log');
const css=path.join(project,'website/site.css'),doc=path.join(project,'docs/reference/signal.md'),probe=path.join(project,'website/routes/watch-probe.gsx');
assert(!existsSync(probe),'Refusing to replace an existing route');
const cssBefore=readFileSync(css),docBefore=readFileSync(doc),checks=[],browsers=[],pages=[];
const revision=async()=>{try{const r=await fetch(origin+'/__gandr_dev/build-revision');return r.ok?await r.text():null;}catch{return null;}};
const pause=ms=>new Promise(r=>setTimeout(r,ms));
async function until(fn,label){for(let i=0;i<1200;i++){if(await fn())return;await pause(100);}throw Error('Timeout: '+label);}
function executable(name,type){if(existsSync(type.executablePath()))return type.executablePath();for(const d of readdirSync(path.join(os.homedir(),'.cache/ms-playwright')).sort().reverse()){if(!d.startsWith(name==='chromium'?'chromium_headless_shell-':'firefox-'))continue;const p=path.join(os.homedir(),'.cache/ms-playwright',d,name==='chromium'?'chrome-headless-shell-linux64/chrome-headless-shell':'firefox/firefox');if(existsSync(p))return p;}throw Error('missing browser');}
try{
 await until(async()=>Boolean(await revision()),'initial native watcher');
 const original=await revision();
 for(const[name,type]of[['chromium',chromium],['firefox',firefox]]){
  const browser=await type.launch({headless:true,executablePath:executable(name,type)});browsers.push(browser);
  const page=await browser.newPage();pages.push(page);await page.goto(origin);await page.waitForFunction(()=>globalThis.gooseSolid?.accepted);
  await page.locator('.live-preview > div > button:first-of-type').click();
  await page.waitForFunction(()=>document.querySelector('.live-preview > div > div > span:first-child')?.textContent==='1');
  await page.evaluate(()=>window.originalCounter=document.querySelector('.live-preview'));
 }
 writeFileSync(css,Buffer.concat([cssBefore,Buffer.from('\n:root { --gandr-watch-proof: shared; }\n')]));
 for(const page of pages){await page.waitForFunction(()=>getComputedStyle(document.documentElement).getPropertyValue('--gandr-watch-proof').trim()==='shared',{},{timeout:60000});assert(await page.evaluate(()=>window.originalCounter===document.querySelector('.live-preview')));assert.equal(await page.locator('.live-preview > div > div > span:first-child').textContent(),'1');}
 assert.equal(await revision(),original);checks.push('CSS refresh preserves DOM and state in Chromium and Firefox');
 for(const page of pages)await page.goto(origin+'/reference/signal');
 const plan=JSON.parse(readFileSync(path.join(project,'build/gandr/plan.json'))),other=plan.routes.find(r=>r.path==='/');
 const otherFile=path.join(project,'build/gandr',other.module,other.module+'.goose'),otherBefore=readFileSync(otherFile),otherTime=statSync(otherFile).mtimeMs;
 const marker='This edit travels through the ordinary Gandr build watcher.';
 writeFileSync(doc,Buffer.concat([docBefore,Buffer.from('\n'+marker+'\n')]));
 await until(async()=>{const r=await revision();return r&&r!==original;},'Markdown publication');
 for(const page of pages){await page.waitForFunction(marker=>document.querySelector('.docs-content')?.textContent.includes(marker),marker,{timeout:60000});await page.waitForFunction(()=>globalThis.gooseSolid?.accepted);}
 assert(readFileSync(otherFile).equals(otherBefore));assert.equal(statSync(otherFile).mtimeMs,otherTime);checks.push('Markdown update reloads both browsers and reuses unrelated page code');
 const source=await fetch(origin+'/source/page/reference/signal');assert.equal(source.status,200);assert((await source.text()).includes(marker));checks.push('Source contains updated actual Markdown');
 const good=await revision(),offset=readFileSync(watchLog).length;
 writeFileSync(probe,'fn Page() { return (<main>Broken</p>); }\n');
 await until(()=>readFileSync(watchLog).subarray(offset).toString().includes('rebuild failed; retaining current server'),'failed build');
 assert.equal(await revision(),good);for(const page of pages)assert((await page.locator('.docs-content').innerText()).includes(marker));checks.push('Syntax failure retains the last successful server and revision');
 writeFileSync(probe,'fn Page() { return <h1>A newly discovered watched page</h1>; }\n');
 await until(async()=>{const r=await revision();return r&&r!==good;},'repaired route');
 let response=await fetch(origin+'/watch-probe');assert.equal(response.status,200);assert((await response.text()).includes('A newly discovered watched page'));checks.push('Repair discovers and publishes a new route');
 const added=await revision();unlinkSync(probe);
 await until(async()=>{const r=await revision();return r&&r!==added;},'deleted route');assert.equal((await fetch(origin+'/watch-probe')).status,404);checks.push('Deleted route returns 404');
 writeFileSync(css,cssBefore);writeFileSync(doc,docBefore);
 await until(async()=>{try{return !(await(await fetch(origin+'/reference/signal')).text()).includes(marker);}catch{return false;}},'restored Markdown');
 mkdirSync(path.join(root,'build/native-build-optimization'),{recursive:true});
 writeFileSync(path.join(root,'build/native-build-optimization/website-watch-report.json'),JSON.stringify({checks,engines:['chromium','firefox'],compiler:'normal gandr dev --watch',fullSuiteRun:false},null,2)+'\n');console.log('PASS',checks.length,'shared website watch checks');
}finally{for(const browser of browsers)await browser.close();writeFileSync(css,cssBefore);writeFileSync(doc,docBefore);if(existsSync(probe))unlinkSync(probe);}

// Run under the shared with-gpu-lock.sh wrapper. Functional software-WebGL
// checks only: no hardware GPU, battery, or benchmark performance claim.
import assert from 'node:assert/strict';
import {chromium} from 'playwright';
import {existsSync, readdirSync, readFileSync, mkdirSync, writeFileSync} from 'node:fs';
import {createHash} from 'node:crypto';
import path from 'node:path';
import os from 'node:os';
import {testPort} from './ports.mjs';
const origin=process.env.GANDR_SITE_ORIGIN||'http://127.0.0.1:5575';
testPort(new URL(origin).port,5575);
let executable=chromium.executablePath();
if(!existsSync(executable)){
  const cache=path.join(os.homedir(),'.cache/ms-playwright');
  for(const folder of readdirSync(cache).filter(x=>x.startsWith('chromium_headless_shell-')).sort().reverse()){
    const candidate=path.join(cache,folder,'chrome-headless-shell-linux64/chrome-headless-shell');
    if(existsSync(candidate)){executable=candidate;break;}
  }
}
const browser=await chromium.launch({headless:true,executablePath:executable,args:['--use-angle=swiftshader','--enable-unsafe-swiftshader']});
const out='build/graphics-site';mkdirSync(out,{recursive:true});const checks=[];
try{
  const page=await browser.newPage({viewport:{width:1440,height:1000}}),errors=[];
  page.on('pageerror',e=>errors.push(e.message));
  const manifest=JSON.parse(readFileSync('website/public/graphics/upstream.json','utf8'));
  for(const [file,metadata] of Object.entries(manifest.files)){
    const response=await page.request.get(origin+'/graphics/'+file);
    assert.equal(response.status(),200,file);
    const bytes=await response.body();assert.equal(bytes.length,metadata.bytes,file);
    assert.equal(createHash('sha256').update(bytes).digest('hex'),metadata.sha256,file);
    if(file.endsWith('.js'))assert(response.headers()['content-type'].includes('javascript'));
  }
  checks.push('seven exact effect/vendor assets served, including 1.4 MB JavaScript module');
  await page.goto(origin);await page.waitForSelector('#hero-reactions[data-graphics-state="ready"] canvas');
  await page.waitForSelector('#site-reactions[data-graphics-state="ready"] canvas');
  await page.waitForFunction(()=>globalThis.gooseSolid?.accepted===true);
  const hero=page.locator('#hero-reactions canvas');
  const first=await hero.screenshot();await page.waitForTimeout(700);const second=await hero.screenshot();
  assert.notEqual(createHash('sha256').update(first).digest('hex'),createHash('sha256').update(second).digest('hex'),'hero actually animates');
  writeFileSync(out+'/hero.png',second);
  const geometry=await page.evaluate(()=>{const logo=document.querySelector('.hero-logo').getBoundingClientRect(),header=document.querySelector('.site-header').getBoundingClientRect(),code=document.querySelector('.showcase').getBoundingClientRect(),copy=document.querySelector('.hero-copy').getBoundingClientRect();return {logoTop:logo.top,headerTop:header.top,codeTop:code.top,copyTop:copy.top,peek:(innerHeight-code.top)/code.height,mask:getComputedStyle(document.querySelector('.hero-brand'),'::before').backdropFilter};});
  assert(Math.abs(geometry.logoTop-geometry.headerTop)<2,JSON.stringify(geometry));
  assert(Math.abs(geometry.codeTop-geometry.copyTop)<2,JSON.stringify(geometry));
  await page.screenshot({path:out+'/landing-desktop.png'});checks.push({check:'moving hero, raised masked logo, normal-flow intro and preview',geometry});
  await page.locator('.live-preview').getByRole('button',{name:'+1',exact:true}).click();
  await page.waitForFunction(()=>document.querySelector('.live-preview strong')?.textContent==='2');checks.push('foreground counter remains interactive');
  await page.goto(origin+'/learn');await page.waitForSelector('#site-reactions[data-graphics-state="ready"] canvas');
  assert.equal(await page.locator('#hero-reactions canvas').count(),0);
  const background=page.locator('#site-reactions canvas');const before=await background.screenshot();await page.waitForTimeout(800);const after=await background.screenshot();
  assert.notEqual(createHash('sha256').update(before).digest('hex'),createHash('sha256').update(after).digest('hex'),'quiet background actually animates');
  await page.screenshot({path:out+'/learn-desktop.png'});
  await page.evaluate(()=>{window.__savedBackground=document.querySelector('#site-reactions canvas');});
  await page.locator('.nav-links a[href="/reference"]').click();await page.waitForURL(origin+'/reference');
  assert(await page.evaluate(()=>window.__savedBackground===document.querySelector('#site-reactions canvas')),'background retained across document navigation');
  assert.equal(await page.locator('#site-reactions canvas').count(),1);checks.push('quiet animated background retained across Learn/Reference navigation');
  await page.setViewportSize({width:390,height:844});await page.goto(origin);await page.waitForSelector('#hero-reactions[data-graphics-state="ready"] canvas');
  assert(await page.evaluate(()=>document.documentElement.scrollWidth<=innerWidth));
  await page.screenshot({path:out+'/landing-mobile.png'});checks.push('mobile hero renders without horizontal overflow');
  const reduced=await browser.newPage({viewport:{width:1440,height:1000},reducedMotion:'reduce'});
  await reduced.goto(origin);await reduced.waitForSelector('#hero-reactions[data-graphics-state="ready"] canvas');await reduced.waitForTimeout(500);
  const still=await reduced.locator('#hero-reactions canvas').screenshot();await reduced.waitForTimeout(600);const stillAfter=await reduced.locator('#hero-reactions canvas').screenshot();
  assert.equal(createHash('sha256').update(still).digest('hex'),createHash('sha256').update(stillAfter).digest('hex'));await reduced.close();checks.push('reduced-motion hero remains static');
  const fallback=await browser.newPage({viewport:{width:1440,height:1000}});const fallbackErrors=[];fallback.on('pageerror',e=>fallbackErrors.push(e.message));
  await fallback.addInitScript(()=>{const original=HTMLCanvasElement.prototype.getContext;HTMLCanvasElement.prototype.getContext=function(type,...args){return type==='webgl2'||type==='webgl'?null:original.call(this,type,...args);};});
  await fallback.goto(origin);await fallback.waitForSelector('#hero-reactions[data-graphics-state="unavailable"]',{state:'attached'});await fallback.waitForFunction(()=>globalThis.gooseSolid?.accepted===true);
  await fallback.locator('.live-preview').getByRole('button',{name:'+1',exact:true}).click();await fallback.waitForFunction(()=>document.querySelector('.live-preview strong')?.textContent==='2');assert.deepEqual(fallbackErrors,[]);await fallback.close();checks.push('no-WebGL fallback preserves readable content and working counter');
  assert.deepEqual(errors,[]);
  writeFileSync(out+'/browser-proof.json',JSON.stringify({origin,renderer:'Chromium software WebGL2',checks,fullSuiteRun:false,hardwareQualified:false},null,2));
  console.log(`PASS ${checks.length} graphics integration checks`);
}finally{await browser.close();}

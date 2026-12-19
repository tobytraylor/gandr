// Exercise the real hot-reload script without compiling an application.
import assert from 'node:assert/strict';
import {readFileSync,existsSync,readdirSync,mkdirSync,writeFileSync} from 'node:fs';
import os from 'node:os';
import path from 'node:path';
import {chromium,firefox} from 'playwright';
const script=readFileSync(new URL('../packages/browser/dev-css.js',import.meta.url),'utf8');
function executable(name,type){
  if(existsSync(type.executablePath()))return type.executablePath();
  for(const dir of readdirSync(path.join(os.homedir(),'.cache/ms-playwright')).sort().reverse()){
    if(!dir.startsWith(name==='chromium'?'chromium_headless_shell-':'firefox-'))continue;
    const file=path.join(os.homedir(),'.cache/ms-playwright',dir,name==='chromium'?'chrome-headless-shell-linux64/chrome-headless-shell':'firefox/firefox');
    if(existsSync(file))return file;
  }
  throw Error(`Missing ${name}`);
}
const reports=[];
for(const [name,type] of [['chromium',chromium],['firefox',firefox]]){
  const browser=await type.launch({headless:true,executablePath:executable(name,type)});
  try{
    const page=await browser.newPage(),errors=[];
    let revision='first',requests=0;
    page.on('pageerror',e=>errors.push(e.message));
    // Intercept all requests: no listener and no external network required.
    await page.route('http://127.0.0.1:5589/**',async route=>{
      const url=new URL(route.request().url());
      if(url.pathname==='/dev-css.js')return route.fulfill({contentType:'text/javascript',body:script});
      if(url.pathname==='/__gandr_dev/revision')return route.fulfill({body:revision});
      if(url.pathname==='/__gandr_dev/css'||url.pathname==='/initial.css'){
        if(url.pathname!=='/initial.css')requests++;
        return route.fulfill({contentType:'text/css',body:`body { --swap-proof: ${revision}; background: rgb(12, 34, 56); }`});
      }
      return route.fulfill({contentType:'text/html',body:'<!doctype html><html><head><link rel="stylesheet" href="/initial.css" data-gandr-dev-css="true"><style id="after-css">body { color: rgb(45, 67, 89); }</style><script type="module" src="/dev-css.js"></script></head><body><button>Retained</button></body></html>'});
    });
    await page.goto('http://127.0.0.1:5589/');
    await page.evaluate(()=>{
      window.retainedButton=document.querySelector('button');window.unstyledFrames=0;
      function sample(){if(getComputedStyle(document.body).backgroundColor!=='rgb(12, 34, 56)')window.unstyledFrames++;requestAnimationFrame(sample);}requestAnimationFrame(sample);
    });
    for(const next of ['first','second','third']){
      revision=next;
      await page.waitForFunction(value=>getComputedStyle(document.body).getPropertyValue('--swap-proof').trim()===value,next);
      await page.waitForTimeout(700);
      assert.equal(await page.locator('link[data-gandr-dev-css]').count(),1);
      assert(await page.evaluate(()=>retainedButton===document.querySelector('button')));
      assert(await page.evaluate(()=>document.querySelector('link[data-gandr-dev-css]').nextElementSibling?.id==='after-css'));
    }
    assert.equal(requests,3,'one stylesheet request per revision, no load-handler loop');
    assert.equal(await page.evaluate(()=>unstyledFrames),0,'CSS remains active between paints');
    assert.deepEqual(errors,[]);
    reports.push({engine:name,revisions:3,requests,unstyledFrames:0,retainedDom:true});
  }finally{await browser.close();}
}
mkdirSync('build/css-flicker',{recursive:true});
writeFileSync('build/css-flicker/report.json',JSON.stringify({reports},null,2)+'\n');
console.log(JSON.stringify({reports}));

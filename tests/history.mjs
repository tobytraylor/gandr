// History cache lifetime regression: preserve cached owners, dispose final exits.
import {ports} from './ports.mjs';
import assert from 'node:assert/strict';
import {spawn} from 'node:child_process';
import {readFileSync,writeFileSync,readdirSync,existsSync} from 'node:fs';
import {fileURLToPath} from 'node:url';
import path from 'node:path';import os from 'node:os';
import {chromium,firefox} from 'playwright';
const root=fileURLToPath(new URL('../',import.meta.url)),origin=`http://127.0.0.1:${ports.site}`;
const checks=[],engines=[];
const check=(name,engine,evidence={})=>{checks.push({name,engine,...evidence});console.log('PASS history:',engine,name);};
function executable(name,type){
 if(existsSync(type.executablePath()))return type.executablePath();
 const cache=path.join(os.homedir(),'.cache/ms-playwright');const prefix=name==='chromium'?'chromium_headless_shell-':'firefox-';
 return path.join(cache,readdirSync(cache).filter(d=>d.startsWith(prefix)).sort((a,b)=>b.localeCompare(a,undefined,{numeric:true}))[0],name==='chromium'?'chrome-headless-shell-linux64/chrome-headless-shell':'firefox/firefox');
}
const server=spawn(path.join(root,'build/reactor'),[String(ports.site)],{cwd:root,stdio:['ignore','pipe','pipe']});
let log='';server.stdout.on('data',b=>log+=b);server.stderr.on('data',b=>log+=b);
try{
 let ready=false;for(let i=0;i<100;i++){if(server.exitCode!==null)throw Error(log);try{ready=(await fetch(origin+'/health')).ok;}catch{}if(ready)break;await new Promise(r=>setTimeout(r,30));}assert(ready,log);
 for(const[name,type]of[['chromium',chromium],['firefox',firefox]]){
  const browser=await type.launch({headless:true,executablePath:executable(name,type),ignoreDefaultArgs:name==='chromium'?['--disable-back-forward-cache']:[]});
  engines.push({name,version:browser.version()});
  try{
   const context=await browser.newContext();const page=await context.newPage(),errors=[];
   page.on('pageerror',e=>errors.push(e.message));
   await context.addInitScript(()=>{window.historyShows=[];addEventListener('pageshow',e=>historyShows.push(e.persisted));});
   for(const route of ['/','/examples/markdown']){
    await page.goto(origin+route);await page.waitForFunction(()=>globalThis.gooseSolid?.accepted);
    await page.evaluate(()=>{window.savedRoot=document.querySelector('#solid-view');window.savedApp=gooseSolid;});
    for(let i=0;i<2;i++){
     await page.evaluate(()=>{dispatchEvent(new PageTransitionEvent('pagehide',{persisted:true}));dispatchEvent(new PageTransitionEvent('pageshow',{persisted:true}));});
     assert(await page.evaluate(()=>savedRoot===document.querySelector('#solid-view')&&savedApp===gooseSolid));
     if(route==='/'){
      await page.locator('.live-preview > div > button:first-of-type').click();await page.waitForFunction(n=>document.querySelector('.live-preview > div > div > span:first-child').textContent===String(n),i+1);
     }else{
      await page.locator(i%2?'#example-code':'#example-preview').click();
      assert.equal(await page.locator(i%2?'#example-code-panel':'#example-preview-panel').isVisible(),true);
     }
    }
    check(route+' keeps its original root, Wasm state and working controls through repeated persisted transitions',name);
    await page.evaluate(()=>dispatchEvent(new PageTransitionEvent('pagehide',{persisted:false})));
    assert.equal(await page.locator('#solid-view').count(),0);check(route+' still disposes on a final exit after cached transitions',name);
   }
   for(const[route,global,roots]of[['/customers','gooseCustomer',['#customer-view']],['/graph-customers','gooseGraph',['#graph-view','#probe-view']],['/async-signals','gooseSolid',['#solid-view']]]){
    await page.goto(origin+route);await page.waitForFunction(name=>globalThis[name]?.accepted,global);
    await page.evaluate(()=>dispatchEvent(new PageTransitionEvent('pagehide',{persisted:true})));
    for(const selector of roots)assert.equal(await page.locator(selector).count(),1);
    if(route==='/async-signals'){
     await page.getByRole('button',{name:'Next input',exact:true}).click();
     await page.waitForFunction(()=>document.querySelector('section > p:nth-of-type(1) > strong').textContent==='18');
     assert.equal(await page.locator('section > p:nth-of-type(4) > span').textContent(),'188');
    }else{
     await page.locator(route==='/customers'?'#customer-refresh':'#graph-refresh').click();
     await page.waitForFunction(selector=>!document.querySelector(selector).textContent,route==='/customers'?'#customer-error':'#graph-error');
    }
    check(route+' retains its owner and refresh capability for cached history',name);
    await page.evaluate(()=>dispatchEvent(new PageTransitionEvent('pagehide',{persisted:false})));
    for(const selector of roots)assert.equal(await page.locator(selector).count(),0);
    check(route+' retains normal final-exit DOM cleanup',name);
   }
   for(const[route,global]of[['/typed-tasks','gooseTasks'],['/regions','gooseRegions']]){
    await page.goto(origin+route);await page.waitForFunction(name=>!!globalThis[name],global);
    if(route==='/regions')await page.waitForFunction(()=>gooseRegions.app.exports.status()===2);
    const active=()=>page.evaluate(name=>{const app=globalThis[name].app||globalThis[name];return app.clock.run(()=>123);},global);
    await page.evaluate(()=>dispatchEvent(new PageTransitionEvent('pagehide',{persisted:true})));
    assert.equal(await active(),123);check(route+' keeps its task clock usable for cached history',name);
    await page.evaluate(()=>dispatchEvent(new PageTransitionEvent('pagehide',{persisted:false})));
    assert.equal(await active(),false);check(route+' still closes the task clock on a final exit',name);
   }
   // Real history traversal must work whether the browser restores a document or reloads it.
   const destinations=['/','/learn','/learn/routing','/source/page/learn/routing','/examples/markdown'];
   for(const route of destinations){await page.goto(origin+route);if(route==='/'||route.startsWith('/examples/'))await page.waitForFunction(()=>globalThis.gooseSolid?.accepted);}
   let cachedRestores=0;
   for(let round=0;round<2;round++){
    for(let i=destinations.length-2;i>=0;i--){
     await page.goBack({waitUntil:'commit'});
     // goBack can complete before a waitForURL listener is installed (notably
     // for a BFCache restore). Assert the committed URL synchronously instead
     // of racing a second navigation observer.
     assert.equal(page.url(),origin+destinations[i]);
     // `commit` is intentionally only a URL/navigation milestone. A BFCache
     // restore can report it before the restored document's layout is exposed;
     // wait for the actual visible page shell while still failing on a genuine
     // blank response.
     await page.waitForFunction(() => document.readyState === 'complete' &&
       !!document.querySelector('h1') &&
       document.querySelector('h1').getClientRects().length > 0 &&
       document.body.innerText.length > 100);
     if(destinations[i]==='/'){
      await page.waitForFunction(()=>globalThis.gooseSolid?.accepted&&!!document.querySelector('#solid-view'));
      const before=Number(await page.locator('.live-preview > div > div > span:first-child').textContent());await page.locator('.live-preview > div > button:first-of-type').click();
      await page.waitForFunction(n=>document.querySelector('.live-preview > div > div > span:first-child').textContent===String(n),before+1);
     }
     cachedRestores+=await page.evaluate(()=>historyShows.at(-1)===true?1:0);
    }
    for(let i=1;i<destinations.length;i++){
     await page.goForward({waitUntil:'commit'});assert.equal(page.url(),origin+destinations[i]);
     await page.waitForFunction(() => document.readyState === 'complete' &&
       !!document.querySelector('h1') &&
       document.querySelector('h1').getClientRects().length > 0 &&
       document.body.innerText.length > 100);
     if(destinations[i].startsWith('/examples/')){await page.waitForFunction(()=>globalThis.gooseSolid?.accepted);await page.locator('#example-preview').click();assert(await page.locator('#example-preview-panel').isVisible());await page.locator('#example-code').click();}
    }
   }
   check('two real Back/Forward sweeps remain visible and interactive across five pages',name,{cachedRestores,note:'Persisted-event tests above are deterministic even if automation reloads history entries.'});
   assert.deepEqual(errors,[]);check('history transitions produce no browser errors',name);
   await context.close();
  }finally{await browser.close();}
 }
}finally{server.kill('SIGTERM');await new Promise(resolve=>server.once('exit',resolve));}
writeFileSync(path.join(root,'results/history-checks.json'),JSON.stringify({date:new Date().toISOString(),checks,engines},null,2)+'\n');
console.log(checks.length+' history checks passed.');

import assert from 'node:assert/strict';
import {readFileSync,existsSync,readdirSync,writeFileSync} from 'node:fs';
import {chromium,firefox} from 'playwright';
import os from 'node:os';
import path from 'node:path';
const root=path.resolve(new URL('../',import.meta.url).pathname);
const out=path.join(root,'build/b012-number-input/async');
const html=readFileSync(path.join(out,'initial.html'),'utf8');
const state=readFileSync(path.join(out,'initial.bin')).toString('base64');
const wasm=readFileSync(path.join(out,'client.wasm'));
const assets=new Set(['/packages/browser/solid-bridge.js','/packages/browser/task-bridge.js','/packages/browser/stream-clock.js','/packages/browser/vendor/runtime.js','/packages/browser/vendor/memory.js','/packages/browser/vendor/float.js','/packages/browser/vendor/math.js']);
function executable(name,type) {
  if(existsSync(type.executablePath()))return type.executablePath();
  const cache=path.join(os.homedir(),'.cache/ms-playwright');
  for(const dir of readdirSync(cache).filter(x=>x.startsWith(name==='chromium'?'chromium_headless_shell-':'firefox-')).sort().reverse()) {
    const file=path.join(cache,dir,name==='chromium'?'chrome-headless-shell-linux64/chrome-headless-shell':'firefox/firefox');
    if(existsSync(file))return file;
  }
  throw Error(`missing ${name}`);
}
const engines=[];
for(const [name,type] of [['chromium',chromium],['firefox',firefox]]) {
  const browser=await type.launch({headless:true,executablePath:executable(name,type)});
  try {
    const page=await browser.newPage(); const errors=[];
    page.on('pageerror',e=>errors.push(String(e)));
    page.on('console',m=>{if(m.type()==='error')errors.push(m.text());});
    await page.route('http://127.0.0.1:5589/**',async route=>{
      const url=new URL(route.request().url());
      if(url.pathname==='/')return route.fulfill({contentType:'text/html',body:`<!doctype html><div id="solid-view">${html}</div><script type="module">import {createSolid} from '/packages/browser/solid-bridge.js';globalThis.numberPending=[];const module=await WebAssembly.compileStreaming(await fetch('/number-async.wasm'));const app=await createSolid(module,Uint8Array.from(atob('${state}'),c=>c.charCodeAt(0)),{fetch:(url,options)=>new Promise(resolve=>numberPending.push({url:String(url),options,resolve}))});app.bind();globalThis.numberApp=app;</script>`});
      if(url.pathname==='/favicon.ico')return route.fulfill({status:204});
      if(url.pathname==='/number-async.wasm')return route.fulfill({contentType:'application/wasm',body:wasm});
      if(assets.has(url.pathname))return route.fulfill({contentType:'text/javascript',body:readFileSync(path.join(root,url.pathname.slice(1)))});
      return route.fulfill({status:404});
    });
    await page.goto('http://127.0.0.1:5589/');
    await page.waitForFunction(()=>globalThis.numberApp?.accepted);
    const input=page.locator('input[type=number]');
    const waitText=async(index,text)=>page.waitForFunction(([i,value])=>document.querySelectorAll('#solid-view p')[i]?.textContent.trim()===value,[index,text]);
    assert.equal(await input.inputValue(),'2.50');
    await waitText(0,'Current: 2.50'); await waitText(1,'Submitted:'); await waitText(2,'Response: 0');
    await waitText(3,'Key:');
    assert.deepEqual(await page.evaluate(()=>[numberPending.length,numberApp.metrics.textWrites.length,numberApp.metrics.propertyWrites.length]),[0,0,0]);
    assert.deepEqual(await page.evaluate(()=>{const i=document.querySelector('input');return [i.required,i.min,i.max,i.step,i.checkValidity()]}),[true,'0','100','0.01',true]);
    await input.press('ArrowDown'); await waitText(3,'Key: ArrowDown');
    const stableBeforeInvalid=await page.evaluate(()=>({submitted:document.querySelectorAll('#solid-view p')[1].textContent,response:document.querySelectorAll('#solid-view p')[2].textContent,status:numberApp.exports.status(),pending:numberPending.length}));
    await input.fill(''); await waitText(0,'Current:');
    assert.equal(await page.evaluate(()=>document.querySelector('input').validity.valueMissing),true);
    await page.getByRole('button',{name:'Submit amount',exact:true}).click();
    assert.deepEqual(await page.evaluate(()=>({submitted:document.querySelectorAll('#solid-view p')[1].textContent,response:document.querySelectorAll('#solid-view p')[2].textContent,status:numberApp.exports.status(),pending:numberPending.length})),stableBeforeInvalid);
    await input.fill('-1'); await waitText(0,'Current: -1');
    assert.equal(await page.evaluate(()=>document.querySelector('input').validity.rangeUnderflow),true);
    await page.getByRole('button',{name:'Submit amount',exact:true}).click();
    assert.deepEqual(await page.evaluate(()=>({submitted:document.querySelectorAll('#solid-view p')[1].textContent,response:document.querySelectorAll('#solid-view p')[2].textContent,status:numberApp.exports.status(),pending:numberPending.length})),stableBeforeInvalid);
    await input.fill('101'); await waitText(0,'Current: 101');
    assert.equal(await page.evaluate(()=>document.querySelector('input').validity.rangeOverflow),true);
    await page.getByRole('button',{name:'Submit amount',exact:true}).click();
    assert.deepEqual(await page.evaluate(()=>({submitted:document.querySelectorAll('#solid-view p')[1].textContent,response:document.querySelectorAll('#solid-view p')[2].textContent,status:numberApp.exports.status(),pending:numberPending.length})),stableBeforeInvalid);
    await input.fill('3.251'); await waitText(0,'Current: 3.251');
    assert.equal(await page.evaluate(()=>document.querySelector('input').validity.stepMismatch),true);
    await page.getByRole('button',{name:'Submit amount',exact:true}).click();
    assert.deepEqual(await page.evaluate(()=>({submitted:document.querySelectorAll('#solid-view p')[1].textContent,response:document.querySelectorAll('#solid-view p')[2].textContent,status:numberApp.exports.status(),pending:numberPending.length})),stableBeforeInvalid);
    await input.fill('3.250'); await waitText(0,'Current: 3.250');
    assert.equal(await page.evaluate(()=>document.querySelector('input').checkValidity()),true);
    assert.equal(await page.evaluate(()=>numberPending.length),0);
    await page.getByRole('button',{name:'Submit amount',exact:true}).click();
    await page.waitForFunction(()=>numberPending.length===1);
    assert.match(await page.evaluate(()=>numberPending[0].url),/\/5$/);
    await waitText(1,'Submitted:'); await waitText(2,'Response: 0');
    assert.equal(await page.evaluate(()=>numberApp.exports.status()),1);
    await page.evaluate(()=>numberPending[0].resolve(new Response('5')));
    await waitText(1,'Submitted: 3.250'); await waitText(2,'Response: 5');
    assert.equal(await page.evaluate(()=>numberApp.exports.status()),2);
    await input.fill('7.25'); await waitText(0,'Current: 7.25');
    await page.getByRole('button',{name:'Submit amount',exact:true}).click();
    await page.waitForFunction(()=>numberPending.length===2);
    assert.match(await page.evaluate(()=>numberPending[1].url),/\/4$/);
    assert.deepEqual((await page.locator('#solid-view p').allTextContents()).slice(0,3),['Current: 7.25','Submitted: 3.250','Response: 5']);
    const writes=await page.evaluate(()=>numberApp.metrics.textWrites.length);
    await page.evaluate(()=>numberApp.dispose());
    const disposedDOM=await page.locator('body').innerHTML();
    assert.equal(await page.locator('#solid-view').count(),0,'dispose removes the owned view');
    assert.equal(await page.evaluate(()=>numberPending[1].options.signal.aborted),true);
    await page.evaluate(()=>numberPending[1].resolve(new Response('999')));
    await page.waitForTimeout(30);
    assert.equal(await page.evaluate(()=>numberApp.metrics.textWrites.length),writes);
    assert.equal(await page.locator('body').innerHTML(),disposedDOM);
    assert.deepEqual(errors,[]);
    engines.push({name,version:browser.version(),passed:true});
    console.log(`PASS ${name} async number strings, SSR no-refetch, captured submit, held result, coherent completion and disposal`);
  } finally {await browser.close();}
}
assert.equal(engines.length,2);
writeFileSync(path.join(root,'build/b012-number-input/async-browser.json'),JSON.stringify({engines,executedWasm:true,syntheticOrigin:'http://127.0.0.1:5589',listenersStarted:false},null,2)+'\n');

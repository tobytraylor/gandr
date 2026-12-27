import assert from 'node:assert/strict';
import {readFileSync,writeFileSync} from 'node:fs';
import path from 'node:path';
import {chromium} from 'playwright';
const root=process.cwd(),out=process.env.GANDR_ASYNC_ROWS_OUT||`${root}/build/async-collection-rows`,wasm=readFileSync(path.join(out,'app.wasm'));
const browser=await chromium.launch({headless:true});
try {
  const page=await browser.newPage();
  const errors=[];
  page.on('pageerror',e=>errors.push(String(e)));
  page.on('console',m=>{if(m.type()==='error')errors.push(m.text());});
  await page.route('http://127.0.0.1:5589/**',async route=>{
    const p=new URL(route.request().url()).pathname;
    if(p==='/')return route.fulfill({contentType:'text/html',body:'<!doctype html><main id="main"></main><script type="module">import {createCollection} from "/packages/browser/collection-bridge.js"; window.pending=[]; window.failures=[]; const module=await WebAssembly.compile(await (await fetch("/app.wasm")).arrayBuffer()); window.app=await createCollection(module,document.querySelector("#main"),{fetch:(url,options)=>new Promise((resolve,reject)=>window.pending.push({url,options,resolve,reject})),onError:error=>window.failures.push(String(error))}); window.ready=true;</script>'});
    if(p==='/app.wasm')return route.fulfill({contentType:'application/wasm',body:wasm});
    if(p==='/favicon.ico')return route.fulfill({status:204,body:''});
    if(p.startsWith('/packages/browser/'))return route.fulfill({contentType:'text/javascript',path:path.join(root,p)});
    return route.abort();
  });
  await page.goto('http://127.0.0.1:5589/'); await page.waitForFunction(()=>window.ready);
  const click=async id=>page.locator(`#${id}`).click();
  await click('add12'); await page.waitForFunction(()=>pending.length===2); await page.evaluate(()=>{window.rowNodes={1:document.querySelector('li[title="1"]'),2:document.querySelector('li[title="2"]')};}); assert.equal(await page.locator('.loading').count(),2); assert.equal(await page.locator('.loading').evaluateAll(ns=>ns.every(n=>n.hasAttribute('hidden'))),false); assert.equal(await page.locator('.result').allTextContents().then(xs=>xs.every(x=>x==='')),true); assert.equal(await page.locator('.result').evaluateAll(ns=>ns.every(n=>n.hasAttribute('hidden'))),true);
  const urls=await page.evaluate(()=>pending.map(x=>x.url)); assert.deepEqual(urls.map(x=>x.split('/').pop()),['1','2']);
  await page.evaluate(()=>pending[1].resolve(new Response('200'))); await page.waitForFunction(()=>document.querySelector('li[title="2"] .result')?.textContent==='200'); assert.equal(await page.locator('li[title="2"] .result').getAttribute('hidden'),null); assert.equal(await page.locator('li[title="2"] .loading').getAttribute('hidden')!==null,true);
  await click('reverse'); assert.deepEqual(await page.locator('li').evaluateAll(ns=>ns.map(n=>n.title)),['2','1']); assert.equal(await page.evaluate(()=>document.querySelector('li[title="2"]')===window.rowNodes[2] && document.querySelector('li[title="1"]')===window.rowNodes[1]),true); assert.equal(await page.evaluate(()=>pending.length),2);
  await click('rename2'); assert.equal(await page.locator('li[title="2"] span').first().textContent(),'22'); assert.equal(await page.evaluate(()=>pending.length),2);
  const old=await page.evaluate(()=>({token:window.app.trace[0].id,owner:window.app.trace[0].owner})); await click('remove1'); await page.waitForFunction(()=>pending[0].options.signal.aborted); assert.equal(await page.locator('li').count(),1);
  await click('reinsert1'); await page.waitForFunction(()=>pending.length===3);
  const freshView=await page.locator('li[title="1"]').innerHTML();
  const stale=await page.evaluate(({token})=>{
    const [owner,slot,generation,store]=token.split(':');
    return {
      completed:window.app.exports.completed(BigInt(owner),Number(slot),BigInt(generation),Number(store),200),
      continued:window.app.exports.continue_work(BigInt(owner))
    };
  },old);
  assert.equal(Boolean(stale.completed),false);assert.equal(Boolean(stale.continued),false); assert.equal(await page.evaluate(()=>window.app.pending()),1);
  await page.evaluate(()=>pending[0].resolve(new Response('999')));
  await page.waitForFunction(view=>window.app.pending()===1 && document.querySelector('li[title="1"]')?.innerHTML===view,freshView);
  assert.equal(await page.locator('li[title="1"] .loading').count(),1);
  await page.evaluate(()=>pending[2].resolve(new Response('0'))); await page.waitForFunction(()=>document.querySelector('li[title="1"] .result')?.textContent==='0'); assert.equal(await page.locator('li[title="1"] .result').getAttribute('hidden'),null);
  await click('add3'); await page.waitForFunction(()=>pending.length===4); await page.evaluate(()=>window.app.dispose()); assert.equal(await page.locator('#main').innerHTML(),''); assert.equal(await page.evaluate(()=>pending[3].options.signal.aborted),true); await page.evaluate(()=>pending[3].resolve(new Response('300'))); await page.waitForFunction(()=>document.querySelector('#main')?.innerHTML===''); assert.equal(await page.evaluate(()=>window.app.pending()),0); assert.deepEqual(errors,[]);
  await page.reload(); await page.waitForFunction(()=>window.ready); await click('add12'); await page.waitForFunction(()=>pending.length===2); await page.evaluate(()=>pending[1].resolve(new Response('200'))); await page.waitForFunction(()=>document.querySelector('li[title="2"] .result')?.textContent==='200');
  const siblingView=await page.locator('li[title="1"]').innerHTML(); const firstRefresh=2; await page.locator('li[title="2"] button.refresh').click(); await page.waitForFunction(()=>pending.length===3); assert.equal(await page.locator('li[title="2"] .result').textContent(),'200'); assert.equal(await page.locator('li[title="1"]').innerHTML(),siblingView); await page.locator('li[title="2"] button.refresh').click(); await page.waitForFunction(()=>pending.length===4); assert.equal(await page.evaluate(index=>pending[index].options.signal.aborted,firstRefresh),true); await page.evaluate(index=>pending[index].resolve(new Response('999')),firstRefresh); await page.waitForFunction(()=>window.app.pending()===2 && document.querySelector('li[title="2"] .result')?.textContent==='200'); await page.evaluate(()=>pending[3].resolve(new Response('0'))); await page.waitForFunction(()=>document.querySelector('li[title="2"] .result')?.textContent==='0');
  const staleRefresh=await page.evaluate(()=>{const button=document.querySelector('li[title="1"] button.refresh'),owner=button.closest('[data-gx-slot]'); return {id:Number(button.dataset.gxClick),slot:Number(owner.dataset.gxSlot),generation:owner.dataset.gxGeneration};}); await click('remove1'); await page.waitForFunction(()=>pending[0].options.signal.aborted); await click('reinsert1'); await page.waitForFunction(()=>pending.length===5); const pendingBeforeStale=await page.evaluate(()=>window.app.pending()),staleView=await page.locator('li[title="1"]').innerHTML(); await page.evaluate(({id,slot,generation})=>window.app.exports.event(id,slot,BigInt(generation)),staleRefresh); await page.evaluate(()=>new Promise(resolve=>requestAnimationFrame(resolve))); assert.equal(await page.evaluate(()=>pending.length),5); assert.equal(await page.evaluate(n=>window.app.pending()===n,pendingBeforeStale),true); assert.equal(await page.locator('li[title="1"]').innerHTML(),staleView); await page.evaluate(()=>pending[4].resolve(new Response('0'))); await page.waitForFunction(()=>document.querySelector('li[title="1"] .result')?.textContent==='0');
  await click('add3'); await page.waitForFunction(()=>pending.length===6); const row3Index=5; await page.locator('li[title="2"] button.refresh').click(); await page.waitForFunction(()=>pending.length===7); const failedIndex=6; await page.evaluate(index=>pending[index].resolve(new Response('',{status:503})),failedIndex); await page.waitForFunction(()=>window.failures.length===1 && window.app.pending()===0); assert.equal(await page.evaluate(index=>pending[index].options.signal.aborted,row3Index),true); const failed=await page.locator('#main').innerHTML(); assert.equal(failed.includes('503'),false); await page.evaluate(index=>pending[index].resolve(new Response('300')),row3Index); await page.waitForFunction(view=>document.querySelector('#main')?.innerHTML===view,failed); assert.equal(await page.evaluate(()=>window.failures.length),1);
  console.log('PASS async collection rows pending/loading/reorder/reinsert/disposal Chromium trace');
} finally { await browser.close(); }
writeFileSync(path.join(out,'browser-checks.json'),JSON.stringify({status:'passed',engine:'chromium',limits:['synthetic origin','client-only','no native collection rendering claim']},null,2)+'\n');

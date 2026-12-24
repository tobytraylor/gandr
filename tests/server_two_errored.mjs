import assert from 'node:assert/strict';
import {readFileSync,writeFileSync} from 'node:fs';
import path from 'node:path';
import {chromium,firefox} from 'playwright';
import {ports} from './ports.mjs';
const root=new URL('../',import.meta.url);
const out=path.resolve(process.env.GANDR_SERVER_TWO_ERRORED_OUT||'build/server-two-errored');
const generated=path.join(out,'generated');
const registry=JSON.parse(readFileSync(path.join(generated,'server-functions.json')));
assert.equal(registry.functions.length,1);const endpoint=registry.functions[0].url;
const image=readFileSync(path.join(out,'initial.state.bin')).toString('base64');
const html=readFileSync(path.join(out,'initial.html'),'utf8');
const wasm=readFileSync(path.join(generated,'client.wasm'));
const restoreCases=[['both-failed',2],['left-recovered-right-failed',1]].map(([name,alerts])=>({name,alerts,
 image:readFileSync(path.join(out,name+'.state.bin')).toString('base64'),html:readFileSync(path.join(out,name+'.html'),'utf8')}));
const origin=`http://127.0.0.1:${ports.site}`;const report=[];
for(const [engine,type] of [['chromium',chromium],['firefox',firefox]]){
 const browser=await type.launch({headless:true});
 try{
  const page=await browser.newPage();const errors=[];
  page.on('pageerror',e=>errors.push(String(e)));page.on('console',m=>{if(m.type()==='error')errors.push(m.text());});
  await page.route(origin+'/**',async route=>{
   const pathname=new URL(route.request().url()).pathname;
   if(pathname==='/')return route.fulfill({contentType:'text/html',body:`<!doctype html><meta charset="utf-8"><div id="solid-view">${html}</div><script type="module">
    import {createSolid} from '/packages/browser/solid-bridge.js';
    const module=await WebAssembly.compile(await(await fetch('/client.wasm')).arrayBuffer());
    window.restoredCases=[];
    for(const item of ${JSON.stringify(restoreCases)}){
     const host=document.createElement('section');host.innerHTML=item.html;document.body.append(host);let fetches=0;
     const restored=await createSolid(module,Uint8Array.from(atob(item.image),c=>c.charCodeAt(0)),{mountRoot:host,fetch:()=>{fetches++;throw Error('completed error image refetched');}});restored.bind();
     restoredCases.push({name:item.name,accepted:restored.accepted,alerts:host.querySelectorAll('[role=alert]').length,fetches,textWrites:restored.metrics.textWrites.length,branchWrites:restored.metrics.branchWrites.length});restored.dispose();host.remove();
    }
    window.pending=[];window.app=await createSolid(module,Uint8Array.from(atob(${JSON.stringify(image)}),c=>c.charCodeAt(0)),{fetch:(url,options)=>new Promise((resolve,reject)=>pending.push({url,options,resolve,reject}))});app.bind();
    window.bodyText=async i=>{const b=pending[i].options.body;return typeof b==='string'?b:await new Response(b).text();};
    window.metrics=()=>Object.fromEntries(Object.entries(app.metrics).filter(([,v])=>Array.isArray(v)).map(([k,v])=>[k,v.length]));window.ready=true;
   </script>`});
   if(pathname==='/client.wasm')return route.fulfill({contentType:'application/wasm',body:wasm});
   if(pathname==='/favicon.ico')return route.fulfill({status:204,body:''});
   assert(pathname.startsWith('/packages/browser/'),pathname);
   return route.fulfill({contentType:'text/javascript',body:readFileSync(new URL('.'+pathname,root))});
  });
  await page.goto(origin+'/');await page.waitForFunction(()=>window.ready===true);
  assert.equal(await page.evaluate(()=>app.accepted),true);assert.equal(await page.evaluate(()=>pending.length),0);
  assert.deepEqual(await page.evaluate(()=>restoredCases),restoreCases.map(item=>({name:item.name,accepted:true,alerts:item.alerts,fetches:0,textWrites:0,branchWrites:0})), 'completed both/partial failure images resume without work');
  assert.deepEqual(await page.evaluate(()=>metrics()),{textWrites:0,attributeWrites:0,classWrites:0,propertyWrites:0,rowWrites:0,branchWrites:0,refFailures:0});
  const left=page.locator('#left-panel'),right=page.locator('#right-panel');
  const result=async(side,value)=>{const p=side==='left'?left:right;await p.locator('article p').filter({hasText:`Result: ${value}`}).waitFor();assert.equal((await p.locator('article p').textContent()).trim(),`Result: ${value}`);};
  await result('left',20);await result('right',30);
  const request=async(name,index,body)=>{
   await page.getByRole('button',{name,exact:true}).click();await page.waitForFunction(n=>pending.length===n,index+1);
   assert.equal(await page.evaluate(i=>pending[i].url,index),endpoint);assert.equal(await page.evaluate(i=>bodyText(i),index),String(body));
  };
  const reply=async(index,value,status=200)=>page.evaluate(({index,value,status})=>pending[index].resolve(new Response(String(value),{status})),{index,value,status});
  await page.evaluate(()=>{window.initialRight=document.querySelector('#right-panel article');});
  await request('Fail left',0,-1);await result('left',20);await result('right',30);
  assert.equal(await left.getByRole('status').count(),0,'refresh retains completed left content');
  await request('Refresh right',1,14);await reply(1,31);await result('right',31);await result('left',20);
  assert.equal(await page.evaluate(()=>pending[0].options.signal.aborted),false,'sibling refresh preserves independent held left request');
  await reply(0,'',503);await left.getByRole('alert').waitFor();await result('right',31);
  assert.equal(await right.getByRole('alert').count(),0);assert.equal(await page.evaluate(()=>document.querySelector('#right-panel article')===initialRight),true,'left failure preserves sibling DOM identity');
  const firstFailure=(await left.getByRole('alert').textContent()).trim();assert.match(firstFailure,/Panel failed:/);
  await request('Retry left',2,3);assert.equal((await left.getByRole('alert').textContent()).trim(),firstFailure,'failed view remains during pending retry');await result('right',31);
  await reply(2,20);await result('left',20);await result('right',31);assert.equal(await left.getByRole('alert').count(),0);
  await request('Fail left',3,-1);await request('Fail right',4,-1);await reply(3,'',503);await reply(4,'',503);
  await left.getByRole('alert').waitFor();await right.getByRole('alert').waitFor();assert.equal(await page.getByRole('alert').count(),2);
  const rightFailure=await right.innerHTML();
  await left.getByRole('button',{name:'Try again',exact:true}).click();await page.waitForFunction(()=>pending.length===6);
  assert.equal(await page.evaluate(()=>bodyText(5)),'-1');assert.equal(await right.innerHTML(),rightFailure,'left reset does not clear right failure');
  await reply(5,'',503);await page.waitForFunction(()=>app.tasks.pending()===0);await left.getByRole('alert').waitFor();assert.equal(await right.innerHTML(),rightFailure);
  await request('Retry left',6,3);await reply(6,20);await result('left',20);assert.equal(await right.innerHTML(),rightFailure,'left success does not clear independent right failure');
  await request('Retry right',7,13);await reply(7,30);await result('right',30);await result('left',20);assert.equal(await page.getByRole('alert').count(),0);
  await request('Fail left',8,-1);await request('Refresh right',9,14);
  const disposed=await page.evaluate(()=>{app.dispose();return {aborted:[pending[8].options.signal.aborted,pending[9].options.signal.aborted],dom:document.body.innerHTML,metrics:metrics()};});
  assert.deepEqual(disposed.aborted,[true,true]);assert.equal(await page.locator('#solid-view').count(),0);
  await reply(8,999);await reply(9,999);await page.waitForTimeout(25);
  assert.equal(await page.locator('body').innerHTML(),disposed.dom);assert.deepEqual(await page.evaluate(()=>metrics()),disposed.metrics);assert.equal(await page.evaluate(()=>app.tasks.pending()),0);
  assert.deepEqual(errors,[]);
  report.push({engine,status:'passed',checks:['native success and partial/both failure SSR no refetch or writes','left pending/right progress','sibling DOM identity retained','two independent failures','left reset and recovery retain right failure','right recovery','two-request disposal abort','late responses suppressed'],transport:'controlled typed fetch; no live HTTP server'});
 }finally{await browser.close();}
}
writeFileSync(path.join(out,'browser-checks.json'),JSON.stringify(report,null,2)+'\n');
console.log('PASS two server Errored scopes Chromium/Firefox: independent progress, failures, resets, recovery and disposal');

import assert from 'node:assert/strict';
import {readFileSync,writeFileSync} from 'node:fs';
import path from 'node:path';
import {chromium,firefox} from 'playwright';
import {ports} from './ports.mjs';
const repo=new URL('../',import.meta.url);
const out=path.resolve(process.env.GANDR_REF_BLUR_OUT||'build/ref-blur');
const html=readFileSync(path.join(out,'initial.html'),'utf8');
const frame=readFileSync(path.join(out,'initial.bin')).toString('base64');
const manifest=JSON.parse(readFileSync(path.join(out,'manifest.json')));
const focused=manifest.fields.find(field=>field.name==='focused').id;
const blurRequested=manifest.fields.find(field=>field.name==='blurRequested').id;
const origin=`http://127.0.0.1:${ports.site}`;
const report=[];
for(const [engine,type] of [['chromium',chromium],['firefox',firefox]]){
 const browser=await type.launch({headless:true});
 try{
  const page=await browser.newPage();const errors=[];
  page.on('pageerror',error=>errors.push(String(error)));
  await page.route(origin+'/**',async route=>{
   const pathname=new URL(route.request().url()).pathname;
   if(pathname==='/')return route.fulfill({contentType:'text/html',body:`<!doctype html><meta charset="utf-8"><div id="solid-view">${html}</div><script type="module">
    import {createSolid} from '/packages/browser/solid-bridge.js';
    const Original=WebAssembly.Instance;window.trace=[];window.inBlur=0;
    WebAssembly.Instance=function(module,imports){const instance=new Original(module,imports);const methods=new Map();return {exports:new Proxy({},{get(_,name){const value=instance.exports[name];if(typeof value!=='function')return value;if(!methods.has(name))methods.set(name,(...args)=>{if(name==='event')trace.push({id:Number(args[0]),inBlur});return value(...args);});return methods.get(name);}})};};
    const module=await WebAssembly.compile(await(await fetch('/client.wasm')).arrayBuffer());
    const image=Uint8Array.from(atob(${JSON.stringify(frame)}),c=>c.charCodeAt(0));
    window.app=await createSolid(module,image,{bindingUrl:'/bindings.js'});app.bind();
    window.input=document.querySelector('input');window.buttons=[...document.querySelectorAll('button')];
   window.value=()=>Number(app.exports.read(${focused}));window.blurRequested=()=>Number(app.exports.read(${blurRequested}));window.ready=true;
   </script>`});
   if(pathname==='/favicon.ico')return route.fulfill({status:204,body:''});
   const generated=['/client.wasm','/bindings.js','/browser-host.js'].includes(pathname);
   assert(generated||pathname.startsWith('/packages/browser/'),pathname);
   const file=generated?path.join(out,pathname.slice(1)):new URL('.'+pathname,repo);
   return route.fulfill({contentType:pathname.endsWith('.wasm')?'application/wasm':'text/javascript',body:readFileSync(file)});
  });
  await page.goto(origin+'/');await page.waitForFunction(()=>window.ready);
  assert.equal(await page.evaluate(()=>app.accepted),true);
  assert.equal(await page.evaluate(()=>app.metrics.textWrites.length),0);
  const result=await page.evaluate(async()=>{
   buttons[0].click();await Promise.resolve();await Promise.resolve();
   const initial={focused:document.activeElement===input,value:value(),blurRequested:blurRequested()};trace.length=0;
   const original=input.blur;let blurCalls=0;const wrappedBlur=function(){blurCalls++;inBlur++;try{return original.call(this);}finally{inBlur--;}};input.blur=wrappedBlur;
   input.blur=function(){throw new Error('controlled blur failure');};trace.length=0;
   const beforeWrites=app.metrics.textWrites.length;buttons[1].click();await Promise.resolve();await Promise.resolve();
   const failed={focused:document.activeElement===input,value:value(),blurRequested:blurRequested(),trace:trace.slice(),diagnostic:app.exports.ref_diagnostic(),beforeWrites,afterWrites:app.metrics.textWrites.length};
   input.blur=wrappedBlur;trace.length=0;buttons[1].click();const synchronous=trace.slice();await Promise.resolve();await Promise.resolve();
   const blurred={focused:document.activeElement===input,value:value(),blurRequested:blurRequested(),blurCalls,trace:trace.slice(),diagnostic:app.exports.ref_diagnostic()};
   app.dispose();const afterDispose={trace:trace.length,writes:app.metrics.textWrites.length};buttons[1].click();app.exports.event(Number(buttons[1].dataset.gsClick));app.exports.flush();await Promise.resolve();
   return {initial,synchronous,blurred,failed,afterDispose,late:{trace:trace.length,writes:app.metrics.textWrites.length},text:document.querySelector('p')?.textContent};
  });
  assert.deepEqual(result.initial,{focused:true,value:1,blurRequested:0});
  assert.equal(result.synchronous.length,1,'blur callback waits until outer export returns');
  assert.deepEqual(result.blurred.trace.map(item=>item.inBlur),[0,0]);
  assert.equal(result.blurred.focused,false);assert.equal(result.blurred.value,0);assert.equal(result.blurred.blurRequested,1);assert.equal(result.blurred.blurCalls,1);assert.equal(result.blurred.diagnostic,0);
  assert.equal(result.failed.focused,true);assert.equal(result.failed.value,1);assert.equal(result.failed.blurRequested,0);assert.equal(result.failed.trace.length,1);
  assert.notEqual(result.failed.diagnostic,0);assert.equal(result.failed.afterWrites,result.failed.beforeWrites);
  // Direct export invocation is visible to instrumentation but performs no live work.
  assert.equal(result.late.trace,result.afterDispose.trace+1);assert.equal(result.late.writes,result.afterDispose.writes);
  assert.deepEqual(errors,[]);report.push({engine,status:'passed',checks:['SSR no writes','real checked blur','deferred focusout','throwing operation preserves state','disposal']});
 }finally{await browser.close();}
}
writeFileSync(path.join(out,'browser-checks.json'),JSON.stringify(report,null,2)+'\n');
console.log('PASS checked ref blur Chromium/Firefox');

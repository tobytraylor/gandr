import assert from 'node:assert/strict';
import {readFileSync,writeFileSync} from 'node:fs';
import path from 'node:path';
import {chromium,firefox} from 'playwright';
import {ports} from './ports.mjs';
const root=new URL('../',import.meta.url);
const out=path.resolve(process.env.GANDR_REF_FOCUS_REENTRY_OUT||'build/ref-focus-reentry');
const image=readFileSync(path.join(out,'initial.bin')).toString('base64');
const html=readFileSync(path.join(out,'initial.html'),'utf8');
const manifest=JSON.parse(readFileSync(path.join(out,'manifest.json')));
const fields=Object.fromEntries(manifest.fields.map(f=>[f.name,f.id]));
const origin=`http://127.0.0.1:${ports.site}`;
const report=[];
for(const [engine,type] of [['chromium',chromium],['firefox',firefox]]){
 const browser=await type.launch({headless:true});
 try{
  const page=await browser.newPage();const errors=[];
  page.on('pageerror',e=>errors.push(String(e)));
  page.on('console',m=>{if(m.type()==='error')errors.push(m.text());});
  await page.route(origin+'/**',async route=>{
   const pathname=new URL(route.request().url()).pathname;
   if(pathname==='/')return route.fulfill({contentType:'text/html',body:`<!doctype html><meta charset="utf-8"><div id="solid-view">${html}</div><script type="module">
    import {createSolid} from '/packages/browser/solid-bridge.js';
    const originalInstance=WebAssembly.Instance;
    window.trace=[];window.inFocus=0;
    WebAssembly.Instance=function(module,imports){
      const instance=new originalInstance(module,imports);const methods=new Map();
      return {exports:new Proxy({}, {get(_,name){const value=instance.exports[name];if(typeof value!=='function')return value;if(!methods.has(name))methods.set(name,(...args)=>{if(name==='event'){trace.push({kind:'event',id:Number(args[0]),inFocus});}return value(...args);});return methods.get(name);}})};
    };
    const module=await WebAssembly.compile(await(await fetch('/client.wasm')).arrayBuffer());
    const image=Uint8Array.from(atob(${JSON.stringify(image)}),c=>c.charCodeAt(0));
    const initial=${JSON.stringify(html)};
    window.makeApp=async()=>{if(window.app)app.dispose();document.querySelector('#solid-view')?.remove();const root=document.createElement('div');root.id='solid-view';root.innerHTML=initial;document.body.prepend(root);window.app=await createSolid(module,image,{bindingUrl:'/bindings.js'});app.bind();trace.length=0;window.nodes=[...root.querySelectorAll('input')];window.buttons=[...root.querySelectorAll('button')];return app.accepted;};
    window.values=()=>Object.fromEntries(Object.entries(${JSON.stringify(fields)}).map(([name,id])=>[name,Number(app.exports.read(id))]));
    await makeApp();window.ready=true;
   </script>`});
   if(pathname==='/favicon.ico')return route.fulfill({status:204,body:''});
   const file=pathname==='/client.wasm'?path.join(out,'client.wasm'):['/bindings.js','/browser-host.js'].includes(pathname)?path.join(out,pathname.slice(1)):new URL('.'+pathname,root);
   assert(pathname==='/client.wasm'||['/bindings.js','/browser-host.js'].includes(pathname)||pathname.startsWith('/packages/browser/'),pathname);
   return route.fulfill({contentType:pathname.endsWith('.wasm')?'application/wasm':'text/javascript',body:readFileSync(file)});
  });
  await page.goto(origin+'/');await page.waitForFunction(()=>window.ready===true);
  assert.equal(await page.evaluate(()=>app.accepted),true);
  assert.equal(await page.evaluate(()=>app.metrics.textWrites.length),0,'SSR resume performs no host text writes');
  const normal=await page.evaluate(async()=>{
   for(const node of nodes){const focus=node.focus;node.focus=function(...args){inFocus++;trace.push({kind:'focus-enter'});try{return focus.apply(this,args);}finally{trace.push({kind:'focus-exit'});inFocus--;}};}
   buttons[0].click();trace.push({kind:'outer-return'});const first=trace.slice();await Promise.resolve();await Promise.resolve();
   const afterFirst={trace:trace.slice(),values:values(),deferred:app.metrics.deferredFocusEvents};
   trace.length=0;buttons[1].click();trace.push({kind:'outer-return'});const second=trace.slice();await Promise.resolve();await Promise.resolve();
   return {first,afterFirst,second,afterSecond:{trace:trace.slice(),values:values(),deferred:app.metrics.deferredFocusEvents}};
  });
  for(const before of [normal.first,normal.second])assert.equal(before.filter(x=>x.kind==='event').length,1,'only outer click event runs synchronously');
  for(const after of [normal.afterFirst,normal.afterSecond])assert(after.trace.filter(x=>x.kind==='event').every(x=>x.inFocus===0),'no nested Wasm event inside HTMLElement.focus');
  assert.deepEqual(normal.afterFirst.values,{firstFocused:1,secondFocused:0,firstBlurred:0,secondBlurred:0});
  assert.deepEqual(normal.afterSecond.values,{firstFocused:0,secondFocused:1,firstBlurred:1,secondBlurred:0});
  assert.equal(normal.afterSecond.deferred,3,'first focus then blur/focus transition queued');
  const firstFocusId=Number(await page.locator('input').first().getAttribute('data-gs-focus'));
  const firstBlurId=Number(await page.locator('input').first().getAttribute('data-gs-blur'));
  const secondFocusId=Number(await page.locator('input').nth(1).getAttribute('data-gs-focus'));
  assert.deepEqual(normal.afterSecond.trace.filter(x=>x.kind==='event').slice(1).map(x=>x.id),[firstBlurId,secondFocusId],'blur precedes new focus');
  const immediate=await page.evaluate(async()=>{await makeApp();nodes[0].dispatchEvent(new FocusEvent('focusin',{bubbles:true}));return {trace:trace.slice(),deferred:app.metrics.deferredFocusEvents};});
  assert.deepEqual(immediate.trace,[{kind:'event',id:firstFocusId,inFocus:0}]);assert.equal(immediate.deferred,0,'ordinary focus remains synchronous');
  const stale=[];
  for(const mode of ['identity','owner','component','removed','dispose']){
   stale.push(await page.evaluate(async mode=>{
    await makeApp();nodes[0].focus=function(){inFocus++;try{this.dispatchEvent(new FocusEvent('focusin',{bubbles:true}));}finally{inFocus--;}};
    buttons[0].click();const before=trace.length;
    if(mode==='identity')nodes[0].dataset.gsFocus='999';
    if(mode==='owner')nodes[0].dataset.gsGeneration='42';
    if(mode==='component')nodes[0].dataset.gsComponentGeneration='42';
    if(mode==='removed')nodes[0].remove();
    if(mode==='dispose')app.dispose();
    const writes=app.metrics.textWrites.length;await Promise.resolve();await Promise.resolve();
    return {mode,before,after:trace.length,writes,afterWrites:app.metrics.textWrites.length,deferred:app.metrics.deferredFocusEvents};
   },mode));
  }
  for(const item of stale){assert.equal(item.before,1,item.mode);assert.equal(item.after,item.before,item.mode);assert.equal(item.afterWrites,item.writes,item.mode);assert.equal(item.deferred,1,item.mode);}
  const overflow=await page.evaluate(async()=>{
   await makeApp();nodes[0].focus=function(){inFocus++;try{for(let i=0;i<130;i++)this.dispatchEvent(new FocusEvent(i%2?'focusout':'focusin',{bubbles:true}));}finally{inFocus--;}};
   buttons[0].click();const synchronous=trace.slice();await Promise.resolve();await Promise.resolve();
   return {synchronous,trace:trace.slice(),deferred:app.metrics.deferredFocusEvents,dropped:app.metrics.droppedFocusEvents};
  });
  assert.equal(overflow.synchronous.length,1);assert.equal(overflow.deferred,64);assert.equal(overflow.dropped,66);
  assert.deepEqual(overflow.trace.slice(1).map(x=>x.id),Array.from({length:64},(_,i)=>i%2?firstBlurId:firstFocusId),'FIFO retains admitted occurrences');
  assert(overflow.trace.every(x=>x.kind!=='event'||x.inFocus===0));
  assert.deepEqual(errors,[]);
  report.push({engine,status:'passed',checks:['native SSR resume','real focus blur ordering','no Wasm reentry','ordinary immediate focus','stale node identity and generations','containment','disposal before drain','FIFO64 overflow diagnostics']});
 }finally{await browser.close();}
}
writeFileSync(path.join(out,'browser-checks.json'),JSON.stringify(report,null,2)+'\n');
console.log('PASS ref focus Chromium/Firefox: deferred ordered events, no reentry, stale/disposal guards, FIFO64 bounds');

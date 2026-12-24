import assert from 'node:assert/strict';
import {readFileSync} from 'node:fs';
import {join} from 'node:path';
import {chromium, firefox} from 'playwright';

// Actual browser proof with an intercepted synthetic origin. No listener is
// started; only generated HTML/state/Wasm and the canonical bridge are served.
const root=join(process.cwd()),out=join(root,'build/dec23-release/B005/proof/component');
const hidden=readFileSync(join(out,'hidden.html'),'utf8'),ready=readFileSync(join(out,'ready.html'),'utf8');
const b64=bytes=>Buffer.from(bytes).toString('base64');
const hiddenState=b64(readFileSync(join(out,'hidden.bin'))),readyState=b64(readFileSync(join(out,'ready.bin')));
const contentType=file=>file.endsWith('.js')?'text/javascript':file.endsWith('.wasm')?'application/wasm':'application/octet-stream';
const pageHtml=(html,state)=>`<!doctype html><body><div id="solid-view">${html}</div><script type="application/octet-stream" id="proof-state">${state}</script><script type="module">
const pending=[];window.pending=pending;const state=Uint8Array.from(atob(document.querySelector('#proof-state').textContent.trim()),c=>c.charCodeAt(0));
try { const wasm=await WebAssembly.compile(await (await fetch('/client.wasm')).arrayBuffer());
window.app=await (await import('/packages/browser/solid-bridge.js')).createSolid(wasm,state,{fetch:(url,options)=>new Promise((resolve,reject)=>pending.push({url,options,resolve,reject}))});window.app.bind();window.ready=true; }
catch(error) { window.readyError=String(error?.stack||error); }
</script></body>`;
async function runBrowser(name,type){
  const browser=await type.launch({headless:true,executablePath:type.executablePath()});
  try { const page=await browser.newPage(),errors=[]; page.on('pageerror',e=>errors.push(String(e))); page.on('console',m=>{if(m.type()==='error')errors.push(m.text());});
    await page.route('**/*',async route=>{const url=new URL(route.request().url());if(url.pathname==='/'){await route.fulfill({status:200,contentType:'text/html',body:pageHtml(hidden,hiddenState)});return;}if(url.pathname==='/client.wasm'){await route.fulfill({status:200,contentType:'application/wasm',body:readFileSync(join(out,'client.wasm'))});return;}const file=join(root,url.pathname.replace(/^\//,''));try{await route.fulfill({status:200,contentType:contentType(file),body:readFileSync(file)});}catch{await route.abort();}});
    await page.goto('http://127.0.0.1:5589/');await page.waitForFunction(()=>globalThis.ready||globalThis.readyError);assert.equal(await page.evaluate(()=>globalThis.readyError||''),'');assert(await page.evaluate(()=>globalThis.app?.accepted));assert.equal(await page.getByRole('status').count(),0);assert.equal(await page.evaluate(()=>window.pending.length),0);
    await page.getByRole('button',{name:'Show details',exact:true}).click();await page.waitForFunction(()=>window.pending.length===2);assert.equal(await page.getByRole('status').count(),1);assert((await page.getByRole('status').textContent()).includes('Please wait & hold'));
    await page.evaluate(()=>window.pending[0].resolve(new Response('3',{status:200})));await page.waitForTimeout(20);assert.equal(await page.getByRole('status').count(),1);await page.evaluate(()=>window.pending[1].resolve(new Response('4',{status:200})));
    await page.getByText('Ready result: 14',{exact:true}).waitFor();assert.equal(await page.getByRole('status').count(),0);
    await page.getByRole('button',{name:'Change input',exact:true}).click();await page.waitForFunction(()=>window.pending.length===4);assert.equal(await page.getByRole('status').count(),0);
    await page.evaluate(()=>window.pending[2].resolve(new Response('4')));await page.waitForTimeout(20);assert.equal(await page.getByText('Ready result: 14',{exact:true}).count(),1);
    await page.evaluate(()=>window.pending[3].resolve(new Response('5')));await page.getByText('Ready result: 18',{exact:true}).waitFor();
    await page.getByRole('button',{name:'Change input',exact:true}).click();await page.waitForFunction(()=>window.pending.length===6);
    assert.deepEqual(await page.evaluate(()=>window.pending.slice(4,6).map(item=>item.options.signal.aborted)),[false,false]);
    await page.getByRole('button',{name:'Hide details',exact:true}).click();await page.waitForFunction(()=>window.pending.slice(4,6).every(item=>item.options.signal.aborted));
    await page.getByRole('button',{name:'Show details',exact:true}).click();await page.waitForFunction(()=>window.pending.length===8);assert.equal(await page.getByRole('status').count(),1);
    const writes=await page.evaluate(()=>({text:app.metrics.textWrites.length,branch:app.metrics.branchWrites.length}));
    await page.evaluate(()=>window.app.dispose());await page.waitForFunction(()=>window.pending.slice(6,8).every(item=>item.options.signal.aborted));await page.evaluate(()=>{window.pending.slice(4,8).forEach(item=>item.resolve(new Response('99')));});await page.waitForTimeout(30);assert.equal(await page.locator('#solid-view').count(),0);assert.deepEqual(await page.evaluate(()=>({text:app.metrics.textWrites.length,branch:app.metrics.branchWrites.length})),writes);assert.deepEqual(errors,[]);
    const resume=await browser.newPage();await resume.route('**/*',async route=>{const url=new URL(route.request().url());if(url.pathname==='/ready'){await route.fulfill({status:200,contentType:'text/html',body:pageHtml(ready,readyState)});return;}if(url.pathname==='/client.wasm'){await route.fulfill({status:200,contentType:'application/wasm',body:readFileSync(join(out,'client.wasm'))});return;}const file=join(root,url.pathname.replace(/^\//,''));try{await route.fulfill({status:200,contentType:contentType(file),body:readFileSync(file)});}catch{await route.abort();}});await resume.goto('http://127.0.0.1:5589/ready');await resume.waitForFunction(()=>globalThis.ready&&globalThis.app?.accepted);assert.equal(await resume.evaluate(()=>window.pending.length),0);assert.deepEqual(await resume.evaluate(()=>({text:app.metrics.textWrites.length,branch:app.metrics.branchWrites.length})),{text:0,branch:0});assert.equal(await resume.getByText('Ready result: 14',{exact:true}).count(),1);
    console.log(`PASS ${name} static Loading fallback branch DOM, held refresh, disposal and SSR resume`);
  } finally {await browser.close();}
}
for(const [name,type] of [['chromium',chromium],['firefox',firefox]])await runBrowser(name,type);

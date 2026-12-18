import assert from 'node:assert/strict';
import {readFileSync,writeFileSync,existsSync,readdirSync} from 'node:fs';
import http from 'node:http';
import path from 'node:path';
import os from 'node:os';
import {fileURLToPath} from 'node:url';
import {createHash} from 'node:crypto';
import {chromium,firefox} from 'playwright';
import {ports} from './ports.mjs';
const root=fileURLToPath(new URL('../',import.meta.url)),out=path.join(root,'build/browser_bindings');
const definition=JSON.parse(readFileSync(path.join(out,'manifest.json'))),checks=[],engines=[];
const bootstrap=`<!doctype html><meta charset="utf-8"><div id="binding-root"></div><script type="module">
import {createBindings,definition} from '/bindings/bindings.js';
import {createBrowserHost} from '/bindings/browser-host.js';
import {createGooseImports} from '/vendor/runtime.js';
import {createMemoryAccess} from '/vendor/memory.js';
try{
 const state={memory:null,memory64:false,reserve:null},mem=createMemoryAccess(state);let instance;
 const callbackErrors=[];
 const host=createBindings({memory:()=>state.memory,instance:()=>instance,onCallbackError:e=>callbackErrors.push(String(e))});
 const result=await WebAssembly.instantiateStreaming(fetch('/example.wasm'),{env:host.env,goose:createGooseImports(mem,{writeStdout:b=>console.log(new TextDecoder().decode(b)),writeStderr:b=>console.error(new TextDecoder().decode(b))})});
 instance=result.instance;state.memory=instance.exports.memory;state.reserve=instance.exports['goose.reserve'];
 instance.exports._start();globalThis.bindings={api:instance.exports,host,definition,callbackErrors,createBrowserHost,instance};
}catch(error){globalThis.bindingFailure=String(error.stack??error);console.error(error);}
</script>`;
const assets=new Map([['/example.wasm',[path.join(out,'example.wasm'),'application/wasm']]]);
for(const name of ['bindings.js','browser-host.js'])assets.set('/bindings/'+name,[path.join(out,name),'text/javascript']);
for(const name of ['runtime.js','memory.js','float.js'])assets.set('/vendor/'+name,[path.join(root,'packages/browser/vendor',name),'text/javascript']);
const server=http.createServer((req,res)=>{
 if(req.url==='/'){res.writeHead(200,{'content-type':'text/html;charset=utf-8'});res.end(bootstrap);return;}
 if(req.url==='/numeric'){
  res.writeHead(200,{'content-type':'text/html;charset=utf-8'});
  res.end(bootstrap.replaceAll('/bindings/','/numeric/').replace("fetch('/example.wasm')","fetch('/numeric/example.wasm')").replace('try{\n const state=',`globalThis.Probe=class Probe{sum(a,b){return a+b;}negate(v){return !v;}next(v){return (v+1)>>>0;}};globalThis.probeObject=new Probe();\ntry{\n const state=`));return;
 }
 const file=assets.get(req.url);if(!file){res.writeHead(404);res.end();return;}
 res.writeHead(200,{'content-type':file[1]});res.end(readFileSync(file[0]));
});
for(const name of ['bindings.js','browser-host.js','example.wasm'])assets.set('/numeric/'+name,[path.join(out,'numeric',name),name.endsWith('.wasm')?'application/wasm':'text/javascript']);
await new Promise((resolve,reject)=>{server.once('error',reject);server.listen(ports.site,'127.0.0.1',resolve);});
function executable(name,engine){
 if(existsSync(engine.executablePath()))return engine.executablePath();
 const cache=path.join(os.homedir(),'.cache/ms-playwright');
 const revision=readdirSync(cache).filter(d=>d.startsWith(name==='chromium'?'chromium-':'firefox-')).sort((a,b)=>b.localeCompare(a,undefined,{numeric:true}))[0];
 return path.join(cache,revision,name==='chromium'?'chrome-linux64/chrome':'firefox/firefox');
}
try{for(const [name,engine]of[['chromium',chromium],['firefox',firefox]]){
 const browser=await engine.launch({headless:true,executablePath:executable(name,engine)});engines.push({name,version:browser.version()});
 const check=label=>{checks.push({engine:name,name:label});console.log('PASS',name+':',label);};
 try{
  const page=await browser.newPage();const errors=[];page.on('pageerror',e=>errors.push(String(e)));await page.goto(`http://127.0.0.1:${ports.site}/`);
  await page.waitForFunction(()=>globalThis.bindings||globalThis.bindingFailure);
  assert.equal(await page.evaluate(()=>globalThis.bindingFailure),undefined);
  assert.equal(await page.evaluate(()=>bindings.api.initial_checks()),10);
  assert.equal(await page.locator('#generated-button').textContent(),'hello 日本語 😄tail');
  assert.equal(await page.locator('#generated-button').getAttribute('title'),'<日本語 & café> 😄');
  check('generated ordinary Goose calls create/append DOM, preserve UTF-8 and check nullability, booleans, integers and real DOM exceptions');
  assert.equal(await page.evaluate(()=>bindings.api.poll_promise()),0);
  assert.equal(await page.evaluate(()=>Number(bindings.api.promise_length())),0);
  check('native Response.text Promise resolves through the generated typed poll wrapper');
  const click=await page.evaluate(()=>{
   const button=document.getElementById('generated-button');const delivered=button.dispatchEvent(new MouseEvent('click',{bubbles:true,cancelable:true}));
   return {delivered,clicks:bindings.api.click_count(),stale:bindings.api.stale_event(),errors:bindings.callbackErrors};
  });
  assert.deepEqual(click,{delivered:false,clicks:1,stale:1,errors:[]});
  assert.equal(await page.locator('#generated-button').textContent(),'clicked');
  check('typed callback dispatch receives Event, prevents default and invalidates its borrowed event handle after return');
  await page.evaluate(()=>bindings.api.register_null());assert.equal(await page.evaluate(()=>bindings.host.stats.listeners),1);
  assert.equal(await page.evaluate(()=>bindings.api.callback_release_blocked()),1);
  await page.evaluate(()=>{bindings.api.unregister();document.getElementById('generated-button').click();});
  assert.equal(await page.evaluate(()=>bindings.api.click_count()),1);
  assert.equal(await page.evaluate(()=>bindings.host.stats.listeners),0);
  await page.evaluate(()=>bindings.api.register_again());
  check('registered callbacks cannot be released early; explicit unregister releases ownership and permits fresh registration');
  const state=await page.evaluate(()=>{const before=bindings.host.stats;bindings.api.stress();return {before,after:bindings.host.stats};});
  assert.deepEqual(state.before,state.after);assert.equal(state.after.results,0);
  check('1,000 owned-text reads leave host handle/result counts unchanged');
  const deferred=await page.evaluate(async()=>{
   const original=Response.prototype.text;let resolve;Response.prototype.text=function(){return new Promise(r=>resolve=r);};
   try{assertStart();const waiting=bindings.api.poll_promise();resolve('async 日本語 😄');await Promise.resolve();await Promise.resolve();return [waiting,bindings.api.poll_promise(),bindings.api.promise_text_ok()];}
   finally{Response.prototype.text=original;}
   function assertStart(){if(bindings.api.start_promise()!==0)throw Error('start failed');}
  });
  assert.deepEqual(deferred,[2,0,1]);
  check('pending Promise and non-ASCII completion remain distinct and transfer owned text');
  const rejection=await page.evaluate(async()=>{
   const original=Response.prototype.text;Response.prototype.text=function(){return Promise.reject(new TypeError('deliberate rejection'));};
   try{const started=bindings.api.start_promise();await Promise.resolve();await Promise.resolve();return [started,bindings.api.poll_promise(),bindings.api.error_type_ok(),bindings.api.error_message_ok()];}
   finally{Response.prototype.text=original;}
  });
  assert.deepEqual(rejection,[0,1,1,1]);
  const synchronous=await page.evaluate(()=>{
   const original=Response.prototype.text;Response.prototype.text=function(){throw new TypeError('sync failure');};
   try{return [bindings.api.start_promise(),bindings.api.error_type_ok()];}finally{Response.prototype.text=original;}
  });assert.deepEqual(synchronous,[1,1]);
  check('Promise rejection and synchronous throw become checked failures without escaping through Wasm');
  const diagnostics=await page.evaluate(()=>{
   const original=Document.prototype.querySelector;Document.prototype.querySelector=function(){throw new Error('日本語'.repeat(1000));};
   try{return [bindings.api.query_failure(),bindings.api.limited_error()];}finally{Document.prototype.querySelector=original;}
  });assert.deepEqual(diagnostics,[1,1]);
  const encoding=await page.evaluate(()=>{
   const button=document.getElementById('generated-button'),old=button.title;button.title='\ud800';
   try{return bindings.api.title_encoding_error();}finally{button.title=old;}
  });assert.equal(encoding,1);
  check('oversized exception diagnostics are bounded/marked and unrepresentable DOMString values reject rather than silently replace text');
  const guards=await page.evaluate(()=>{
   const {createBrowserHost,definition,instance}=bindings;const memory=new WebAssembly.Memory({initial:1});
   const h=createBrowserHost(definition,{memory,instance,onCallbackError:()=>{},maxScopes:2,maxHandles:2});const env=h.env;
   const take=t=>{const result={status:env.host_bind_status(t),id:env.host_bind_integer(t)};env.host_bind_drop(t);return result;};
   const op=n=>definition.operations.find(o=>o.name===n).id;
   const a=take(env.host_bind_open()),b=take(env.host_bind_open());
   const capacity=take(env.host_bind_open()).status;
   const doc=take(env.host_bind_call(op('document'),a.id,0n,0n));
   const bytes=new Uint8Array(memory.buffer);bytes.set([1,0,0,0,0,0,0,0,120],64);
   const wrongReceiver=take(env.host_bind_call(op('Element_call_getAttribute'),a.id,doc.id,(9n<<32n)|64n)).status;
   bytes[72]=255;const invalidUtf8=take(env.host_bind_call(op('Document_call_createElement'),a.id,doc.id,(9n<<32n)|64n)).status;
   const docB=take(env.host_bind_call(op('document'),b.id,0n,0n)).id;
   const packetView=new DataView(memory.buffer);packetView.setBigInt64(64,b.id,true);packetView.setBigInt64(72,docB,true);
   const crossScope=take(env.host_bind_call(op('Node_call_appendChild'),a.id,doc.id,(16n<<32n)|64n)).status;
   const unknown=take(env.host_bind_call(-1,a.id,doc.id,0n)).status;
   const malformed=take(env.host_bind_call(op('Document_call_createElement'),a.id,doc.id,0n)).status;
   const outOfBounds=take(env.host_bind_call(op('Document_call_createElement'),a.id,doc.id,(999999n<<32n)|65535n)).status;
   take(env.host_bind_release(a.id,doc.id));
   const stale=take(env.host_bind_call(op('Node_get_nodeType'),a.id,doc.id,0n)).status;
   take(env.host_bind_dispose(a.id));take(env.host_bind_dispose(b.id));
   const disposed=take(env.host_bind_call(op('document'),a.id,0n,0n)).status;
   const mismatch=createBrowserHost({...definition,schemaValue:'0x1'},{memory,instance});const failed=mismatch.env.host_bind_open();const schema=mismatch.env.host_bind_status(failed);mismatch.env.host_bind_drop(failed);
   return {capacity,wrongReceiver,invalidUtf8,crossScope,unknown,malformed,outOfBounds,stale,disposed,schema,stats:h.stats};
  });
  for(const [label,value]of Object.entries(guards))if(label!=='stats')assert.equal(value,1,label);
  assert.deepEqual(guards.stats,{scopes:0,handles:0,listeners:0,results:0,poisoned:false});
  check('scope/capability/packet/schema guards reject bad calls and leave no retained host state');
  const late=await page.evaluate(async()=>{
   const original=Response.prototype.text;let resolve;Response.prototype.text=function(){return new Promise(r=>resolve=r);};
   try{if(bindings.api.start_promise()!==0)throw Error('start failed');bindings.api.dispose();resolve('late');await Promise.resolve();await Promise.resolve();return bindings.host.stats;}
   finally{Response.prototype.text=original;}
  });assert.deepEqual(late,{scopes:0,handles:0,listeners:0,results:0,poisoned:false});
  await page.click('#generated-button');
  assert.equal(await page.evaluate(()=>bindings.api.click_count()),1);
  assert.equal(await page.evaluate(()=>bindings.api.disposed_rejected()),1);
  assert.deepEqual(await page.evaluate(()=>bindings.host.stats),{scopes:0,handles:0,listeners:0,results:0,poisoned:false});
  assert.deepEqual(errors,[]);
  check('scope disposal removes listeners and handles and rejects subsequent calls without browser errors');
  const poisoned=await page.evaluate(()=>{
   const {createBrowserHost,definition}=bindings,memory=new WebAssembly.Memory({initial:1}),reported=[];
   let mode='reenter';const instance={exports:{[definition.schemaExport]:()=>BigInt(definition.schemaValue),binding_callback(){if(mode==='reenter'){document.getElementById('generated-button').dispatchEvent(new Event('click'));return;}throw new Error('callback trap');}}};
   const host=createBrowserHost(definition,{memory,instance,onCallbackError:e=>reported.push(e.message)}),env=host.env;
   const take=t=>{const result={status:env.host_bind_status(t),id:env.host_bind_integer(t)};env.host_bind_drop(t);return result;};
   const op=n=>definition.operations.find(o=>o.name===n).id;
   const scope=take(env.host_bind_open()).id,doc=take(env.host_bind_call(op('document'),scope,0n,0n)).id;
   const bytes=new Uint8Array(memory.buffer),view=new DataView(memory.buffer);const text=s=>{const b=new TextEncoder().encode(s);view.setBigInt64(64,BigInt(b.length),true);bytes.set(b,72);return (BigInt(b.length+8)<<32n)|64n;};
   const button=take(env.host_bind_call(op('Document_call_querySelector'),scope,doc,text('#generated-button'))).id;
   const callback=take(env.host_bind_callback(scope,0,1)).id;
   const packet=text('click');const length=Number(packet>>32n);bytes[64+length]=1;view.setBigInt64(65+length,scope,true);view.setBigInt64(73+length,callback,true);
   const registered=take(env.host_bind_call(op('EventTarget_call_addEventListener'),scope,button,(BigInt(length+17)<<32n)|64n));
   document.getElementById('generated-button').click();if(host.stats.poisoned)throw Error('Reentry should reject before entering Wasm');mode='trap';document.getElementById('generated-button').click();
   const reopen=take(env.host_bind_open()).status;
   const cleanupHost=createBrowserHost(definition,{memory,instance,onCallbackError:()=>{}}),e=cleanupHost.env;
   const take2=t=>{const r={status:e.host_bind_status(t),id:e.host_bind_integer(t)};e.host_bind_drop(t);return r;};
   const owner2=take2(e.host_bind_open()).id,doc2=take2(e.host_bind_call(op('document'),owner2,0n,0n)).id;
   const button2=take2(e.host_bind_call(op('Document_call_querySelector'),owner2,doc2,text('#generated-button'))).id;
   const cb2=take2(e.host_bind_callback(owner2,0,2)).id;
   const p2=text('click'),n2=Number(p2>>32n);bytes[64+n2]=1;view.setBigInt64(65+n2,owner2,true);view.setBigInt64(73+n2,cb2,true);
   take2(e.host_bind_call(op('EventTarget_call_addEventListener'),owner2,button2,(BigInt(n2+17)<<32n)|64n));
   const target=document.getElementById('generated-button'),original=target.removeEventListener;
   target.removeEventListener=function(...args){original.apply(this,args);throw 0;};let cleanupFailure;
   try{cleanupFailure=take2(e.host_bind_dispose(owner2)).status;}finally{target.removeEventListener=original;}
   if(cleanupFailure!==1||cleanupHost.stats.scopes!==0||cleanupHost.stats.handles!==0||cleanupHost.stats.results!==0)throw Error('Cleanup exception lost or scope retained');
   return {registered:registered.status,reported,reopen,stats:host.stats};
  });
  assert.deepEqual(poisoned,{registered:0,reported:['Nested or synchronous host-call callback reentry is unsupported','callback trap'],reopen:1,stats:{scopes:0,handles:0,listeners:0,results:0,poisoned:true}});
  check('callback reentry rejects; traps and fallible cleanup invalidate scopes without unsafe resumption');
  await page.goto(`http://127.0.0.1:${ports.site}/numeric`);await page.waitForFunction(()=>globalThis.bindings||globalThis.bindingFailure);
  assert.equal(await page.evaluate(()=>globalThis.bindingFailure),undefined);
  assert.equal(await page.evaluate(()=>{Probe.prototype.sum=()=>NaN;return bindings.api.invalid_result();}),1);
  assert.deepEqual(errors,[]);
  check('an independent IDL schema round-trips double/Boolean/u32 inputs and rejects an invalid numeric return');
 }finally{await browser.close();}
}}finally{await new Promise(resolve=>server.close(resolve));}
writeFileSync(path.join(root,'results/browser-bindings-checks.json'),JSON.stringify({checks,engines,cliChecks:JSON.parse(readFileSync(path.join(out,'cli-checks.json'))),schema:definition.schema,
 wasmSha256:createHash('sha256').update(readFileSync(path.join(out,'example.wasm'))).digest('hex')},null,2)+'\n');
console.log('PASS',checks.length,'browser binding checks');

import assert from 'node:assert/strict';
import {readFileSync,writeFileSync} from 'node:fs';
import path from 'node:path';
import {chromium,firefox} from 'playwright';
import {ports} from './ports.mjs';
const root=new URL('../',import.meta.url);
const out=path.resolve(process.env.GANDR_ACTION_TEXT_PREFIX_OUT||'build/b014-action-text-prefix');
const manifest=JSON.parse(readFileSync(path.join(out,'manifest.json')));
const image=readFileSync(path.join(out,'initial.bin')).toString('base64');
const html=readFileSync(path.join(out,'initial.html'),'utf8');
const wasm=readFileSync(path.join(out,'client.wasm'));
const action=manifest.actions[0];assert.equal(manifest.actions.length,1);
const fields=Object.fromEntries(manifest.fields.map(f=>[f.name,f]));
const bindings=Object.fromEntries(['draft','proposal','counter','confirmed','attempted'].map(name=>{
 const found=manifest.bindings.filter(b=>b.kind==='text'&&BigInt(b.deps)===(1n<<BigInt(fields[name].id)));assert.equal(found.length,1,name);return [name,found[0].id];
}));
const requests=Object.fromEntries(['Initial','Retry'].map(name=>[name,readFileSync(path.join(out,`request${name}.bin`)).toString('base64')]));
const response=readFileSync(path.join(out,'success.txt'),'utf8');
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
    window.pending=[];window.app=await createSolid(module,Uint8Array.from(atob(${JSON.stringify(image)}),c=>c.charCodeAt(0)),{fetch:(url,options)=>new Promise((resolve,reject)=>pending.push({url,options,resolve,reject}))});app.bind();
    window.view=()=>Object.fromEntries(Object.entries(${JSON.stringify(bindings)}).map(([name,id])=>[name,document.querySelector('[data-gs-text="'+id+'"]')?.textContent]));
    window.scalar=()=>({counter:Number(app.exports.read(${fields.counter.id})),confirmed:Number(app.exports.read(${fields.confirmed.id})),attempted:Number(app.exports.read(${fields.attempted.id})),pending:Number(app.exports.read(${Number(String(action.pending).replace(/^v/,''))}))});
    window.snapshot=()=>({view:view(),scalar:scalar(),callbacks:Object.fromEntries(Object.entries(app.metrics).filter(([,v])=>Array.isArray(v)).map(([k,v])=>[k,v.length])),pending:pending.length});
    window.bodyBase64=async i=>{const b=pending[i].options.body;const bytes=typeof b==='string'?new TextEncoder().encode(b):new Uint8Array(await new Response(b).arrayBuffer());return btoa(String.fromCharCode(...bytes));};
    window.ready=true;
   </script>`});
   if(pathname==='/client.wasm')return route.fulfill({contentType:'application/wasm',body:wasm});
   if(pathname==='/favicon.ico')return route.fulfill({status:204,body:''});
   assert(pathname.startsWith('/packages/browser/'),pathname);
   return route.fulfill({contentType:'text/javascript',body:readFileSync(new URL('.'+pathname,root))});
  });
  await page.goto(origin+'/');await page.waitForFunction(()=>window.ready===true);
  assert.equal(await page.evaluate(()=>app.accepted),true);
  assert.deepEqual(await page.evaluate(()=>view()),{draft:'draft π',proposal:'',counter:'1',confirmed:'0',attempted:'false'});
  assert.equal(await page.evaluate(()=>pending.length),0);assert.equal(await page.evaluate(()=>app.metrics.textWrites.length),0);
  const queued=await page.evaluate(id=>{const before=snapshot();const result=app.exports.event(id);return {before,result:String(result),after:snapshot()};},action.event);
  assert.notEqual(queued.result,'0');assert.deepEqual(queued.after,queued.before,'text prefix stays queued before ordinary flush');
  await page.waitForFunction(()=>pending.length===1);
  assert.equal(await page.evaluate(()=>bodyBase64(0)),requests.Initial,'typed RPC captures original committed string and scalar');
  assert.deepEqual(await page.evaluate(()=>view()),{draft:'queued 🪿',proposal:'draft π',counter:'2',confirmed:'0',attempted:'true'});
  assert.equal(await page.evaluate(()=>scalar().pending),1);
  await page.getByRole('button',{name:'Edit draft',exact:true}).click();await page.waitForFunction(()=>view().draft==='newer 🪿');
  const busy=await page.evaluate(id=>{const before=snapshot();const result=app.exports.event(id);app.exports.flush();return {before,result:String(result),after:snapshot()};},action.event);
  assert.equal(busy.result,'0');assert.deepEqual(busy.after,busy.before,'busy duplicate cannot alter prefix text or start another request');
  await page.evaluate(()=>pending[0].resolve(new Response('',{status:503})));await page.waitForFunction(()=>scalar().pending===0);
  assert.equal(await page.evaluate(()=>view().draft),'newer 🪿');assert.equal(await page.evaluate(()=>view().proposal),'draft π');assert.equal(await page.evaluate(()=>view().confirmed),'0');
  await page.getByRole('button',{name:'Save proposal',exact:true}).click();await page.waitForFunction(()=>pending.length===2);
  assert.equal(await page.evaluate(()=>bodyBase64(1)),requests.Retry,'retry captures newer committed text rather than its new queued replacement');
  assert.equal(await page.evaluate(()=>view().proposal),'newer 🪿');assert.equal(await page.evaluate(()=>view().draft),'queued 🪿');
  const boundary='🪿'.repeat(64);assert.equal(new TextEncoder().encode(boundary).length,256);
  await page.locator('input').fill(boundary);await page.waitForFunction(text=>view().draft===text,boundary);
  const invalid=await page.evaluate(text=>{const input=document.querySelector('input');const before=snapshot();const rejected=app.metrics.rejectedInputs;input.value=text;input.dispatchEvent(new Event('input',{bubbles:true}));return {before,after:snapshot(),rejected:app.metrics.rejectedInputs-rejected};},boundary+'x');
  assert.deepEqual(invalid.after,invalid.before);assert.equal(invalid.rejected,1,'257 UTF-8 bytes rejected before action staging');
  await page.evaluate(text=>pending[1].resolve(new Response(text)),response);await page.waitForFunction(()=>scalar().pending===0);
  assert.equal(await page.evaluate(()=>view().draft),boundary,'authoritative scalar settlement retains newer owned text');
  assert.equal(await page.evaluate(()=>view().confirmed),response.trim());assert.equal(await page.evaluate(()=>view().proposal),'newer 🪿');
  await page.locator('input').fill('final π');await page.waitForFunction(()=>view().draft==='final π');
  await page.getByRole('button',{name:'Save proposal',exact:true}).click();await page.waitForFunction(()=>pending.length===3);
  const disposed=await page.evaluate(()=>{app.dispose();return {snapshot:snapshot(),aborted:pending[2].options.signal.aborted};});assert.equal(disposed.aborted,true);
  await page.evaluate(text=>pending[2].resolve(new Response(text)),response);await page.waitForTimeout(20);
  const late=await page.evaluate(id=>{app.exports.event(id);app.exports.flush();return snapshot();},action.event);assert.deepEqual(late,disposed.snapshot,'disposal suppresses late completion, events and host writes');
  assert.deepEqual(errors,[]);
  report.push({engine,status:'passed',checks:['native SSR no mutation/refetch','queued owned text prefix','committed typed request arguments','busy full snapshot preservation','failure and explicit retry','256-byte multibyte text','257-byte rejection','newer text retained on settlement','dispose abort and late suppression']});
 }finally{await browser.close();}
}
writeFileSync(path.join(out,'browser-checks.json'),JSON.stringify(report,null,2)+'\n');
console.log('PASS owned text action prefixes Chromium/Firefox: committed request bytes, pending copies, busy/failure/retry, UTF-8 and disposal');

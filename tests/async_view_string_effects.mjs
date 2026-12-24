import assert from 'node:assert/strict';
import {readFileSync, writeFileSync} from 'node:fs';
import path from 'node:path';
import {chromium, firefox} from 'playwright';
import {ports} from './ports.mjs';
const root = new URL('../', import.meta.url);
const out = path.resolve(process.env.GANDR_ASYNC_VIEW_STRING_EFFECTS_OUT || 'build/async-view-string-effects');
const wasm = readFileSync(path.join(out,'client.wasm'));
const image = readFileSync(path.join(out,'state.bin'));
const initial = readFileSync(path.join(out,'initial.html'),'utf8');
const manifest = JSON.parse(readFileSync(path.join(out,'manifest.json')));
const bindingIds = Object.fromEntries(['input','message','active'].map(name => {
  const field = manifest.fields.find(item => item.name === name); assert(field,name);
  const bindings = manifest.bindings.filter(item => BigInt(item.deps) === (1n << BigInt(field.id)));
  assert.equal(bindings.length,1,name);return [name,bindings[0].id];
}));
const inputField = manifest.fields.find(item => item.name === 'input');
const lateEventId = manifest.events.find(item => item.instructions?.some(instruction => instruction.field === inputField.field))?.id;
assert(Number.isInteger(lateEventId));
const corrupt = Object.fromEntries(['length','utf8','tail'].map(name => [name,readFileSync(path.join(out,`corrupt-${name}.bin`))]));
const origin = `http://127.0.0.1:${ports.site}`;
const checks = [];
const textLine = (text,input) => `effect-text=${text};suffix=fixed π;value=${input}`;
for (const [engine,type] of [['chromium',chromium],['firefox',firefox]]) {
  const browser = await type.launch({headless:true});
  try {
    const page = await browser.newPage();const errors = [];
    page.on('pageerror',error => errors.push(String(error)));
    page.on('console',message => {if(message.type()==='error')errors.push(message.text());});
    await page.route(origin+'/**',async route => {
      const pathname = new URL(route.request().url()).pathname;
      if(pathname==='/')return route.fulfill({status:200,contentType:'text/html',body:
        `<!doctype html><meta charset="utf-8"><body><div id="solid-view">${initial}</div><script id="string-proof-state" type="application/octet-stream">${image.toString('base64')}</script><script type="module">
          import {createSolid} from '/packages/browser/solid-bridge.js';
          const ids=${JSON.stringify(bindingIds)};
          window.readView=()=>Object.fromEntries(Object.entries(ids).map(([name,id])=>[name,document.querySelector('[data-gs-text="'+id+'"]')?.textContent]));
          const module=await WebAssembly.compile(await(await fetch('/client.wasm')).arrayBuffer());
          window.corruptChecks=[];
          for(const name of ['length','utf8','tail']){
            const bytes=new Uint8Array(await(await fetch('/corrupt-'+name+'.bin')).arrayBuffer());let effects='';let fetches=0;
            const rejected=await createSolid(module,bytes,{document:{querySelector:()=>null},writeStdout:bytes=>effects+=new TextDecoder().decode(bytes),fetch:()=>{fetches++;throw Error('corrupt image fetched');}});
            const result={name,accepted:rejected.accepted,effects,fetches,writes:rejected.metrics.textWrites.length};rejected.dispose();corruptChecks.push(result);
          }
          window.pending=[];window.effectLines=[];window.effectSnapshots=[];
          let stdout='';const decoder=new TextDecoder();const bytes=Uint8Array.from(atob(document.querySelector('#string-proof-state').textContent.trim()),c=>c.charCodeAt(0));
          window.app=await createSolid(module,bytes,{writeStdout(bytes){stdout+=decoder.decode(bytes,{stream:true});const lines=stdout.split(String.fromCharCode(10));stdout=lines.pop();for(const line of lines)if(line){effectLines.push(line);effectSnapshots.push({line,view:readView()});}},fetch:(url,options)=>new Promise((resolve,reject)=>pending.push({url,options,resolve,reject}))});app.bind();window.ready=true;
        </script></body>`});
      if(pathname==='/client.wasm')return route.fulfill({status:200,contentType:'application/wasm',body:wasm});
      if(pathname==='/favicon.ico')return route.fulfill({status:204,body:''});
      const badName=/^\/corrupt-(length|utf8|tail)\.bin$/.exec(pathname)?.[1];
      if(badName)return route.fulfill({status:200,contentType:'application/octet-stream',body:corrupt[badName]});
      assert(pathname.startsWith('/packages/browser/'),pathname);
      return route.fulfill({status:200,contentType:'text/javascript',body:readFileSync(new URL('.'+pathname,root))});
    });
    await page.goto(origin+'/');await page.waitForFunction(()=>window.ready===true);
    assert.deepEqual(await page.evaluate(()=>corruptChecks),['length','utf8','tail'].map(name=>({name,accepted:false,effects:'',fetches:0,writes:0})));
    assert.equal(await page.evaluate(()=>app.accepted),true);
    assert.equal(await page.evaluate(()=>pending.length),0,'native SSR resumes without fetching');
    const first={input:'1',message:'π 🪿',active:'true'};
    assert.deepEqual(await page.evaluate(()=>readView()),first);
    assert.equal(await page.evaluate(()=>app.metrics.textWrites.length),0);
    assert.deepEqual(await page.evaluate(()=>effectLines),[textLine(first.message,1),'effect-flag=true;value=1']);
    for(const snapshot of await page.evaluate(()=>effectSnapshots))assert.deepEqual(snapshot.view,first);
    const refresh=async index=>{await page.getByRole('button',{name:'Refresh message',exact:true}).click();await page.waitForFunction(count=>pending.length===count,index+1);};
    const complete=async(index,value,view,count)=>{
      await page.evaluate(({index,value})=>pending[index].resolve(new Response(String(value))),{index,value});
      await page.waitForFunction(count=>app.tasks.pending()===0&&effectLines.length===count,count);
      assert.deepEqual(await page.evaluate(()=>readView()),view);
    };
    await page.getByRole('button',{name:'Change input',exact:true}).click();await page.waitForFunction(()=>pending.length===1);
    assert.deepEqual(await page.evaluate(()=>readView()),first,'pending owner retains committed input and result');
    assert.equal(await page.evaluate(()=>effectLines.length),2);
    const changed={input:'2',message:'changed π',active:'true'};await complete(0,11,changed,3);
    assert.deepEqual(await page.evaluate(()=>effectSnapshots.at(-1)),{line:textLine(changed.message,2),view:changed});
    await page.getByRole('button',{name:'Toggle active',exact:true}).click();await page.waitForFunction(()=>effectLines.length===4);
    const current={...changed,active:'false'};
    assert.deepEqual(await page.evaluate(()=>effectSnapshots.at(-1)),{line:'effect-flag=false;value=2',view:current});
    assert.equal(await page.evaluate(()=>pending.length),1);
    const equal=await page.evaluate(()=>({lines:[...effectLines],writes:[...app.metrics.textWrites]}));
    await refresh(1);await complete(1,11,current,4);
    assert.deepEqual(await page.evaluate(()=>({lines:[...effectLines],writes:[...app.metrics.textWrites]})),equal);
    await refresh(2);await page.evaluate(()=>pending[2].resolve(new Response('unavailable',{status:503})));await page.waitForFunction(()=>app.exports.status()===3);
    assert.deepEqual(await page.evaluate(()=>readView()),current);assert.deepEqual(await page.evaluate(()=>effectLines),equal.lines);
    await refresh(3);const bounded={...current,message:'🪿'.repeat(64)};await complete(3,12,bounded,5);
    assert.deepEqual(await page.evaluate(()=>effectSnapshots.at(-1)),{line:textLine(bounded.message,2),view:bounded});
    await refresh(4);const empty={...current,message:''};await complete(4,13,empty,6);
    assert.deepEqual(await page.evaluate(()=>effectSnapshots.at(-1)),{line:textLine('',2),view:empty});
    const equalEmpty=await page.evaluate(()=>({lines:[...effectLines],writes:[...app.metrics.textWrites]}));await refresh(5);await complete(5,13,empty,6);
    assert.deepEqual(await page.evaluate(()=>({lines:[...effectLines],writes:[...app.metrics.textWrites]})),equalEmpty);
    await refresh(6);
    const disposed=await page.evaluate(()=>{app.dispose();return{lines:[...effectLines],snapshots:[...effectSnapshots],writes:[...app.metrics.textWrites],pending:app.tasks.pending()};});
    assert.equal(disposed.pending,0);assert.equal(await page.evaluate(()=>pending[6].options.signal.aborted),true);
    await page.evaluate(event=>{pending[6].resolve(new Response('10'));app.exports.event(event);app.exports.flush();},lateEventId);await page.waitForTimeout(40);
    assert.deepEqual(await page.evaluate(()=>({lines:[...effectLines],snapshots:[...effectSnapshots],writes:[...app.metrics.textWrites],pending:app.tasks.pending()})),disposed);
    assert.equal(await page.evaluate(()=>pending.length),7);assert.deepEqual(errors,[]);
    checks.push({engine,version:browser.version(),status:'passed',corruptImages:3,effectApplications:6,cases:['SSR no-refetch','DOM-before-helper snapshots','trigger and literal borrowed text','pending retained view','boolean helper','equal Unicode/empty suppression','503 retry','256-byte Unicode','disposal abort and late suppression']});
    console.log(`PASS ${engine} async-view string helpers, coherent DOM ordering, UTF8 rejection, equality and disposal`);
  }finally{await browser.close();}
}
writeFileSync(path.join(out,'browser-checks.json'),JSON.stringify({checks,limits:['Synthetic browser origin and controlled fetch','No real HTTP or production deployment claim','Private static single-owner helper effects only']},null,2)+'\n');

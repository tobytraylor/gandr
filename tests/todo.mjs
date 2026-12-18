import assert from 'node:assert/strict';
import {spawn} from 'node:child_process';
import {existsSync,readFileSync,writeFileSync,mkdirSync,readdirSync} from 'node:fs';
import {createHash} from 'node:crypto';
import os from 'node:os';
import path from 'node:path';
import {fileURLToPath} from 'node:url';
import {chromium,firefox} from 'playwright';

const root=fileURLToPath(new URL('../',import.meta.url));
const port=JSON.parse(readFileSync(path.join(root,'config/ports.json'),'utf8')).development.alternate;
const origin=`http://127.0.0.1:${port}`;
const appPath='/apps/todo/';
const storageKey='gandr.todo.v1';
const results={date:new Date().toISOString(),port,checks:[],engines:[],sourceHashes:{}};
const check=(name,detail={})=>{results.checks.push({name,...detail});console.log(`PASS ${name}`);};

function executable(name,type){
  const explicit=process.env[`PROTOTYPE_${name.toUpperCase()}_EXECUTABLE`];
  if(explicit)return explicit;
  if(existsSync(type.executablePath()))return type.executablePath();
  const cache=path.join(os.homedir(),'.cache/ms-playwright');
  if(!existsSync(cache))return undefined;
  const prefix=name==='chromium'?'chromium_headless_shell-':'firefox-';
  for(const dir of readdirSync(cache).filter(d=>d.startsWith(prefix)).sort((a,b)=>b.localeCompare(a,undefined,{numeric:true}))){
    const file=path.join(cache,dir,name==='chromium'?'chrome-headless-shell-linux64/chrome-headless-shell':'firefox/firefox');
    if(existsSync(file))return file;
  }
  return undefined;
}

async function waitFor(checkFn,timeout=4000){
  const end=Date.now()+timeout;
  while(Date.now()<end){if(await checkFn())return;await new Promise(resolve=>setTimeout(resolve,25));}
  assert.fail('condition did not become true before timeout');
}

const instrumentation=`(() => {
  const originalSet=Storage.prototype.setItem;
  const originalRemove=Storage.prototype.removeItem;
  const state={writes:[],removes:[]};
  Object.defineProperty(window,'__todoStorage',{value:state,configurable:false});
  Storage.prototype.setItem=function(key,value){state.writes.push({key:String(key),value:String(value)});return originalSet.call(this,key,value);};
  Storage.prototype.removeItem=function(key){state.removes.push(String(key));return originalRemove.call(this,key);};
})();`;

async function open(browser,seed=null,extraInit=instrumentation){
  const context=await browser.newContext({viewport:{width:1280,height:900}});
  if(seed!==null)await context.addInitScript({content:`localStorage.setItem(${JSON.stringify(storageKey)},${JSON.stringify(seed)});`});
  if(extraInit)await context.addInitScript({content:extraInit});
  const page=await context.newPage();
  const errors=[];page.on('pageerror',error=>errors.push(String(error)));page.on('console',message=>{if(message.type()==='error')errors.push(message.text());});
  await page.goto(origin+appPath,{waitUntil:'networkidle'});
  await page.waitForSelector('#todo-app');
  return {context,page,errors};
}

async function add(page,title){
  await page.locator('#new-title').fill(title);
  await page.getByRole('button',{name:'Add',exact:true}).click();
  await waitFor(async()=>await page.locator('#todo-app li').count()>0);
}

function visibleRows(page){
  return page.locator('#todo-app li:visible');
}

async function runEngine(name,type){
  const browser=await type.launch({headless:true,...(executable(name,type)?{executablePath:executable(name,type)}:{})});
  results.engines.push({name,version:browser.version()});
  try{
    let app=await open(browser);const {page}=app;
    await add(page,'first task');
    assert.equal(await page.locator('#todo-app li input').first().inputValue(),'first task');
    check(`${name}: explicit add creates one row`);

    const unicode='Renée <&> 🦆';
    await add(page,unicode);
    const unicodeRow=page.locator('#todo-app li').nth(1);
    assert.equal(await unicodeRow.locator('input').inputValue(),unicode);
    assert(!(await unicodeRow.innerHTML()).includes('<script'));
    check(`${name}: Unicode and HTML-sensitive titles remain text`);

    const row=page.locator('#todo-app li').first();
    const handle=await row.elementHandle();
    const input=row.locator('input');await input.focus();
    await input.fill('edited task');
    await page.keyboard.press('Tab');
    await waitFor(async()=>await row.locator('input').inputValue()==='edited task');
    assert(await handle.evaluate(node=>node.isConnected));
    check(`${name}: editing preserves the target row DOM identity`);

    const toggle=row.getByRole('button').first();await toggle.click();
    await page.getByRole('button',{name:'Completed',exact:true}).click();
    await waitFor(async()=>await visibleRows(page).count()===1);
    await page.getByRole('button',{name:'Active',exact:true}).click();
    await waitFor(async()=>await visibleRows(page).count()===1);
    await page.getByRole('button',{name:'All',exact:true}).click();
    await waitFor(async()=>await visibleRows(page).count()===2);
    check(`${name}: All/Active/Completed filters preserve rows`);

    await page.getByRole('button',{name:'Completed',exact:true}).click();
    await page.getByRole('button',{name:'Clear completed',exact:true}).click();
    await waitFor(async()=>await page.locator('#todo-app li').count()===1);
    await page.getByRole('button',{name:'All',exact:true}).click();
    await page.getByRole('button',{name:'Delete',exact:true}).click();
    await waitFor(async()=>await page.locator('#todo-app li').count()===0);
    check(`${name}: clear completed and delete remove rows`);

    await add(page,'persisted');
    await page.reload({waitUntil:'networkidle'});
    await waitFor(async()=>await page.locator('#todo-app li').count()===1);
    assert.equal(await page.locator('#todo-app li input').inputValue(),'persisted');
    check(`${name}: reload restores persisted state`);

    const beforeWrites=await page.evaluate(()=>window.__todoStorage.writes.length);
    await page.getByRole('button',{name:'Active',exact:true}).click();
    await page.getByRole('button',{name:'All',exact:true}).click();
    assert.equal(await page.evaluate(()=>window.__todoStorage.writes.length),beforeWrites);
    check(`${name}: filter-only changes do not persist state`);

    await page.goto('about:blank');await page.close();await app.context.close();
    assert.deepEqual(app.errors,[]);

  const malformed=[
    ['corrupt','not a todo payload'],
    ['duplicate keys','1|0|one\n1|0|two\n'],
    ['oversized title',`1|0|${'x'.repeat(257)}\n`],
    ['invalid done','1|2|bad\n'],
    ['maximum id','9223372036854775807|0|max\n'],
    ['too many rows',Array.from({length:201},(_,i)=>`${i+1}|0|row${i}\n`).join('')],
    ['oversized payload',`1|0|${'x'.repeat(8190)}\n`],
  ];
  for(const [label,payload] of malformed){
    const app=await open(browser,payload);assert.equal(await app.page.locator('#todo-app li').count(),0,label);assert.deepEqual(app.errors,[],label);await app.context.close();
  }
  check(`${name}: malformed, duplicate, oversized and invalid persisted payloads fall back safely`);

  const blocked=`(() => { const fail=()=>{throw new DOMException('blocked','SecurityError');}; Storage.prototype.getItem=fail; Storage.prototype.setItem=fail; Storage.prototype.removeItem=fail; })();`;
  const blockedApp=await open(browser,null,blocked);assert(await blockedApp.page.locator('#todo-app').isVisible());assert.deepEqual(blockedApp.errors,[]);await blockedApp.context.close();
  const quota=`(() => { const old=Storage.prototype.setItem; Storage.prototype.setItem=function(){throw new DOMException('quota','QuotaExceededError');}; window.__todoStorage={writes:[]}; })();`;
  const quotaApp=await open(browser,null,quota);await add(quotaApp.page,'quota-safe');assert(await quotaApp.page.locator('#todo-app').isVisible());assert.deepEqual(quotaApp.errors,[]);await quotaApp.context.close();
  check(`${name}: blocked and quota storage do not crash the UI`);
  }finally{await browser.close();}
}

const server=spawn(path.join(root,'build/reactor'),[String(port)],{cwd:root,stdio:['ignore','pipe','pipe']});
let serverLog='';server.stdout.on('data',bytes=>{serverLog+=bytes;});server.stderr.on('data',bytes=>{serverLog+=bytes;});
try{
  let ready=false;for(let i=0;i<100;i++){if(server.exitCode!==null)throw Error(serverLog);try{ready=(await fetch(`${origin}/health`)).ok;}catch{}if(ready)break;await new Promise(resolve=>setTimeout(resolve,40));}
  assert(ready,serverLog);
  const sources=['examples/apps/todo/App.gsx','examples/apps/todo/helpers.goose','examples/apps/todo/README.md','examples/apps/todo/style.css'];
  for(const file of sources)results.sourceHashes[file]=createHash('sha256').update(readFileSync(path.join(root,file))).digest('hex');
  const sourceResponse=await fetch(origin+'/apps/todo/');assert.equal(sourceResponse.status,200);const sourceHtml=await sourceResponse.text();assert.match(sourceHtml,/Gandr Todo/);
  check('Todo application is served from the built project route');
  for(const [name,type] of [['chromium',chromium],['firefox',firefox]])await runEngine(name,type);
  mkdirSync(path.join(root,'results'),{recursive:true});writeFileSync(path.join(root,'results/todo-checks.json'),JSON.stringify(results,null,2)+'\n');
  console.log(`${results.checks.length} Todo checks passed. Results: results/todo-checks.json`);
}finally{if(server.exitCode===null&&server.signalCode===null){const done=new Promise(resolve=>server.once('exit',resolve));server.kill('SIGTERM');await done;}if(server.exitCode!==0)throw Error(serverLog);}

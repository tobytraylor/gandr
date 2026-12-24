import assert from 'node:assert/strict';
import {readFileSync, existsSync, readdirSync, mkdirSync, writeFileSync} from 'node:fs';
import {chromium, firefox} from 'playwright';
import os from 'node:os';
import path from 'node:path';
const root=path.resolve(new URL('../',import.meta.url).pathname);
const out=path.join(root,'build/b012-number-input/static');
const html=readFileSync(path.join(out,'initial.html'),'utf8');
const state=readFileSync(path.join(out,'initial.bin')).toString('base64');
const wasm=readFileSync(path.join(out,'client.wasm'));
const assets=new Set(['/packages/browser/solid-bridge.js','/packages/browser/vendor/runtime.js','/packages/browser/vendor/memory.js','/packages/browser/vendor/float.js','/packages/browser/vendor/math.js']);
function executable(name,type) {
  if(existsSync(type.executablePath()))return type.executablePath();
  const cache=path.join(os.homedir(),'.cache/ms-playwright');
  for(const d of readdirSync(cache).filter(x=>x.startsWith(name==='chromium'?'chromium_headless_shell-':'firefox-')).sort().reverse()) {
    const file=path.join(cache,d,name==='chromium'?'chrome-headless-shell-linux64/chrome-headless-shell':'firefox/firefox');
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
      if(url.pathname==='/')return route.fulfill({contentType:'text/html',body:`<!doctype html><div id="solid-view">${html}</div><script type="module">import {createSolid} from '/packages/browser/solid-bridge.js';const app=await createSolid('/number.wasm',Uint8Array.from(atob('${state}'),c=>c.charCodeAt(0)));app.bind();globalThis.numberApp=app;</script>`});
      if(url.pathname==='/favicon.ico')return route.fulfill({status:204});
      if(url.pathname==='/number.wasm')return route.fulfill({contentType:'application/wasm',body:wasm});
      if(assets.has(url.pathname))return route.fulfill({contentType:'text/javascript',body:readFileSync(path.join(root,url.pathname.slice(1)))});
      return route.fulfill({status:404});
    });
    await page.goto('http://127.0.0.1:5589/');
    await page.waitForFunction(()=>globalThis.numberApp?.accepted);
    const input=page.locator('input[type=number]');
    const paragraphs=page.locator('#solid-view p');
    const save=page.getByRole('button',{name:'Save amount',exact:true});
    const waitText=async(index,text)=>page.waitForFunction(([i,value])=>document.querySelectorAll('#solid-view p')[i]?.textContent.trim()===value,[index,text]);
    async function edit(value) {
      await input.fill(value);
      await waitText(0,(`Current: ${value}`).trim());
      assert.equal(await input.inputValue(),value);
    }
    async function blocked(flag) {
      assert.equal(await input.evaluate((node,key)=>node.validity[key],flag),true);
      await save.click(); await page.waitForTimeout(20);
      assert.equal((await paragraphs.nth(2).textContent()).trim(),'Submissions: 0');
    }
    assert.equal(await input.inputValue(),'2.50');
    await waitText(0,'Current: 2.50');
    assert.deepEqual(await page.evaluate(()=>[numberApp.metrics.textWrites.length,numberApp.metrics.propertyWrites.length]),[0,0]);
    await edit(''); await blocked('valueMissing');
    await edit('-1'); await blocked('rangeUnderflow');
    await edit('101'); await blocked('rangeOverflow');
    await edit('2.505'); await blocked('stepMismatch');
    await edit('2.50');
    assert.equal(await input.evaluate(node=>node.validity.valid),true);
    await save.click(); await waitText(1,'Saved: 2.50'); await waitText(2,'Submissions: 1');
    await input.focus();
    assert.equal(await input.evaluate(node=>node.selectionStart),null);
    const before=await page.evaluate(()=>numberApp.metrics.propertyWrites.length);
    await page.evaluate(()=>[...document.querySelectorAll('button')].find(node=>node.textContent==='Use 7.25').click());
    await waitText(0,'Current: 7.25');
    assert.equal(await input.inputValue(),'7.25');
    assert.equal(await input.evaluate(node=>node===document.activeElement),true);
    assert(await page.evaluate(count=>numberApp.metrics.propertyWrites.length>count,before));
    await input.press('ArrowUp'); await waitText(3,'Last key: ArrowUp');
    await page.waitForFunction(()=>document.querySelectorAll('#solid-view p')[0].textContent.trim()==='Current: '+document.querySelector('input').value);
    const normalized=await input.evaluate(node=>{node.value='not-a-number';node.dispatchEvent(new Event('input',{bubbles:true}));return node.value;});
    assert.equal(normalized,''); await waitText(0,'Current:');
    assert.equal(await input.evaluate(node=>node.validity.valueMissing),true);
    assert.deepEqual(errors,[]);
    await page.evaluate(()=>numberApp.dispose());
    engines.push({name,version:browser.version(),passed:true});
    console.log(`PASS ${name} number strings owned by Wasm, constraints, submit, focused property update, keyboard and sanitization`);
  } finally {await browser.close();}
}
assert.equal(engines.length,2);
writeFileSync(path.join(root,'build/b012-number-input/static-browser.json'),JSON.stringify({engines,executedWasm:true,syntheticOrigin:'http://127.0.0.1:5589',listenersStarted:false},null,2)+'\n');

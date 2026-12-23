import assert from 'node:assert/strict';
import {createServer} from 'node:http';
import {existsSync,readFileSync,readdirSync} from 'node:fs';
import os from 'node:os';
import path from 'node:path';
import {chromium,firefox} from 'playwright';

const root = path.resolve(new URL('../', import.meta.url).pathname);
const out = path.join(root,'build/b010_keyed_text_keys');
const port = 5589;
const state = readFileSync(path.join(out,'initial.bin')).toString('base64');
const wasm = readFileSync(path.join(out,'app.wasm'));
const html = readFileSync(path.join(out,'initial.html'),'utf8').replace('<section','<main id="solid-view"><section').replace('</section>','</section></main>');
const browserAssets = new Set(['/packages/browser/solid-bridge.js','/packages/browser/vendor/runtime.js','/packages/browser/vendor/memory.js','/packages/browser/vendor/float.js']);
const server = createServer((req,res)=>{
  if(req.url==='/') { res.writeHead(200,{'content-type':'text/html; charset=utf-8'}); res.end(`<!doctype html>${html}<script type="module">import {createSolid} from '/packages/browser/solid-bridge.js'; const app=await createSolid('/app.wasm',Uint8Array.from(atob('${state}'),c=>c.charCodeAt(0))); app.bind(); globalThis.keyed=app;</script>`); return; }
  if(req.url==='/app.wasm') { res.writeHead(200,{'content-type':'application/wasm'}); res.end(wasm); return; }
  if(browserAssets.has(req.url)) { const file=path.join(root,req.url.slice(1)); if(existsSync(file)){res.writeHead(200,{'content-type':'text/javascript'});res.end(readFileSync(file));return;} }
  res.writeHead(404); res.end();
});
function executable(name,type) {
  if(existsSync(type.executablePath())) return type.executablePath();
  const cache=path.join(os.homedir(),'.cache/ms-playwright');
  for(const d of readdirSync(cache).filter(x=>x.startsWith(name==='chromium'?'chromium_headless_shell-':'firefox-')).sort().reverse()) {
    const file=path.join(cache,d,name==='chromium'?'chrome-headless-shell-linux64/chrome-headless-shell':'firefox/firefox');
    if(existsSync(file)) return file;
  }
  throw Error(`missing ${name}`);
}
await new Promise(resolve=>server.listen(port,'127.0.0.1',resolve));
try {
  for(const [name,type] of [['chromium',chromium],['firefox',firefox]]) {
    const browser=await type.launch({headless:true,executablePath:executable(name,type)});
    try {
      const page=await browser.newPage(); const errors=[]; page.on('pageerror',e=>errors.push(String(e)));
      await page.goto(`http://127.0.0.1:${port}/`);
      await page.waitForFunction(()=>globalThis.keyed?.accepted).catch(error=>{ throw new Error(`${error}\nPage errors: ${errors.join('\n')}`); });
      const rows=()=>page.locator('li[data-gs-owner]');
      assert.equal(await rows().count(),2);
      const ada=await rows().nth(0).elementHandle(), grace=await rows().nth(1).elementHandle();
      await rows().nth(0).getByRole('button').click();
      await page.waitForFunction(()=>document.querySelector('li[data-gs-owner] button').textContent.includes('1'));
      assert.equal(await rows().nth(0).innerText().then(t=>t.includes('ada')),true);
      await page.getByRole('button',{name:'Reverse',exact:true}).click();
      await page.waitForFunction(()=>document.querySelector('li[data-gs-owner] strong')?.textContent==='grace 🪿');
      assert(await rows().nth(0).evaluate((node,saved)=>node===saved,grace));
      assert(await rows().nth(1).evaluate((node,saved)=>node===saved,ada));
      assert((await rows().nth(1).getByRole('button').innerText()).includes('1'),'clicked key retained local state');
      await rows().nth(0).getByRole('button').click();
      await page.waitForFunction(()=>document.querySelector('li[data-gs-owner] button').textContent.includes('1'));
      await page.getByRole('button',{name:'Rename key',exact:true}).click();
      await page.waitForFunction(()=>document.querySelectorAll('li[data-gs-owner]')[0]?.textContent.includes('ada renamed π'));
      assert.equal(await rows().nth(0).getByRole('button').innerText(),'Clicks: 0');
      assert.equal(await rows().nth(1).getByRole('button').innerText(),'Clicks: 1');
      assert.equal(await ada.evaluate(node=>node.isConnected),false,'renamed key gets a fresh DOM node');
      assert(await rows().nth(1).evaluate((node,saved)=>node===saved,grace),'unchanged key retains its DOM node');
      const before=await page.locator('#solid-view').innerHTML();
      await page.getByRole('button',{name:'Duplicate key',exact:true}).click();
      await page.waitForTimeout(50);
      assert.equal(await page.locator('#solid-view').innerHTML(),before,'duplicate key leaves DOM unchanged');
      assert.deepEqual(errors,[]);
      console.log(`PASS ${name} text-key DOM identity, local state, rename and duplicate rejection`);
    } finally { await browser.close(); }
  }
} finally { await new Promise(resolve=>server.close(resolve)); }

import assert from 'node:assert/strict';
import {createServer} from 'node:http';
import {readFileSync} from 'node:fs';
import {join} from 'node:path';
import {chromium, firefox} from 'playwright';
import {ports} from './ports.mjs';

const root = new URL('../', import.meta.url).pathname;
const out = join(root, 'build/show-loading');
const port = ports.site;
const server = createServer((req, res) => {
  const path = req.url === '/' ? null : req.url.slice(1);
  if (!path) {
    const html = readFileSync(join(out, 'initial.html'), 'utf8');
    const state = readFileSync(join(out, 'initial.bin')).toString('base64');
    res.setHeader('content-type', 'text/html');
    res.end(`<!doctype html><body><div id="solid-view">${html}</div><script id="show-state" type="application/octet-stream">${state}</script><script>window.addEventListener('error',e=>{window.readyError=String(e.error||e.message);document.body.dataset.loaded='no'});window.addEventListener('unhandledrejection',e=>{window.readyError=String(e.reason);document.body.dataset.loaded='no'});</script><script type="module">
      import {createSolid} from '/packages/browser/solid-bridge.js';
      const pending=[]; window.pending=pending;
      const wasm=await WebAssembly.compile(await (await fetch('/client.wasm')).arrayBuffer());
      const image=Uint8Array.from(atob(document.querySelector('#show-state').textContent.trim()), c=>c.charCodeAt(0));
      try { window.app=await createSolid(wasm,image,{fetch:url=>new Promise((resolve,reject)=>pending.push({url,resolve,reject}))}); window.app.bind(); window.ready=true; }
      catch (error) { window.readyError=String(error); }
    </script></body>`);
    return;
  }
  const file = path === 'client.wasm' ? join(out, 'client.wasm') : join(root, path);
  try { const data=readFileSync(file); res.setHeader('content-type',path.endsWith('.js')?'text/javascript':path.endsWith('.wasm')?'application/wasm':'application/octet-stream'); res.end(data); }
  catch { res.statusCode=404; res.end(); }
});
await new Promise(resolve=>server.listen(port,'127.0.0.1',resolve));
const executable = (name, type) => type.executablePath();
try {
  for (const [name,type] of [['chromium',chromium],['firefox',firefox]]) {
    const browser=await type.launch({headless:true,executablePath:executable(name,type)});
    try {
      const page=await browser.newPage(); const pageErrors=[]; page.on('pageerror',e=>pageErrors.push(String(e))); await page.goto(`http://127.0.0.1:${port}/`);
      await page.waitForFunction(()=>globalThis.ready===true||globalThis.readyError||document.body?.dataset?.loaded==='no');
      const error=await page.evaluate(()=>globalThis.readyError); if(error) throw Error(`${name}: ${error}`);
      if(!await page.evaluate(()=>globalThis.ready)) throw Error(`${name}: ${pageErrors.join(';')}`);
      assert.equal(await page.locator('[role=status]').count(),0);
      assert.equal(await page.evaluate(()=>globalThis.app.metrics.textWrites.length),0);
      assert.equal(await page.evaluate(()=>globalThis.pending.length),0);
      await page.getByRole('button',{name:'Show panel',exact:true}).click();
      await page.waitForFunction(()=>pending.length===2);
      assert.equal(await page.getByRole('status').count(),0);
      assert.equal(await page.getByText('Panel result:',{exact:false}).count(),0);
      await page.getByRole('button',{name:'Hide panel',exact:true}).click();
      await page.evaluate(()=>{ for(const item of pending.slice(0,2))item.resolve(new Response('99',{status:200})); });
      await page.waitForTimeout(30);
      assert.equal(await page.getByRole('status').count(),0);
      assert.equal(await page.getByText('Panel result:',{exact:false}).count(),0);
      await page.getByRole('button',{name:'Show panel',exact:true}).click();
      await page.waitForFunction(()=>pending.length===4);
      await page.evaluate(()=>pending[2].resolve(new Response('3',{status:200})));
      await page.waitForTimeout(30);
      assert.equal(await page.getByText('Panel result:',{exact:false}).count(),0);
      await page.evaluate(()=>pending[3].resolve(new Response('4',{status:200})));
      await page.getByText('Panel result: 14',{exact:true}).waitFor();
      assert.equal(await page.getByRole('status').count(),0);
      await page.getByRole('button',{name:'Change input',exact:true}).click();
      await page.waitForFunction(()=>pending.length===6);
      await page.getByText('Panel result: 14',{exact:true}).waitFor();
      const writes=await page.evaluate(()=>app.metrics.textWrites.length);
      await page.evaluate(()=>app.dispose());
      await page.evaluate(()=>{for(const item of pending.slice(4))item.resolve(new Response('99',{status:200}));});
      await page.waitForTimeout(30);
      assert.equal(await page.evaluate(()=>app.metrics.textWrites.length),writes);
      assert.deepEqual(pageErrors,[]);
      console.log(`PASS ${name} Show/Loading hidden activation, held mount, stale cancellation, coherent completion and disposal`);
    } finally { await browser.close(); }
  }
} finally { server.close(); }

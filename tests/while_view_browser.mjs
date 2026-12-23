import assert from 'node:assert/strict';
import http from 'node:http';
import {readFileSync} from 'node:fs';
import {chromium, firefox} from 'playwright';
import {ports} from './ports.mjs';

const root = process.cwd();
const out = `${root}/build/while-view`;
const wasm = readFileSync(`${out}/client.wasm`);
const image = readFileSync(`${out}/state.bin`).toString('base64');
const initial = readFileSync(`${out}/initial.html`, 'utf8');
const files = new Map([
  ['/while.wasm', ['application/wasm', wasm]],
  ['/solid-bridge.js', ['text/javascript', readFileSync(`${root}/packages/browser/solid-bridge.js`)]],
  ['/task-bridge.js', ['text/javascript', readFileSync(`${root}/packages/browser/task-bridge.js`)]],
  ['/stream-clock.js', ['text/javascript', readFileSync(`${root}/packages/browser/stream-clock.js`)]],
  ['/vendor/runtime.js', ['text/javascript', readFileSync(`${root}/packages/browser/vendor/runtime.js`)]],
  ['/vendor/memory.js', ['text/javascript', readFileSync(`${root}/packages/browser/vendor/memory.js`)]],
  ['/vendor/float.js', ['text/javascript', readFileSync(`${root}/packages/browser/vendor/float.js`)]],
  ['/vendor/math.js', ['text/javascript', readFileSync(`${root}/packages/browser/vendor/math.js`)]],
]);
const page = `<!doctype html><html><body><main id="solid-view">${initial}</main><script type="module">
import {createSolid} from '/solid-bridge.js';
const image=Uint8Array.from(atob('${image}'),c=>c.charCodeAt(0));
globalThis.whileApp=await createSolid('/while.wasm',image,{document});
whileApp.bind();
</script></body></html>`;
const server = http.createServer((request, response) => {
  const path = new URL(request.url, 'http://127.0.0.1').pathname;
  if (path === '/') { response.writeHead(200, {'content-type':'text/html'}); response.end(page); return; }
  const item = files.get(path);
  if (!item) { console.error('missing browser asset', path); response.writeHead(404); response.end(); return; }
  response.writeHead(200, {'content-type':item[0]}); response.end(item[1]);
});
await new Promise(resolve => server.listen(ports.site, '127.0.0.1', resolve));
try {
  for (const [name, type] of [['chromium', chromium], ['firefox', firefox]]) {
    const browser = await type.launch({headless:true});
    try {
      const held = [];
      const view = await browser.newPage();
      const errors = [];
      view.on('pageerror', error => errors.push(error.message));
      view.on('console', message => { if (message.type() === 'error') errors.push(`console: ${message.text()}`); });
      await view.route('**/compiled-async/input/*', route => held.push({route}));
      await view.goto(`http://127.0.0.1:${ports.site}/`);
      try {
        await view.waitForFunction(() => globalThis.whileApp?.accepted, null, {timeout:5000});
      } catch (error) {
        throw new Error(`${name} activation failed: ${errors.join(' | ')}; app=${await view.evaluate(() => JSON.stringify({present:Boolean(globalThis.whileApp), accepted:globalThis.whileApp?.accepted}))}`);
      }
      assert.equal(await view.evaluate(() => whileApp.tasks.trace.length), 0);
      assert.equal(await view.evaluate(() => whileApp.metrics.textWrites.length), 0);
      assert.equal(held.length, 0, `${name} initial image must not refetch`);

      await view.getByRole('button', {name:'Next', exact:true}).click();
      for (let i = 0; held.length < 2 && i < 200; i++)
        await new Promise(resolve => setTimeout(resolve, 5));
      assert.equal(held.length, 2);
      assert.equal(await view.evaluate(() => whileApp.metrics.textWrites.length), 0);
      await held[0].route.fulfill({status:200, body:'20'});
      await new Promise(resolve => setTimeout(resolve, 100));
      assert.equal(await view.evaluate(() => whileApp.metrics.textWrites.length), 0);
      await held[1].route.fulfill({status:200, body:'21'});
      await view.waitForFunction(() => whileApp.metrics.textWrites.length > 0);
      assert.deepEqual(await view.locator('p').evaluateAll(nodes => nodes.map(node => node.textContent)), [
        'Input: 5001', 'Left: 5021', 'Right: 10023', 'Total: 15044',
      ]);

      await view.getByRole('button', {name:'Next', exact:true}).click();
      for (let i = 0; held.length < 4 && i < 200; i++)
        await new Promise(resolve => setTimeout(resolve, 5));
      assert.equal(held.length, 4);
      const writes = await view.evaluate(() => whileApp.metrics.textWrites.length);
      await view.evaluate(() => whileApp.dispose());
      for (const item of held.slice(2)) await item.route.fulfill({status:200, body:'99'}).catch(() => {});
      await new Promise(resolve => setTimeout(resolve, 100));
      assert.equal(await view.evaluate(() => whileApp.metrics.textWrites.length), writes);
      assert.deepEqual(errors, []);
      console.log(`PASS ${name} async-view browser initial image, coherent refresh, disposal`);
    } finally { await browser.close(); }
  }
} finally { await new Promise(resolve => server.close(resolve)); }

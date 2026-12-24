import assert from 'node:assert/strict';
import {readFileSync} from 'node:fs';
import {chromium, firefox} from 'playwright';

const root = new URL('../', import.meta.url);
const out = new URL('../build/dec23-release/B008/async-view-effect-helpers/', import.meta.url);
const wasm = readFileSync(new URL('client.wasm', out));
const image = readFileSync(new URL('state.bin', out));
const initial = readFileSync(new URL('initial.html', out), 'utf8');
const manifest = JSON.parse(readFileSync(new URL('manifest.json', out), 'utf8'));
const bindingIds = Object.fromEntries(['input', 'result', 'isEven'].map(name => {
  const field = manifest.fields.find(field => field.name === name);
  assert(field, name);
  const matches = manifest.bindings.filter(binding => binding.deps === 2 ** field.id);
  assert.equal(matches.length, 1, name);
  return [name, matches[0].id];
}));
const port = 5589;
for (const [name, browserType] of [['chromium', chromium], ['firefox', firefox]]) {
  const browser = await browserType.launch({headless:true, executablePath: browserType.executablePath()});
  try {
    const page = await browser.newPage();
    const errors = [];
    page.on('pageerror', error => errors.push(String(error)));
    page.on('console', message => { if (message.type() === 'error') errors.push(message.text()); });
    await page.route(`http://127.0.0.1:${port}/**`, async route => {
      const path = new URL(route.request().url()).pathname;
      if (path === '/') return route.fulfill({status:200, contentType:'text/html', body:
        `<!doctype html><body><div id="solid-view">${initial}</div><script id="effect-proof-state" type="application/octet-stream">${Buffer.from(image).toString('base64')}</script><script type="module">
          import {createSolid} from '/packages/browser/solid-bridge.js';
          const pending=[]; const effectLines=[]; const effectSnapshots=[]; window.pending=pending; window.effectLines=effectLines; window.effectSnapshots=effectSnapshots;
          const bindingIds=${JSON.stringify(bindingIds)};
          window.readView=()=>Object.fromEntries(Object.entries(bindingIds).map(([name,id])=>[name,document.querySelector('[data-gs-text="'+id+'"]')?.textContent]));
          const decoder=new TextDecoder(); let stdoutBuffer='';
          const wasm=await WebAssembly.compile(await (await fetch('/client.wasm')).arrayBuffer());
          const image=Uint8Array.from(atob(document.querySelector('#effect-proof-state').textContent.trim()), c=>c.charCodeAt(0));
          window.app=await createSolid(wasm,image,{writeStdout(bytes){ stdoutBuffer+=decoder.decode(bytes,{stream:true}); const lines=stdoutBuffer.split(String.fromCharCode(10)); stdoutBuffer=lines.pop(); for(const line of lines) if(line) { effectLines.push(line); effectSnapshots.push({line, view:window.readView()}); } }, fetch:(url,options)=>new Promise((resolve,reject)=>pending.push({url,options,resolve,reject}))});
          window.app.bind(); window.ready=true;
        </script></body>`});
      if (path === '/client.wasm') return route.fulfill({status:200, contentType:'application/wasm', body:wasm});
      if (path === '/favicon.ico') return route.fulfill({status:204, body:''});
      const file = new URL(`.${path}`, root);
      return route.fulfill({status:200, body:readFileSync(file), contentType:path.endsWith('.js')?'text/javascript':'application/octet-stream'});
    });
    await page.goto(`http://127.0.0.1:${port}/`);
    await page.waitForFunction(() => globalThis.ready === true);
    assert.deepEqual(errors, []);
    assert.equal(await page.evaluate(() => app.accepted), true);
    assert.equal(await page.evaluate(() => pending.length), 0);
    assert.deepEqual(await page.evaluate(() => effectLines), ['effect-value=10', 'effect-flag=true']);
    for (const snapshot of await page.evaluate(() => effectSnapshots)) assert.deepEqual(snapshot.view, {input:'1', result:'10', isEven:'true'});
    assert.equal(await page.evaluate(() => app.metrics.textWrites.length), 0);
    await page.getByRole('button', {name:'Change input', exact:true}).click();
    await page.waitForFunction(() => pending.length === 1);
    assert.equal(await page.getByText('10', {exact:true}).count(), 1);
    assert.equal(await page.evaluate(() => effectLines.length), 2);
    await page.evaluate(() => pending[0].resolve(new Response('11')));
    await page.getByText('11', {exact:true}).waitFor();
    await page.waitForFunction(() => effectLines.length === 4);
    assert.deepEqual(await page.evaluate(() => effectLines.slice(-2)), ['effect-value=11', 'effect-flag=false']);
    for (const snapshot of await page.evaluate(() => effectSnapshots.slice(-2))) assert.deepEqual(snapshot.view, {input:'2', result:'11', isEven:'false'});
    await page.getByRole('button', {name:'Refresh result', exact:true}).click();
    await page.waitForFunction(() => pending.length === 2);
    const before = await page.evaluate(() => ({effects:effectLines.length, writes:app.metrics.textWrites.length, result:[...document.querySelectorAll('[data-gs-text]')].map(node=>node.textContent)}));
    await page.evaluate(() => pending[1].resolve(new Response('11')));
    await page.waitForTimeout(30);
    assert.deepEqual(await page.evaluate(() => ({effects:effectLines.length, writes:app.metrics.textWrites.length, result:[...document.querySelectorAll('[data-gs-text]')].map(node=>node.textContent)})), before);
    await page.getByRole('button', {name:'Refresh result', exact:true}).click();
    await page.waitForFunction(() => pending.length === 3);
    await page.evaluate(() => pending[2].resolve(new Response('unavailable', {status:503})));
    await page.waitForFunction(() => app.exports.status() === 3);
    assert.equal(await page.evaluate(() => effectLines.length), 4);
    assert.deepEqual(await page.evaluate(() => readView()), {input:'2', result:'11', isEven:'false'});
    await page.getByRole('button', {name:'Refresh result', exact:true}).click();
    await page.waitForFunction(() => pending.length === 4);
    await page.evaluate(() => pending[3].resolve(new Response('12')));
    await page.waitForFunction(() => effectLines.length === 6);
    assert.deepEqual(await page.evaluate(() => effectLines.slice(-2)), ['effect-value=12', 'effect-flag=true']);
    for (const snapshot of await page.evaluate(() => effectSnapshots.slice(-2))) assert.deepEqual(snapshot.view, {input:'2', result:'12', isEven:'true'});
    await page.getByRole('button', {name:'Refresh result', exact:true}).click();
    await page.waitForFunction(() => pending.length === 5);
    const held = await page.evaluate(() => ({effects:effectLines.length, writes:app.metrics.textWrites.length}));
    assert.equal(await page.evaluate(() => pending[4].options.signal.aborted), false);
    await page.evaluate(() => app.dispose());
    assert.equal(await page.evaluate(() => pending[4].options.signal.aborted), true);
    await page.evaluate(() => pending[4].resolve(new Response('99')));
    await page.waitForTimeout(30);
    assert.deepEqual(await page.evaluate(() => ({effects:effectLines.length, writes:app.metrics.textWrites.length})), {effects:held.effects, writes:held.writes});
    assert.deepEqual(errors, []);
    console.log(`PASS ${name} static async-view effect helpers, DOM-before-effect, retained failure/retry and disposal`);
  } finally { await browser.close(); }
}

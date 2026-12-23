import assert from 'node:assert/strict';
import http from 'node:http';
import {readFileSync} from 'node:fs';
import {chromium, firefox} from 'playwright';
import {ports} from './ports.mjs';

const root = process.cwd();
const out = `${root}/build/logical-refs`;
const wasm = readFileSync(`${out}/client.wasm`);
const state = readFileSync(`${out}/initial.bin`).toString('base64');
const html = readFileSync(`${out}/initial.html`, 'utf8').replace('<main ', '<main class="ref-view" ');
const twoOut = `${out}/two-components-out`;
const twoWasm = readFileSync(`${twoOut}/client.wasm`);
const twoState = readFileSync(`${twoOut}/initial.bin`).toString('base64');
const twoHtml = readFileSync(`${twoOut}/initial.html`, 'utf8');
const files = new Map([
  ['/logical.wasm', ['application/wasm', wasm]],
  ['/two.wasm', ['application/wasm', twoWasm]],
  ['/solid-bridge.js', ['text/javascript', readFileSync(`${root}/packages/browser/solid-bridge.js`)]],
  ['/bindings.js', ['text/javascript', readFileSync(`${out}/bindings.js`)]],
  ['/browser-host.js', ['text/javascript', readFileSync(`${out}/browser-host.js`)]],
  ['/vendor/runtime.js', ['text/javascript', readFileSync(`${root}/packages/browser/vendor/runtime.js`)]],
  ['/vendor/memory.js', ['text/javascript', readFileSync(`${root}/packages/browser/vendor/memory.js`)]],
  ['/vendor/float.js', ['text/javascript', readFileSync(`${root}/packages/browser/vendor/float.js`)]],
  ['/vendor/math.js', ['text/javascript', readFileSync(`${root}/packages/browser/vendor/math.js`)]],
]);
const page = `<!doctype html><html><body><section id="app-a">${html}</section><section id="app-b">${html}</section><section id="app-two">${twoHtml}</section><script type="module">
import {createSolid} from '/solid-bridge.js';
const image=Uint8Array.from(atob('${state}'),c=>c.charCodeAt(0));
const a=await createSolid('/logical.wasm',image.slice(),{mountRoot:document.querySelector('#app-a')});
const b=await createSolid('/logical.wasm',image.slice(),{mountRoot:document.querySelector('#app-b')});
const two=await createSolid('/two.wasm',Uint8Array.from(atob('${twoState}'),c=>c.charCodeAt(0)),{mountRoot:document.querySelector('#app-two')});
a.bind(); b.bind(); two.bind(); globalThis.refApps={a,b,two}; globalThis.makeRefApp=createSolid; globalThis.refImage=image;
</script></body></html>`;
const server = http.createServer((req, res) => {
  const path = new URL(req.url, 'http://127.0.0.1').pathname;
  if (path === '/') { res.writeHead(200, {'content-type':'text/html'}); res.end(page); return; }
  const item = files.get(path);
  if (!item) { res.writeHead(404); res.end(); return; }
  res.writeHead(200, {'content-type':item[0]}); res.end(item[1]);
});
await new Promise(resolve => server.listen(ports.site, '127.0.0.1', resolve));
try {
  for (const [name, type] of [['chromium', chromium], ['firefox', firefox]]) {
    const browser = await type.launch({headless:true});
    try {
      const pageView = await browser.newPage();
      const errors = [];
      pageView.on('pageerror', error => errors.push(error.message));
      pageView.on('console', message => { if (message.type() === 'error') errors.push(`console: ${message.text()}`); });
      await pageView.goto(`http://127.0.0.1:${ports.site}/`);
      try {
        await pageView.waitForFunction(() => globalThis.refApps?.a?.accepted && globalThis.refApps?.b?.accepted, null, {timeout:5000});
      } catch (error) {
        throw new Error(`${name} activation failed: ${errors.join(' | ')}; state=${await pageView.evaluate(() => JSON.stringify({apps:Boolean(globalThis.refApps), a:globalThis.refApps?.a?.accepted, b:globalThis.refApps?.b?.accepted}))}`);
      }
      const fieldA = pageView.locator('#app-a input[data-gs-ref="0"]');
      const fieldB = pageView.locator('#app-b input[data-gs-ref="0"]');
      const buttonA = pageView.locator('#app-a button');
      const buttonB = pageView.locator('#app-b button');
      assert.equal(await fieldA.count(), 1); assert.equal(await fieldB.count(), 1);
      await pageView.locator('body').click({position:{x:2,y:2}});
      await buttonA.click();
      assert.equal(await pageView.evaluate(() => document.activeElement === document.querySelector('#app-a input')), true, `${name} app A focuses its own node`);
      await pageView.locator('body').click({position:{x:2,y:2}});
      await buttonB.click();
      assert.equal(await pageView.evaluate(() => document.activeElement === document.querySelector('#app-b input')), true, `${name} app B focuses its own node`);
      await pageView.locator('body').click({position:{x:2,y:2}});
      assert.equal(await pageView.evaluate(() => { refApps.two.exports.event(0); return document.activeElement === document.querySelector('#app-two button[data-gs-ref="0"]'); }), true, `${name} first same-app component ref focuses its own node`);
      await pageView.locator('body').click({position:{x:2,y:2}});
      assert.equal(await pageView.evaluate(() => { refApps.two.exports.event(1); return document.activeElement === document.querySelectorAll('#app-two button')[1]; }), true, `${name} second same-app component ref focuses its own node`);
      const diagnostics = await pageView.evaluate(() => {
        const first = document.querySelector('#app-two button');
        first.focus = () => { throw Error('expected checked focus failure'); };
        first.click();
        const before = refApps.two.metrics.refFailures.length;
        document.querySelector('#app-two button[data-gs-click="2"]').click();
        return {before, after: refApps.two.metrics.refFailures.length, status: refApps.two.exports.ref_diagnostic()};
      });
      assert.equal(diagnostics.before, 1);
      assert.equal(diagnostics.after, 1, 'a later ordinary event does not repeat an old ref failure');
      assert.equal(diagnostics.status, 0, 'the diagnostic belongs to the current dispatch');
      await pageView.waitForFunction(() => document.querySelector('#app-two p')?.textContent === '1');
      await pageView.evaluate(() => refApps.a.dispose());
      assert.equal(await pageView.evaluate(() => refApps.a.exports.event(0)), 0n, `${name} disposed app ignores late event`);
      const failures = await pageView.evaluate(async () => {
        const missingRoot = document.createElement('main'); document.body.append(missingRoot);
        const missing = await makeRefApp('/logical.wasm', refImage.slice(), {mountRoot:missingRoot});
        const missingAccepted = missing.accepted; missing.dispose();
        const wrongRoot = document.createElement('main');
        const svg = document.createElementNS('http://www.w3.org/2000/svg','svg');
        svg.dataset.gsRef='0'; svg.dataset.gsClick='0'; wrongRoot.append(svg); document.body.append(wrongRoot);
        const wrong = await makeRefApp('/logical.wasm', refImage.slice(), {mountRoot:wrongRoot}); wrong.bind(); svg.dispatchEvent(new MouseEvent("click",{bubbles:true}));
        const wrongStatus = wrong.exports.ref_diagnostic(); const wrongFailures = wrong.metrics.refFailures.length; wrong.dispose();
        const throwingRoot = document.createElement('main'); const button = document.createElement('button');
        button.dataset.gsRef='0'; button.dataset.gsClick='0'; button.focus=()=>{ throw new Error('blocked focus'); };
        throwingRoot.append(button); document.body.append(throwingRoot);
        const throwing = await makeRefApp('/logical.wasm', refImage.slice(), {mountRoot:throwingRoot}); throwing.bind(); button.click();
        const throwingStatus = throwing.exports.ref_diagnostic(); const throwingFailures = throwing.metrics.refFailures.length; throwing.dispose();
        return {missingAccepted,wrongStatus,wrongFailures,throwingStatus,throwingFailures};
      });
      assert.equal(failures.missingAccepted, false, `${name} missing ref rejects activation`);
      assert.notEqual(failures.wrongStatus, 0, `${name} wrong DOM type reports checked failure`);
      assert.equal(failures.wrongFailures, 1, `${name} wrong DOM type reaches bridge diagnostics`);
      assert.notEqual(failures.throwingStatus, 0, `${name} DOM exception reports checked failure`);
      assert.equal(failures.throwingFailures, 1, `${name} DOM exception reaches bridge diagnostics`);
      assert.deepEqual(errors, []);
      console.log(`PASS ${name} scoped logical ref focus, isolation, disposal`);
    } finally { await browser.close(); }
  }
} finally { await new Promise(resolve => server.close(resolve)); }

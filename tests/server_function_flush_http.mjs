import assert from 'node:assert/strict';
import {readFileSync, writeFileSync} from 'node:fs';
import path from 'node:path';
import {createHash} from 'node:crypto';
import {chromium, firefox} from 'playwright';
import {ports, testPort} from './ports.mjs';

const out = path.resolve(process.env.GANDR_RPC_FLUSH_HTTP_OUT || 'build/server-function-flush-http');
const origin = process.env.GANDR_RPC_FLUSH_HTTP_ORIGIN || `http://127.0.0.1:${ports.site}`;
assert.equal(new URL(origin).hostname, '127.0.0.1');
testPort(new URL(origin).port, ports.site);
const manifest = JSON.parse(readFileSync(path.join(out, 'generated/manifest.json')));
const registry = JSON.parse(readFileSync(path.join(out, 'generated/server-functions.json')));
const endpoint = registry.functions.find(item => item.name === 'getScore')?.url;
assert(endpoint);
const bindings = Object.fromEntries(['input', 'score', 'local', 'seen'].map(name => {
  const field = manifest.fields.find(item => item.name === name);
  assert(field, name);
  const matches = manifest.bindings.filter(item => BigInt(item.deps) === (1n << BigInt(field.id)));
  assert.equal(matches.length, 1, name);
  return [name, matches[0].id];
}));
const checks = [];
const http = async url => {
  const response = await fetch(origin + url);
  assert.equal(response.status, 200, `${url}: ${await response.clone().text()}`);
  return response;
};
const backend = async () => (await http('/test/state')).json();
async function waitBackend(predicate, label) {
  for (let i = 0; i < 100; i++) {
    const state = await backend();
    if (predicate(state)) return state;
    await new Promise(resolve => setTimeout(resolve, 20));
  }
  assert.fail(`${label}: ${JSON.stringify(await backend())}`);
}

for (const [name, type] of [['chromium', chromium], ['firefox', firefox]]) {
  const browser = await type.launch({headless: true});
  try {
    const plain = await browser.newContext({javaScriptEnabled: false});
    const ssr = await plain.newPage();
    const response = await ssr.goto(origin + '/server-functions');
    assert.equal(response.status(), 200);
    for (const [field, value] of Object.entries({input:'1', score:'8675312', local:'0', seen:'0'})) {
      assert.equal(await ssr.locator(`[data-gs-text="${bindings[field]}"]`).textContent(), value);
    }
    await plain.close();
    const page = await browser.newPage();
    const errors = [];
    page.on('pageerror', error => errors.push(String(error)));
    page.on('console', message => { if (message.type() === 'error') errors.push(message.text()); });
    await page.addInitScript(() => {
      window.flushTrace = [];
      window.flushRequests = [];
      const descriptor = Object.getOwnPropertyDescriptor(Node.prototype, 'textContent');
      Object.defineProperty(Node.prototype, 'textContent', {...descriptor, set(value) {
        if (this instanceof Element && this.hasAttribute('data-gs-text')) {
          flushTrace.push(['dom', this.getAttribute('data-gs-text'), String(value)]);
        }
        descriptor.set.call(this, value);
      }});
      const log = console.log.bind(console);
      let stdout = '';
      console.log = (...args) => {
        stdout += args.map(String).join(' ');
        let end;
        while ((end = stdout.indexOf('\n')) >= 0) {
          const line = stdout.slice(0, end); stdout = stdout.slice(end + 1);
          if (line.startsWith('rpc-flush-local=')) flushTrace.push(['effect', line]);
        }
        log(...args);
      };
      const fetchNative = fetch.bind(window);
      window.fetch = (url, options) => {
        if (!String(url).includes('/_gsx/rpc/')) return fetchNative(url, options);
        const request = {url: String(url), method: options.method, headers: options.headers,
          body: typeof options.body === 'string' ? options.body : new TextDecoder().decode(options.body),
          aborted: options.signal.aborted, status: null, response: null};
        flushRequests.push(request);
        options.signal.addEventListener('abort', () => { request.aborted = true; }, {once:true});
        return fetchNative(url, options).then(async response => {
          request.status = response.status;
          request.cacheControl = response.headers.get('cache-control');
          request.response = await response.clone().text();
          return response;
        });
      };
    });
    const navigation = await page.goto(origin + '/server-functions');
    assert.equal(navigation.status(), 200);
    await page.waitForFunction(() => window.gooseSolid?.accepted === true);
    const view = () => page.evaluate(ids => Object.fromEntries(Object.entries(ids).map(([key,id]) =>
      [key, document.querySelector(`[data-gs-text="${id}"]`).textContent])), bindings);
    const initial = {input:'1', score:'8675312', local:'0', seen:'0'};
    assert.deepEqual(await view(), initial);
    assert.deepEqual(await page.evaluate(() => flushRequests), [], 'SSR resumes without an RPC');
    assert.equal(await page.evaluate(() => gooseSolid.metrics.textWrites.length), 0);
    assert.deepEqual(await page.evaluate(() => flushTrace), [['effect', 'rpc-flush-local=0']]);

    const inline = await page.evaluate(() => {
      flushTrace.length = 0;
      [...document.querySelectorAll('button')].find(node => node.textContent === 'Inline flush').click();
      return {trace: [...flushTrace], writes: gooseSolid.metrics.textWrites.length};
    });
    assert.deepEqual(inline.trace, [
      ['dom', String(bindings.local), '1'], ['effect', 'rpc-flush-local=1'],
      ['dom', String(bindings.local), '2'], ['effect', 'rpc-flush-local=2'],
    ], 'both DOM/effect publications finish before the DOM handler returns');
    assert.equal(inline.writes, 2);
    await page.waitForFunction(id => document.querySelector(`[data-gs-text="${id}"]`).textContent === '2', bindings.seen);
    const retained = {...initial, local:'2', seen:'2'};
    assert.deepEqual(await view(), retained);
    const beforePending = await page.evaluate(() => ({writes:gooseSolid.metrics.textWrites.length, effects:flushTrace.filter(row => row[0] === 'effect')}));
    await page.getByRole('button', {name:'Refresh RPC', exact:true}).click();
    await waitBackend(state => state.activeKeys.includes(2), `${name} first held backend request`);
    assert.deepEqual(await view(), retained);
    assert.equal(await page.evaluate(() => gooseSolid.metrics.textWrites.length), beforePending.writes);
    await page.getByRole('button', {name:'Refresh RPC', exact:true}).click();
    const superseded = await waitBackend(state => state.closedKeys.includes(2) && !state.activeKeys.includes(2) && state.activeKeys.includes(3), `${name} supersession cancels native backend`);
    assert(!superseded.releasedKeys.includes(2), 'supersession closes an unreplied backend request');
    assert.deepEqual(await view(), retained);
    assert.equal(await page.evaluate(() => flushRequests.length), 2);
    assert.deepEqual(await page.evaluate(() => flushRequests.map(item => ({body:item.body,aborted:item.aborted}))),
      [{body:'2\n3',aborted:true}, {body:'3\n3',aborted:false}]);
    for (const request of await page.evaluate(() => flushRequests)) {
      assert.equal(new URL(request.url, origin).pathname, endpoint);
      assert.equal(request.method, 'POST');
      assert.equal(request.headers['X-GSX-RPC'], '1');
    }
    assert.equal((await fetch(origin + '/test/release/2')).status, 409, 'cancelled backend cannot reply');
    await http('/test/release/3');
    await page.waitForFunction(id => document.querySelector(`[data-gs-text="${id}"]`).textContent === '3', bindings.input);
    assert.deepEqual(await view(), {input:'3', score:'8675318', local:'2', seen:'2'});
    assert.deepEqual(await page.evaluate(() => flushRequests[1].response), '8675318');
    assert.equal(await page.evaluate(() => flushRequests[1].status), 200);
    assert.equal(await page.evaluate(() => flushRequests[1].cacheControl), 'no-store');
    assert.deepEqual(await page.evaluate(() => flushTrace.filter(row => row[0] === 'effect')), beforePending.effects);

    await page.getByRole('button', {name:'Refresh RPC', exact:true}).click();
    await waitBackend(state => state.activeKeys.includes(4), `${name} held request before disposal`);
    const disposed = await page.evaluate(() => {
      gooseSolid.dispose();
      return {trace:[...flushTrace], textWrites:[...gooseSolid.metrics.textWrites], pending:gooseSolid.tasks.pending()};
    });
    assert.equal(disposed.pending, 0);
    assert.equal(await page.evaluate(() => flushRequests[2].aborted), true);
    const drained = await waitBackend(state => state.closedKeys.includes(4) && state.activeKeys.length === 0, `${name} disposal drains native backend`);
    assert(!drained.releasedKeys.includes(4), 'disposal closes an unreplied backend request');
    assert.equal((await fetch(origin + '/test/release/4')).status, 409);
    await page.evaluate(() => { gooseSolid.exports.event(1); gooseSolid.exports.flush(); });
    await page.waitForTimeout(50);
    assert.deepEqual(await page.evaluate(() => ({trace:[...flushTrace], textWrites:[...gooseSolid.metrics.textWrites], pending:gooseSolid.tasks.pending()})), disposed);
    const requests = await page.evaluate(() => flushRequests);
    assert.deepEqual(requests.map(item => item.body), ['2\n3', '3\n3', '4\n3']);
    assert.deepEqual(requests.map(item => item.aborted), [true, false, true]);
    assert.deepEqual(errors, []);
    checks.push({engine:name,version:browser.version(),status:'passed',ssr:true,realHttp:true,
      typedRequests:requests.map(item => item.body), superseded, drained});
    console.log(`PASS ${name} real HTTP scalar RPC flush: SSR resume, inline DOM/effects, retained view, supersession and disposal cancellation`);
    await page.close();
  } finally { await browser.close(); }
}
const sha = file => createHash('sha256').update(readFileSync(path.join(out, file))).digest('hex');
writeFileSync(path.join(out, 'browser-checks.json'), JSON.stringify({checks,origin,endpoint,bindings,
  artifacts:{manifest:sha('generated/manifest.json'), registry:sha('generated/server-functions.json'), wasm:sha('generated/client.wasm')},
  limits:['Loopback test host and deterministic backend','No production deployment, authentication or general async ownership claim']}, null, 2) + '\n');

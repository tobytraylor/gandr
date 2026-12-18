// Additional behavioral tests; the upstream isKeyed command remains a separate gate.
import assert from 'node:assert/strict';
import { readFileSync, writeFileSync, readdirSync, existsSync } from 'node:fs';
import os from 'node:os';
import path from 'node:path';
import { fileURLToPath } from 'node:url';
import { execFileSync } from 'node:child_process';
import { createHash } from 'node:crypto';
import { chromium, firefox } from 'playwright';

const config = JSON.parse(readFileSync(new URL('../config/ports.json', import.meta.url)));
const url = `http://127.0.0.1:${config.benchmarks.server}/frameworks/keyed/gandr/index.html`;
const checks = [];
const engines = [];
const root = fileURLToPath(new URL('../',import.meta.url));
// A different schema, key range, markup and component verify this is a general
// compiler path rather than an application-specific table implementation.
execFileSync('python3',['scripts/build-collection-checks.py','--table'],{cwd:root,stdio:'inherit'});
execFileSync('python3',['scripts/build-collection-checks.py'],{cwd:root,stdio:'inherit'});
execFileSync('python3',['scripts/build-collection-checks.py','--removal'],{cwd:root,stdio:'inherit'});
execFileSync('python3',['scripts/build-collection-checks.py','--invalidation'],{cwd:root,stdio:'inherit'});
execFileSync('python3',['scripts/build-collection-checks.py','--dirty'],{cwd:root,stdio:'inherit'});
for (const [name, engine] of [['chromium', chromium], ['firefox', firefox]]) {
  const cache = path.join(os.homedir(), '.cache/ms-playwright');
  const revision = readdirSync(cache).filter(dir => dir.startsWith(name === 'chromium' ? 'chromium-' : 'firefox-')).sort((a,b) => b.localeCompare(a, undefined, {numeric: true}))[0];
  const executablePath = existsSync(engine.executablePath()) ? engine.executablePath()
    : path.join(cache, revision, name === 'chromium' ? 'chrome-linux64/chrome' : 'firefox/firefox');
  const browser = await engine.launch({ headless: true, executablePath });
  engines.push({name,version:browser.version()});
  try {
    const page = await browser.newPage();
    // Fulfill local correctness assets directly: no upstream checkout/server.
    await page.route('**/frameworks/keyed/gandr/**', async route => {
      const relative = new URL(route.request().url()).pathname.split('/frameworks/keyed/gandr/')[1];
      if (relative === 'index.html') return route.fulfill({contentType:'text/html',body:'<!doctype html><style>.glyphicon-remove::before{content:"×"}</style><div id="main"></div><script type="module">import {createCollection} from "./collection-bridge.js";try{globalThis.gooseCollection=await createCollection("./app.wasm");}catch(e){globalThis.gooseCollectionError=String(e);throw e;}</script>'});
      const file = relative === 'app.wasm' ? path.join(root,'build/table_checks/app.wasm')
        : relative === 'collection-bridge.js' ? path.join(root,'packages/browser/collection-bridge.js')
        : /^vendor\/[A-Za-z0-9._-]+$/.test(relative) ? path.join(root,'packages/browser',relative) : null;
      if (!file) return route.abort();
      return route.fulfill({path:file,contentType:relative.endsWith('.wasm')?'application/wasm':'text/javascript'});
    });
    await page.addInitScript(() => {
      const parse = Range.prototype.createContextualFragment;
      globalThis.templateParses = 0;
      Range.prototype.createContextualFragment = function(...args) { templateParses++; return parse.apply(this,args); };
      const instantiate = WebAssembly.instantiateStreaming;
      WebAssembly.instantiateStreaming = function(source,imports) {
        globalThis.collectionHost = imports.env;
        return instantiate.call(this,source,imports);
      };
    });
    const errors = [];
    page.on('pageerror', error => { errors.push(String(error)); console.error(error); });
    await page.goto(url);
    await page.waitForFunction(() => globalThis.gooseCollection || globalThis.gooseCollectionError);
    assert.equal(await page.evaluate(() => globalThis.gooseCollectionError), undefined);
    await page.click('#runlots');
    assert.equal(await page.locator('tbody > tr').count(), 10000);
    assert.equal(await page.locator('tbody > tr:last-of-type > td:first-child').textContent(), '10000');
    checks.push({ name: `${name}: standard 10,000-row creation` });
    assert.equal(await page.evaluate(()=>templateParses),1);
    assert.equal(await page.locator('tbody [data-gx-node]').count(),0);
    checks.push({name:`${name}: static row template parses once; cloned rows need no binding markers`});
    await page.click('#clear'); await page.click('#run');
    const initial = await page.locator('tbody > tr:nth-of-type(1) > td:nth-of-type(2) > a').textContent();
    const untouched = await page.locator('tbody > tr:nth-of-type(2) > td:nth-of-type(2) > a').textContent();
    await page.evaluate(() => {
      globalThis.retainedRow = document.querySelector('tbody > tr:nth-of-type(2)');
      globalThis.rowMutations = [];
      globalThis.rowObserver = new MutationObserver(records => rowMutations.push(...records));
      rowObserver.observe(document.querySelector('tbody'), { childList: true });
    });
    await page.click('#update');
    assert.equal(await page.locator('tbody > tr:nth-of-type(1) > td:nth-of-type(2) > a').textContent(), initial+' !!!');
    assert.equal(await page.locator('tbody > tr:nth-of-type(2) > td:nth-of-type(2) > a').textContent(), untouched);
    assert.equal(await page.evaluate(() => rowMutations.length), 0);
    checks.push({ name: `${name}: selective stored-string updates preserve other rows` });
    await page.click('tbody > tr:nth-of-type(2) > td:nth-of-type(2) > a');
    assert.equal(await page.locator('tbody > tr.danger').count(), 1);
    await page.click('#swaprows');
    assert.equal(await page.evaluate(() => document.querySelector('tbody > tr:nth-of-type(999)') === retainedRow), true);
    assert.equal(await page.locator('tbody > tr:nth-of-type(999)').getAttribute('class'), 'danger');
    assert.equal(await page.evaluate(() => rowMutations.filter(r => r.removedNodes.length).length), 2);
    checks.push({ name: `${name}: keyed swap retains selected node and moves only two rows` });
    await page.click('tbody > tr:first-of-type > td:nth-of-type(2) > a');
    assert.equal(await page.locator('tbody > tr:first-of-type').getAttribute('class'),'danger');
    assert.equal(await page.locator('tbody > tr.danger').count(),1);
    await page.click('tbody > tr:nth-of-type(999) > td:nth-of-type(2) > a');
    assert.equal(await page.locator('tbody > tr:nth-of-type(999)').getAttribute('class'),'danger');
    assert.equal(await page.locator('tbody > tr.danger').count(),1);
    checks.push({name:`${name}: key routing after pure reorder reuses the committed identity index`});
    const stale = await page.evaluate(() => {
      const action = retainedRow.querySelector('[data-gx-click]');
      return [Number(action.dataset.gxClick), Number(retainedRow.dataset.gxSlot), retainedRow.dataset.gxGeneration];
    });
    await page.click('tbody > tr:nth-of-type(999) > td:nth-of-type(3) > a > span');
    assert.equal(await page.locator('tbody > tr').count(), 999);
    await page.click('#add');
    assert.equal(await page.locator('tbody > tr').count(), 1999);
    const selectedBefore = await page.locator('tbody > tr.danger').count();
    await page.evaluate(([id, slot, generation]) => {
      gooseCollection.exports.event(id, slot, BigInt(generation)); gooseCollection.exports.flush();
    }, stale);
    assert.equal(await page.locator('tbody > tr.danger').count(), selectedBefore);
    checks.push({ name: `${name}: removed-generation callback cannot act on a reused slot` });
    const staged = await page.evaluate(() => {
      const id = Number(document.getElementById('clear').dataset.gxClick);
      const before = gooseCollection.exports.row_count();
      gooseCollection.exports.event(id, -1, 0n);
      return [Number(before), Number(gooseCollection.exports.row_count()), document.querySelectorAll('tbody>tr').length];
    });
    assert.deepEqual(staged, [1999, 1999, 1999]);
    await page.waitForFunction(() => document.querySelectorAll('tbody>tr').length === 0);
    checks.push({ name: `${name}: event writes commit on the microtask boundary` });
    await page.click('#run');
    assert.equal(await page.locator('tbody > tr:first-of-type > td:first-child').textContent(), '12001');
    assert.equal(await page.evaluate(() => Number(gooseCollection.exports.diagnostic())), 0);
    await page.evaluate(() => gooseCollection.dispose());
    assert.equal(await page.locator('#main > *').count(), 0);
    assert.deepEqual(errors, []);
    checks.push({ name: `${name}: monotonic IDs, disposal and no browser errors` });
    await page.route('**/collection-checks.html',route=>route.fulfill({contentType:'text/html',body:`<!doctype html><div id="main"></div><script type="module">
      import {createCollection} from '/frameworks/keyed/gandr/collection-bridge.js';
      globalThis.gooseCollection=await createCollection('/collection-checks.wasm');</script>`}));
    await page.route('**/collection-checks.wasm',route=>route.fulfill({contentType:'application/wasm',body:readFileSync(path.join(root,'build/collection_checks/app.wasm'))}));
    await page.goto(new URL('/collection-checks.html',url).href);
    await page.waitForFunction(()=>globalThis.gooseCollection);
    await page.click('#seed');
    assert.equal(await page.locator('#size').textContent(),'3');
    assert.equal(await page.locator('#boolean').isDisabled(),false);
    assert.deepEqual(await page.locator('li').evaluateAll(nodes=>nodes.map(node=>node.title)),['0','-4','99']);
    assert.equal(await page.locator('li:nth-of-type(2) strong').textContent(),'<日本語 & café>');
    assert.equal(await page.locator('li strong > *').count(),0);
    assert.deepEqual(await page.locator('li .row-ready').evaluateAll(nodes=>nodes.map(n=>n.disabled)),[true,false,true]);
    assert.equal(await page.locator('li:first-of-type em').textContent(),'static');
    await page.click('#toggle');
    assert.deepEqual(await page.locator('li .row-ready').evaluateAll(nodes=>nodes.map(n=>n.disabled)),[false,true,false]);
    checks.push({name:`${name}: compiled paths cross static text/elements and preserve boolean attribute updates`});
    assert.deepEqual(await page.evaluate(()=>{
      const before=document.getElementById('main').innerHTML;
      const slot=Number(document.querySelector('li').dataset.gxSlot);
      return [[slot,0],[-2,0],[-1,99999]].map(([owner,binding])=>{
        try{collectionHost.host_collection_binding(owner,binding,0n);return false;}
        catch{return document.getElementById('main').innerHTML===before;}
      });
    }),[true,true,true]);
    checks.push({name:`${name}: cached binding IDs reject wrong owners and unknown metadata without changing DOM`});
    const input=page.locator('li:first-of-type input'); await input.fill('uncontrolled value');
    await page.evaluate(()=>{globalThis.originalInput=document.querySelector('li input');originalInput.focus();});
    await page.click('#reverse');
    assert.equal(await page.locator('li:last-of-type input').inputValue(),'uncontrolled value');
    assert.equal(await page.evaluate(()=>document.querySelector('li:last-of-type input')===originalInput),true);
    checks.push({name:`${name}: independent schema, zero/negative keys, child component, escaped UTF-8 and input identity`});
    await page.click('#invalid');
    assert.deepEqual(await page.locator('li').evaluateAll(nodes=>nodes.map(node=>node.title)),['99','-4','0']);
    assert.equal(await page.locator('li:nth-of-type(2) strong').textContent(),'valid prior draft');
    assert.equal(await page.locator('#continued').textContent(),'false');
    assert.equal(await page.evaluate(()=>gooseCollection.exports.diagnostic()),1);
    assert.deepEqual(errors,[]);
    checks.push({name:`${name}: invalid draft preserves prior staged work and stops the remaining event`});
    await page.click('li:first-of-type > button');
    assert.deepEqual(await page.locator('li').evaluateAll(nodes=>nodes.map(node=>node.title)),['-4','0']);
    assert.equal(await page.locator('#continued').textContent(),'false');
    assert.equal(await page.evaluate(()=>gooseCollection.exports.diagnostic()),0);
    assert.deepEqual(errors,[]);
    checks.push({name:`${name}: explicit flush cannot continue an event after its row scope is removed`});
    await page.click('#mixed');
    assert.deepEqual(await page.locator('li').evaluateAll(nodes=>nodes.map(node=>Number(node.title))),
      [...Array.from({length:130},(_,i)=>1000+i),0,...Array.from({length:129},(_,i)=>2000+i),-4,3000,3001]);
    assert.equal(await page.locator('li[title="0"] input').inputValue(),'uncontrolled value');
    assert(await page.evaluate(()=>document.querySelector('li[title="0"] input')===originalInput));
    assert.equal(await page.locator('li:first-of-type strong').textContent(),'<added & café>');
    assert.equal(await page.locator('li strong > *').count(),0);
    assert.deepEqual(errors,[]);
    checks.push({name:`${name}: bounded fresh batches before, between and after retained rows preserve order, escaping and input identity`});
    const rejected=await page.evaluate(()=>{
      const before=document.querySelector('ul').innerHTML;
      // The source packet is borrowed from an already-bound checked memory range,
      // then restored. These invalid packets must leave DOM/binding ownership alone.
      const memory=new Uint8Array(gooseCollection.memory.buffer);
      const original=memory.slice(0,4096);
      function test(bytes){
        memory.fill(0,0,4096);memory.set(bytes,0);
        try { collectionHost.host_collection_clone(-1,BigInt(bytes.length)<<32n);return false; }
        catch { return document.querySelector('ul').innerHTML===before; }
      }
      const truncated=new Uint8Array(4);new DataView(truncated.buffer).setUint32(0,1,true);
      const oversized=new Uint8Array(4);new DataView(oversized.buffer).setUint32(0,129,true);
      // First record is new, the second collides with an existing slot: no partial publication.
      const packet=[];
      const u32=n=>{for(let i=0;i<4;i++)packet.push((n>>>(i*8))&255);};
      const record=slot=>{
        u32(slot);packet.push(1,0,0,0,0,0,0,0);
        // Independent fixture has key attrs on li/div, title text, and disabled.
        for(const value of ['88','88','new','false']){const b=new TextEncoder().encode(value);u32(b.length);packet.push(...b);}
      };
      u32(2);record(19999);record(Number(document.querySelector('li').dataset.gxSlot));
      try{return [test(truncated),test(oversized),test(Uint8Array.from(packet))];}
      finally {memory.set(original,0);}
    });
    assert.deepEqual(rejected,[true,true,true]);
    await page.click('#toggle');assert.deepEqual(errors,[]);
    checks.push({name:`${name}: truncated, oversized and colliding clone packets cannot publish partial DOM or corrupt later updates`});
    await page.route('**/invalidation-checks.html',route=>route.fulfill({contentType:'text/html',body:`<!doctype html><div id="main"></div><script type="module">
      import {createCollection} from '/frameworks/keyed/gandr/collection-bridge.js';
      globalThis.gooseCollection=await createCollection('/invalidation-checks.wasm');</script>`}));
    await page.route('**/invalidation-checks.wasm',route=>route.fulfill({contentType:'application/wasm',body:readFileSync(path.join(root,'build/invalidation_checks/app.wasm'))}));
    await page.goto(new URL('/invalidation-checks.html',url).href);
    await page.waitForFunction(()=>globalThis.gooseCollection);
    await page.click('#seed');
    const active=()=>page.locator('li').evaluateAll(nodes=>nodes.map(n=>n.title));
    assert.deepEqual(await active(),['idle','idle','active']);
    await page.locator('li:first-of-type input').fill('keep this identity');
    await page.click('#zero');assert.deepEqual(await active(),['active','idle','idle']);
    await page.click('#negative');assert.deepEqual(await active(),['idle','active','idle']);
    await page.click('#missing');assert.deepEqual(await active(),['idle','idle','idle']);
    checks.push({name:`${name}: key-equality routing handles old/new matches, zero, negative and absent keys`});
    await page.click('#alternate');
    assert.deepEqual(await page.locator('li').evaluateAll(nodes=>nodes.map(n=>n.className)),['inside','outside','outside']);
    assert.equal(await page.locator('li:first-of-type input').inputValue(),'keep this identity');
    checks.push({name:`${name}: reversed key inequality updates independently without replacing retained DOM`});
    await page.evaluate(async()=>{
      const api=gooseCollection.exports;
      for(const id of ['zero','negative','zero'])api.event(Number(document.getElementById(id).dataset.gxClick),-1,0n);
      await Promise.resolve();
    });
    assert.deepEqual(await active(),['active','idle','idle']);
    await page.click('#invalid');assert.equal(await page.evaluate(()=>gooseCollection.exports.diagnostic()),1);
    await page.click('#negative');assert.deepEqual(await active(),['idle','active','idle']);
    checks.push({name:`${name}: batched scalar writes and rejected draft validation preserve the committed key index`});
    await page.click('#edit');
    assert.deepEqual(await page.locator('.label').allTextContents(),['hidden','hidden','hidden']);
    await page.click('#expand');
    assert.deepEqual(await page.locator('.label').allTextContents(),['changed 日本語','negative','last']);
    assert.deepEqual(await page.locator('li button').evaluateAll(nodes=>nodes.map(n=>n.disabled)),[false,false,true]);
    await page.click('#broad');
    assert.deepEqual(await page.locator('.predicate').allTextContents(),['before','before','before']);
    checks.push({name:`${name}: conditional dependency unions and general non-equality predicates update all affected rows`});
    await page.click('#rekey');
    assert.deepEqual(await page.locator('.count').allTextContents(),['10','-1','102']);
    await page.click('#zero');assert.deepEqual(await active(),['idle','idle','idle']);
    await page.click('li:first-of-type button');assert.deepEqual(await active(),['active','idle','idle']);
    await page.click('#unrelated');assert.equal(await page.locator('#unrelated-value').textContent(),'1');
    assert.deepEqual(errors,[]);
    checks.push({name:`${name}: rekeyed lookup, collection-length bindings and unrelated root updates remain coherent`});
    await page.click('#snapshot');
    assert.deepEqual(await page.locator('.count').allTextContents(),['11','0','103','1007']);
    assert.equal(await page.locator('.label').first().textContent(),'committed snapshot');
    assert.deepEqual(errors,[]);
    checks.push({name:`${name}: successive rotated drafts compose queued edits while source reads retain the committed snapshot`});
    const reuse=await page.evaluate(()=>{
      const api=gooseCollection.exports;
      const send=id=>api.event(Number(document.getElementById(id).dataset.gxClick),-1,0n);
      const cycle=()=>{send('seed');send('edit');send('invalid');send('negative');api.flush();};
      for(let i=0;i<10;i++)cycle();
      const before=gooseCollection.memory.buffer.byteLength;
      for(let i=0;i<100;i++)cycle();
      return {before,after:gooseCollection.memory.buffer.byteLength,count:Number(api.row_count()),diagnostic:api.diagnostic()};
    });
    assert.equal(reuse.after,reuse.before);assert.equal(reuse.count,3);assert.equal(reuse.diagnostic,1);
    assert.deepEqual(await active(),['idle','active','idle']);
    assert.equal(await page.locator('.label').first().textContent(),'changed 日本語');
    assert.deepEqual(errors,[]);
    checks.push({name:`${name}: repeated accept/reject/commit buffer reuse preserves values and reaches a stable Wasm memory high-water mark`});
    await page.route('**/dirty-checks.html',route=>route.fulfill({contentType:'text/html',body:`<!doctype html><div id="main"></div><script type="module">
      import {createCollection} from '/frameworks/keyed/gandr/collection-bridge.js';
      globalThis.gooseCollection=await createCollection('/dirty-checks.wasm');</script>`}));
    await page.route('**/dirty-checks.wasm',route=>route.fulfill({contentType:'application/wasm',body:readFileSync(path.join(root,'build/dirty_checks/app.wasm'))}));
    await page.goto(new URL('/dirty-checks.html',url).href);
    await page.waitForFunction(()=>globalThis.gooseCollection);
    await page.click('#seed');
    const model=Array.from({length:48},(_,i)=>({key:1000+i,title:'initial',score:0,ready:false}));
    const edit=i=>{model[i].score++;model[i].ready=!model[i].ready;model[i].title='日本語';};
    const subset=()=>{for(const i of [31,2,17,2])edit(i);model[17].title='replacement';model[17].ready=true;};
    const visits=()=>page.evaluate(()=>Number(gooseCollection.exports.test_refresh_visits()));
    const verifyDirty=async()=>assert.deepEqual(await page.locator('ul > li').evaluateAll(rows=>rows.map(r=>({
      key:Number(r.title),title:r.querySelector('strong').textContent,score:Number(r.querySelector('span').textContent),ready:r.querySelector('button').disabled
    }))),model);
    await page.evaluate(()=>{globalThis.dirtyNodes=[...document.querySelectorAll('ul > li')];});
    await page.click('#subset');subset();await verifyDirty();assert.equal(await visits(),3);
    assert(await page.evaluate(()=>dirtyNodes.every((node,i)=>node===document.querySelectorAll('ul > li')[i])));
    checks.push({name:`${name}: arbitrary unsorted/repeated subset, nested helper and whole-record replacement refresh exactly three retained rows`});
    for(let round=1;round<=12;round++){
      const changed=new Set();for(let i=0;i<9;i++){const index=(round*13+i*i*7)%48;changed.add(index);edit(index);}
      await page.click('#random');await verifyDirty();assert.equal(await visits(),changed.size);
    }
    checks.push({name:`${name}: twelve changing subsets match an independent value model and deduplicate refresh work`});
    await page.click('#noop');await verifyDirty();assert.equal(await visits(),0);
    checks.push({name:`${name}: a draft with net-zero row changes performs no retained-row refresh`});
    await page.click('#reject');subset();await verifyDirty();assert.equal(await visits(),3);
    assert.equal(await page.evaluate(()=>gooseCollection.exports.diagnostic()),1);
    checks.push({name:`${name}: rejected second draft preserves the first draft's arbitrary dirty rows`});
    await page.click('#combined');subset();await verifyDirty();assert.equal(await visits(),48);
    assert.equal(await page.locator('li.chosen').getAttribute('title'),'1047');
    checks.push({name:`${name}: combined scalar/data commit refreshes scalar dependents on otherwise clean rows`});
    await page.click('#move');[model[0],model[47]]=[model[47],model[0]];edit(12);await verifyDirty();
    assert.equal(await visits(),48);
    assert(await page.evaluate(()=>document.querySelector('li[title="1000"]')===dirtyNodes[0]));
    checks.push({name:`${name}: reorder plus data edits uses full reconciliation while preserving keyed DOM`});
    await page.click('#rebuild');for(let i=0;i<48;i++)model[i]={key:1000+i,title:'initial',score:42,ready:false};
    await verifyDirty();await page.click('#rebuild');await verifyDirty();assert.equal(await visits(),0);
    await page.click('#text-only');for(const i of [1,35])model[i].title='INITIAL';await verifyDirty();assert.equal(await visits(),2);
    await page.click('#bool-only');for(const i of [3,44])model[i].ready=true;await verifyDirty();assert.equal(await visits(),2);
    checks.push({name:`${name}: same-length text-only and boolean-only changes independently enter the dirty list`});
    await page.click('#dense');for(const row of model)row.score++;await verifyDirty();assert.equal(await visits(),48);
    await page.click('#long-text');model[0].title='x'.repeat(256);await verifyDirty();assert.equal(await visits(),1);
    await page.click('#tail-text');model[0].title='x'.repeat(255)+'y';await verifyDirty();assert.equal(await visits(),1);
    checks.push({name:`${name}: dense updates and a change in the last byte of maximum-capacity text are preserved`});
    await page.click('#cluster');for(let i=0;i<32;i++)model[(i*5)%48].score++;
    await verifyDirty();assert.equal(await visits(),48);
    checks.push({name:`${name}: density fallback preserves clean rows and every edit in a non-contiguous dense subset`});
    assert.deepEqual(errors,[]);
    checks.push({name:`${name}: rebuilding identical keys/records through opaque helpers leaves no lost changes and then refreshes zero rows`});
    await page.route('**/removal-checks.html',route=>route.fulfill({contentType:'text/html',body:`<!doctype html><div id="main"></div><script type="module">
      import {createCollection} from '/frameworks/keyed/gandr/collection-bridge.js';
      globalThis.gooseCollection=await createCollection('/removal-checks.wasm');</script>`}));
    await page.route('**/removal-checks.wasm',route=>route.fulfill({contentType:'application/wasm',body:readFileSync(path.join(root,'build/removal_checks/app.wasm'))}));
    await page.goto(new URL('/removal-checks.html',url).href);
    await page.waitForFunction(()=>globalThis.gooseCollection);
    await page.click('#seed-removal');
    const removalRows=page.locator('ul > li[data-gx-slot]');
    assert.equal(await removalRows.count(),260);
    const oldScopeGeneration=await removalRows.evaluateAll(nodes=>nodes.reduce((max,n)=>{
      const value=BigInt(n.dataset.gxGeneration);return value>max?value:max;
    },0n).toString());
    await page.locator('li[title="0"] input').fill('retained row value');
    await page.locator('#static-before').fill('static before value');
    await page.locator('#static-after').fill('static after value');
    const oldRemoval=await page.evaluate(()=>{
      globalThis.beforeControl=document.getElementById('static-before');
      globalThis.afterControl=document.getElementById('static-after');
      globalThis.keptInput=document.querySelector('li[title="0"] input');
      const row=document.querySelector('li[title="130"]');
      return [Number(row.querySelector('button').dataset.gxClick),Number(row.dataset.gxSlot),row.dataset.gxGeneration];
    });
    await page.click('#remove-runs');
    assert.deepEqual(await removalRows.evaluateAll(nodes=>nodes.map(n=>Number(n.title))),[0,1,130,259]);
    assert.equal(await page.locator('li[title="0"] input').inputValue(),'retained row value');
    assert(await page.evaluate(()=>document.querySelector('li[title="0"] input')===keptInput));
    await page.click('li[title="130"] button');
    assert.deepEqual(await removalRows.evaluateAll(nodes=>nodes.map(n=>Number(n.title))),[0,1,259]);
    checks.push({name:`${name}: bulk contiguous removal runs preserve intervening retained rows and single-row removal still works`});
    await page.evaluate(async()=>{
      beforeControl.focus();
      gooseCollection.exports.event(Number(document.getElementById('clear-removal').dataset.gxClick),-1,0n);
      await Promise.resolve();
    });
    assert.equal(await removalRows.count(),0);assert.equal(await page.locator('#removal-size').textContent(),'0');
    assert(await page.evaluate(()=>document.activeElement===beforeControl&&beforeControl===document.getElementById('static-before')&&afterControl===document.getElementById('static-after')));
    assert.equal(await page.locator('#static-before').inputValue(),'static before value');
    assert.equal(await page.locator('#static-after').inputValue(),'static after value');
    checks.push({name:`${name}: full clear preserves static siblings, edited controls, focus and root binding ownership`});
    await page.click('#clear-removal');await page.click('#seed-removal');
    await page.evaluate(async([id,slot,generation])=>{
      gooseCollection.exports.event(id,slot,BigInt(generation));await Promise.resolve();
    },oldRemoval);
    assert.equal(await removalRows.count(),260);
    assert.equal(await page.locator('#removal-size').textContent(),'260');
    checks.push({name:`${name}: repeated empty clear and reseed reject callbacks from bulk-disposed generations`});
    const rejectedRemoval=await page.evaluate(oldGeneration=>{
      const html=document.querySelector('ul').innerHTML;
      const all=[...document.querySelectorAll('ul > li[data-gx-slot]')],live=all.slice(0,2);
      const memory=new Uint8Array(gooseCollection.memory.buffer),saved=memory.slice(0,4096);
      function encode(owners,staleIndex=-1){
        const bytes=new Uint8Array(4+owners.length*12),data=new DataView(bytes.buffer);data.setUint32(0,owners.length,true);
        for(const [i,row]of owners.entries()){
          data.setUint32(4+i*12,Number(row.dataset.gxSlot),true);
          data.setBigInt64(8+i*12,BigInt(row.dataset.gxGeneration)+(i===staleIndex?1n:0n),true);
        }
        return bytes;
      }
      const packet=encode(live),duplicated=[...all];duplicated[duplicated.length-1]=all[0];
      const variants=[packet.slice(0,16),encode([live[0],live[0]]),encode(live,1),encode(duplicated),encode(all,all.length-1)];
      function rejectsClear(generation,count){
        try{collectionHost.host_collection_clear(generation,count);return false;}
        catch{return document.querySelector('ul').innerHTML===html;}
      }
      const currentGeneration=all.reduce((max,n)=>{
        const value=BigInt(n.dataset.gxGeneration);return value>max?value:max;
      },0n);
      try{return {scope:[rejectsClear(BigInt(oldGeneration),all.length),rejectsClear(currentGeneration,all.length-1)],packets:variants.map(bytes=>{
        memory.set(bytes,0);
        try{collectionHost.host_collection_remove_many(BigInt(bytes.length)<<32n);return false;}
        catch{return document.querySelector('ul').innerHTML===html;}
      })};}finally{memory.set(saved,0);}
    },oldScopeGeneration);
    assert.deepEqual(rejectedRemoval.packets,[true,true,true,true,true]);
    await page.click('li[title="0"] button');
    assert.equal(await removalRows.count(),259);assert.equal(await page.locator('#removal-size').textContent(),'259');
    assert.deepEqual(errors,[]);
    checks.push({name:`${name}: malformed, duplicate and stale bulk-removal packets leave DOM/bindings intact before a later valid update`});
    assert.deepEqual(rejectedRemoval.scope,[true,true]);
    await page.click('li[title="259"] button');
    assert.equal(await removalRows.count(),258);
    await page.click('#clear-removal');
    assert.equal(await removalRows.count(),0);assert.equal(await page.locator('#removal-size').textContent(),'0');
    assert.deepEqual(errors,[]);
    checks.push({name:`${name}: scope watermark rejects stale same-sized clears and remains valid after the newest row is removed`});
  } finally { await browser.close(); }
}
writeFileSync(new URL('../build/collections-checks.json', import.meta.url), JSON.stringify({date:new Date().toISOString(),checks,engines,
  wasmSha256:createHash('sha256').update(readFileSync(path.join(root,'build/table_checks/app.wasm'))).digest('hex')}, null, 2)+'\n');
console.log(`PASS ${checks.length} client collection checks`);

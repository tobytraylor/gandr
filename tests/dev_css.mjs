// Real installed-dev proof: CSS edits preserve modified component state.
import assert from 'node:assert/strict';
import {readFileSync,writeFileSync,mkdirSync} from 'node:fs';
import {chromium,firefox} from 'playwright';
const origin=process.env.GANDR_DEV_ORIGIN||'http://127.0.0.1:5590';
const cssPath=process.env.GANDR_DEV_CSS;assert(cssPath,'GANDR_DEV_CSS is required');
const original=readFileSync(cssPath,'utf8'),reports=[];
const originalWasm=Buffer.from(await(await fetch(origin+'/app.wasm')).arrayBuffer());
try {
  for(const [engine,type] of [['chromium',chromium],['firefox',firefox]]) {
    writeFileSync(cssPath,original+'\nbody { --gandr-dev-proof: 1; }\n');
    assert.equal((await fetch(origin+'/__gandr_dev/revision')).status,200);
    const browser=await type.launch({headless:true});
    try {
      const page=await browser.newPage(),errors=[],wasmRequests=[];
      page.on('pageerror',e=>errors.push(e.message));
      page.on('request',r=>{if(new URL(r.url()).pathname==='/app.wasm')wasmRequests.push(r.url());});
      await page.goto(origin,{waitUntil:'domcontentloaded'});
      await page.waitForFunction(()=>globalThis.gooseSolid?.accepted);
      const button=page.getByRole('button');assert.equal(await button.count(),1);
      const initial=await button.textContent();
      await button.click();await button.click();
      const active=await button.textContent();assert.notEqual(active,initial);
      await page.evaluate(()=>{globalThis.retainedCssButton=document.querySelector('button');globalThis.cssDocument=document;});
      const loads=wasmRequests.length;assert.equal(loads,1);
      for(const revision of [2,3]) {
        writeFileSync(cssPath,original+`\nbody { --gandr-dev-proof: ${revision}; }\n`);
        await page.waitForFunction(value=>getComputedStyle(document.body).getPropertyValue('--gandr-dev-proof').trim()===String(value),revision,{timeout:10000});
        assert.equal(await button.textContent(),active);
        assert(await page.evaluate(()=>retainedCssButton===document.querySelector('button')&&cssDocument===document));
        assert.equal(await page.locator('link[data-gandr-dev-css]').count(),1,'replacement does not accumulate stylesheets');
        assert.equal(wasmRequests.length,loads,'CSS edits do not fetch Wasm again');
      }
      assert.deepEqual(errors,[]);
      assert.deepEqual(Buffer.from(await(await fetch(origin+'/app.wasm')).arrayBuffer()),originalWasm);
      reports.push({engine,cssEdits:2,changedStateRetained:true,domIdentityRetained:true,wasmRequests:loads,oneStylesheet:true});
    } finally {await browser.close();}
  }
} finally {writeFileSync(cssPath,original);}
mkdirSync('build/tool-dist-proof',{recursive:true});
writeFileSync('build/tool-dist-proof/css-browser-checks.json',JSON.stringify({origin,reports,fullSuiteRun:false},null,2)+'\n');
console.log(JSON.stringify({reports}));

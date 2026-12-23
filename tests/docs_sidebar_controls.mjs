import assert from 'node:assert/strict';
import {chromium,firefox} from 'playwright';
import {existsSync,readdirSync} from 'node:fs';
import path from 'node:path';
import os from 'node:os';

const origin=process.env.GANDR_SITE_ORIGIN??'http://127.0.0.1:5575';
function executable(name,type){
  if(existsSync(type.executablePath()))return type.executablePath();
  const cache=path.join(os.homedir(),'.cache/ms-playwright');
  for(const entry of readdirSync(cache).filter(x=>x.startsWith(name==='chromium'?'chromium_headless_shell-':'firefox-')).sort().reverse()){
    const file=path.join(cache,entry,name==='chromium'?'chrome-headless-shell-linux64/chrome-headless-shell':'firefox/firefox');
    if(existsSync(file))return file;
  }
  throw Error(`Missing browser ${name}`);
}

for(const[name,type]of[['chromium',chromium],['firefox',firefox]]){
  const browser=await type.launch({headless:true,executablePath:executable(name,type)});
  try{
    const page=await browser.newPage({viewport:{width:1280,height:800},reducedMotion:'reduce'});
    await page.goto(origin+'/learn');
    await page.waitForSelector('.docs-sidebar [data-docs-expand-all]');
    const groups=page.locator('.docs-learn-links details');
    assert((await groups.count())>0);
    assert((await groups.evaluateAll(nodes=>nodes.every(node=>node.open))),'Learn groups default open');
    await page.locator('[data-docs-collapse-all]').click();
    assert((await groups.evaluateAll(nodes=>nodes.every(node=>!node.open))),'Collapse all closes Learn groups');
    assert(await page.locator('.docs-reference-links details').evaluateAll(nodes=>nodes.every(node=>node.open)), 'Learn controls preserve Reference choices');
    await page.locator('.docs-learn-links > details.docs-nav-group').first().locator(':scope > summary').click();
    assert.equal(await page.locator('.docs-learn-links > details.docs-nav-group').first().evaluate(node=>node.open),true,'Individual group reopens');
    await page.locator('[data-docs-expand-all]').click();
    assert((await groups.evaluateAll(nodes=>nodes.every(node=>node.open))),'Expand all reopens Learn groups');
    await page.locator('.nav-links a',{hasText:'Reference'}).click();
    await page.waitForURL(origin+'/reference');
    const reference=page.locator('.docs-reference-links details');
    assert((await reference.evaluateAll(nodes=>nodes.every(node=>node.open))),'Reference groups default open');
    await page.locator('[data-docs-collapse-all]').click();
    assert((await reference.evaluateAll(nodes=>nodes.every(node=>!node.open))),'Collapse all closes Reference groups');
    assert(await groups.evaluateAll(nodes=>nodes.every(node=>node.open)), 'Reference controls preserve Learn choices');
    console.log(`PASS ${name}: docs sidebar disclosure controls and defaults`);
  }finally{await browser.close();}
}

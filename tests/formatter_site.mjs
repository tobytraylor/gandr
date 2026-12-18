import assert from 'node:assert/strict';
import {existsSync, mkdirSync, readFileSync, readdirSync, writeFileSync} from 'node:fs';
import os from 'node:os';
import path from 'node:path';
import {chromium, firefox} from 'playwright';

const config=JSON.parse(readFileSync('config/ports.json','utf8'));
const origin=`http://127.0.0.1:${config.development.reactor}`;
const counter=readFileSync('website/snippets/Counter.gsx','utf8');
assert.match(counter,/<strong>\{doubled\}<\/strong>\n {16}<\/span>/);
assert(counter.split('\n').every(line=>line.length<=80));
const checks=[];
function executable(name,type){
  if(existsSync(type.executablePath()))return type.executablePath();
  const cache=path.join(os.homedir(),'.cache/ms-playwright');
  for(const dir of readdirSync(cache).filter(d=>d.startsWith(name==='chromium'?'chromium_headless_shell-':'firefox-')).sort((a,b)=>b.localeCompare(a,undefined,{numeric:true}))){
    const file=path.join(cache,dir,name==='chromium'?'chrome-headless-shell-linux64/chrome-headless-shell':'firefox/firefox');
    if(existsSync(file))return file;
  }
}
for(const[name,type]of[['chromium',chromium],['firefox',firefox]]){
  const browser=await type.launch({headless:true,executablePath:executable(name,type)});
  try{
    const page=await browser.newPage({viewport:{width:1440,height:1000}}),errors=[];
    page.on('pageerror',error=>errors.push(String(error)));
    assert.equal((await page.goto(origin+'/')).status(),200);
    await page.waitForFunction(()=>globalThis.gooseSolid?.accepted);
    assert.equal(await page.locator('#doc-hero-counter').textContent(),counter);
    checks.push({engine:name,check:'Landing source is the exact canonical 80-column Counter with aligned closing span'});
    await page.getByRole('button',{name:'+1',exact:true}).click();
    await page.waitForFunction(()=>{
      const value=document.querySelector('.live-preview > div > div');
      return value.querySelector('span').textContent==='1'&&value.querySelector('strong').textContent==='2';
    });
    await page.setViewportSize({width:390,height:844});
    assert(await page.evaluate(()=>document.documentElement.scrollWidth<=innerWidth+1));
    assert.deepEqual(errors,[]);
    checks.push({engine:name,check:'Formatted Counter resumes, updates derived value and preserves mobile page fit'});
    assert.equal((await page.goto(origin+'/examples/formatting')).status(),200);
    // This tooling page is source-only and intentionally has no Wasm owner.
    await page.locator('#example-code-panel > pre > code').waitFor();
    assert.equal(await page.locator('#example-code-panel > pre > code').textContent(),readFileSync('examples/formatting/Readable.gsx','utf8'));
    checks.push({engine:name,check:'Formatting example displays exact authored source'});
  }finally{await browser.close();}
}
const directory=process.env.GANDR_TEST_RESULTS_DIR||'build/formatter-alignment';mkdirSync(directory,{recursive:true});
writeFileSync(path.join(directory,'site-checks.json'),JSON.stringify({checks,count:checks.length,fullSuiteRun:false},null,2)+'\n');
console.log(`${checks.length} formatter site checks passed`);

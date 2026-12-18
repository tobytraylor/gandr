// Focused ICU variants publication check; no whole-site or timing sweep.
import assert from 'node:assert/strict';
import {chromium,firefox} from 'playwright';
import {existsSync,readdirSync,readFileSync,writeFileSync} from 'node:fs';
import {createHash} from 'node:crypto';
import {fileURLToPath} from 'node:url';
import path from 'node:path';
import os from 'node:os';

const root=fileURLToPath(new URL('../../../',import.meta.url));
const ports=JSON.parse(readFileSync(path.join(root,'config/ports.json')));
const origin='http://127.0.0.1:'+ports.development.reactor;
const read=file=>readFileSync(path.join(root,file),'utf8');
const readExample=file=>readFileSync(path.join(root,'extensions/i18n/examples',file),'utf8');
const expected=read('extensions/i18n/tests/variants.expected.txt');
const files=JSON.parse(read('extensions/i18n/examples/app.json')).exampleFiles;
const checks=[];
const docs=JSON.parse(read('build/documentation-examples.json')).cases;
const doc=docs.find(x=>x.id==='doc-i18n-variants');
assert.equal(doc.status,'passed');
assert.equal(doc.sourceSha256,createHash('sha256').update(read('extensions/i18n/examples/Variants.goose')).digest('hex'));

function executable(name,type){
  if(existsSync(type.executablePath()))return type.executablePath();
  const cache=path.join(os.homedir(),'.cache/ms-playwright');
  for(const item of readdirSync(cache).filter(x=>x.startsWith(name==='chromium'?'chromium_headless_shell-':'firefox-')).sort((a,b)=>b.localeCompare(a,undefined,{numeric:true}))){
    const file=path.join(cache,item,name==='chromium'?'chrome-headless-shell-linux64/chrome-headless-shell':'firefox/firefox');
    if(existsSync(file))return file;
  }
}

for(const[name,type]of[['chromium',chromium],['firefox',firefox]]){
  const browser=await type.launch({headless:true,executablePath:executable(name,type)});
  try{
    const page=await browser.newPage({viewport:{width:1280,height:1000}}),errors=[];
    page.on('pageerror',error=>errors.push(String(error)));
    const response=await page.goto(origin+'/examples/i18n-variants');
    assert.equal(response.status(),200);
    await page.waitForFunction(()=>globalThis.gooseSolid?.accepted===true);
    for(const[file,index]of files.map((file,index)=>[file,index])){
      await page.getByRole('button',{name:file,exact:true}).click();
      const panel=page.locator('#example-file-panel-'+index);
      await panel.waitFor({state:'visible'});
      assert.equal(await panel.locator('pre code').textContent(),readExample(file));
    }
    assert.equal(await page.locator('.example-output pre code').textContent(),expected);
    assert.match(await page.locator('.example-verification').textContent(),/native-output/);
    assert.equal(await page.locator('iframe').count(),0);
    checks.push({engine:name,check:'ICU variants source/catalog tabs and verified native/Wasm output match authored files'});

    await page.goto(origin+'/extensions/i18n/guide');
    assert.equal(await page.locator('h1').textContent(),'Internationalization');
    assert.match(await page.locator('main').textContent(),/plural|select/i);
    const docSource=await page.locator('.nav-source').getAttribute('href');
    await page.goto(new URL(docSource,origin).href);
    assert((await page.locator('pre code').allTextContents()).includes(read('docs/extensions/i18n/guide.md')));
    checks.push({engine:name,check:'Internationalization Learn paragraph and exact Markdown Source are published'});
    assert.deepEqual(errors,[]);
  }finally{await browser.close();}
}
writeFileSync(path.join(root,'build/i18n-review/variants-site-checks.json'),JSON.stringify({checks,fullSuiteRun:false,benchmarksRun:false},null,2)+'\n');
console.log(checks.length,'i18n variants publication observations passed');

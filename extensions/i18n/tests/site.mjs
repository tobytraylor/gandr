// Focused package publication checks; no timing or whole-site sweep.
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
const expected=read('extensions/i18n/tests/expected.txt');
const files=JSON.parse(read('extensions/i18n/app.json')).exampleFiles;
const checks=[];
const doc=JSON.parse(read('build/documentation-examples.json')).cases.find(x=>x.id==='doc-i18n-messages');
assert.equal(doc.status,'passed');
assert.equal(doc.sourceSha256,createHash('sha256').update(read('extensions/i18n/examples/Messages.goose')).digest('hex'));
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
  assert.equal((await page.goto(origin+'/extensions')).status(),200);
  await page.getByRole('link',{name:'Explore internationalization →'}).click();
  assert.equal(new URL(page.url()).pathname,'/extensions/i18n');
  assert.match(await page.locator('main').textContent(),/What remains/);
  checks.push({engine:name,check:'Extensions discovers the starter and distinguishes remaining localization work'});
  const source=await page.locator('.nav-source').getAttribute('href');
  await page.goto(new URL(source,origin).href);
  assert((await page.locator('pre code').allTextContents()).includes(read('docs/extensions/i18n/index.md')));
  checks.push({engine:name,check:'Extensions Source displays exact authored package overview'});
  await page.goto(origin+'/examples/i18n');
  await page.waitForFunction(()=>globalThis.gooseSolid?.accepted===true);
  for(const[file,index]of files.map((file,index)=>[file,index])){
   await page.getByRole('button',{name:file,exact:true}).click();
   const panel=page.locator('#example-file-panel-'+index);await panel.waitFor({state:'visible'});
   assert.equal(await panel.locator('pre code').textContent(),read('extensions/i18n/'+file));
  }
  assert.equal(await page.locator('.example-output pre code').textContent(),expected);
  assert.match(await page.locator('.example-verification').textContent(),/native-output/);
  assert.equal(await page.locator('iframe').count(),0);
  checks.push({engine:name,check:'All four real source/catalog tabs work and displayed terminal output matches the executed documentation fixture'});
  await page.goto(origin+'/extensions/i18n/guide');
  assert.equal(await page.locator('h1').textContent(),'Internationalization');
  const docSource=await page.locator('.nav-source').getAttribute('href');
  await page.goto(new URL(docSource,origin).href);
  assert((await page.locator('pre code').allTextContents()).includes(read('docs/extensions/i18n/guide.md')));
  checks.push({engine:name,check:'Building Apps guide and Source expose the actual authored Markdown'});
  await page.goto(origin+'/roadmap');
  for(const id of ['B163','B164','B165','B166'])assert.equal(await page.locator('[id="'+id+'"]').count(),1);
  await page.goto(origin+'/extensions/i18n');await page.setViewportSize({width:390,height:844});
  assert(await page.evaluate(()=>document.documentElement.scrollWidth<=innerWidth+1));
  assert.deepEqual(errors,[]);
  checks.push({engine:name,check:'Starter/follow-up roadmap anchors exist and the package page fits a phone viewport'});
 }finally{await browser.close();}
}
writeFileSync(path.join(root,'build/i18n-review/site-checks.json'),JSON.stringify({checks,fullSuiteRun:false,benchmarksRun:false},null,2)+'\n');
console.log(checks.length,'i18n publication observations passed');

// Native provider publication; no HTTP login or production-auth claim.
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
const expected=read('extensions/auth/tests/email/expected.txt');
const files=JSON.parse(read('extensions/auth/examples/email/app.json')).exampleFiles,checks=[];
const doc=JSON.parse(read('build/documentation-examples.json')).cases.find(x=>x.id==='doc-auth-email-password');
assert.equal(doc.status,'passed');
assert.equal(doc.sourceSha256,createHash('sha256').update(read('extensions/auth/examples/email/EmailPassword.goose')).digest('hex'));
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
  await page.getByRole('link',{name:'Explore auth foundations →'}).click();
  assert.equal(new URL(page.url()).pathname,'/extensions/auth');
  assert.match(await page.locator('main').textContent(),/does not verify email inbox ownership/);
  checks.push({engine:name,check:'Extensions discovers native sessions and distinguishes them from identity verification'});
  const source=await page.locator('.nav-source').getAttribute('href');
  await page.goto(new URL(source,origin).href);
  assert((await page.locator('pre code').allTextContents()).includes(read('docs/extensions/auth/index.md')));
  checks.push({engine:name,check:'Extensions Source displays the exact authored package overview'});
  await page.goto(origin+'/examples/email-password');
  await page.waitForFunction(()=>globalThis.gooseSolid?.accepted===true);
  for(const[file,index]of files.map((file,index)=>[file,index])){
   await page.getByRole('button',{name:file,exact:true}).click();
   const panel=page.locator('#example-file-panel-'+index);await panel.waitFor({state:'visible'});
   assert.equal(await panel.locator('pre code').textContent(),read('extensions/auth/examples/email/'+file));
  }
  const output=await page.locator('.example-output pre code').textContent();
  assert.equal(output,expected);assert(!/[a-f0-9]{64}/i.test(output));
  assert.match(await page.locator('.example-verification').textContent(),/native-output/);
  assert.match(await page.locator('.example-scope').textContent(),/inbox ownership/);
  assert.equal(await page.locator('iframe').count(),0);
  checks.push({engine:name,check:'Five exact source/config/provider tabs and verified enrollment/login output; no fake browser login'});
  await page.goto(origin+'/extensions/auth/guide');
  assert.equal(await page.locator('h1').textContent(),'Authentication foundations');
  const docSource=await page.locator('.nav-source').getAttribute('href');
  await page.goto(new URL(docSource,origin).href);
  assert((await page.locator('pre code').allTextContents()).includes(read('docs/extensions/auth/guide.md')));
  checks.push({engine:name,check:'Auth guide and Source expose the actual authored Markdown'});
  await page.goto(origin+'/roadmap');
  for(const id of ['B168','B169','B170','B171'])assert.equal(await page.locator('[id="'+id+'"]').count(),1);
  await page.goto(origin+'/extensions/auth');await page.setViewportSize({width:390,height:844});
  assert(await page.evaluate(()=>document.documentElement.scrollWidth<=innerWidth+1));
  assert.deepEqual(errors,[]);
  checks.push({engine:name,check:'Auth starter/follow-up roadmap anchors exist and the package page fits a phone viewport'});
 }finally{await browser.close();}
}
writeFileSync(path.join(root,'build/auth-review/email-site-checks.json'),JSON.stringify({checks,fullSuiteRun:false,benchmarksRun:false},null,2)+'\n');
console.log(checks.length,'native provider publication observations passed');

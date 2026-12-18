// Focused B025 publication check. Requires the documentation server and the
// generated site artifacts; it does not run the full browser suite.
import assert from 'node:assert/strict';
import {chromium, firefox} from 'playwright';
import {existsSync, mkdirSync, readdirSync, readFileSync, writeFileSync} from 'node:fs';
import {createHash} from 'node:crypto';
import {fileURLToPath} from 'node:url';
import path from 'node:path';
import os from 'node:os';

const root=fileURLToPath(new URL('../../../',import.meta.url));
const ports=JSON.parse(readFileSync(path.join(root,'config/ports.json')));
const origin='http://127.0.0.1:'+ports.development.reactor;
const packageRoot=path.join(root,'extensions/db/async');
const files=JSON.parse(readFileSync(path.join(packageRoot,'app.json'))).exampleFiles;
const expected=readFileSync(path.join(packageRoot,'expected.txt'),'utf8');
const checks=[];
const manifest=JSON.parse(readFileSync(path.join(root,'build/documentation-examples.json')));
const documented=manifest.cases.find(item=>item.id==='doc-database-tasks');
assert.equal(documented.status,'passed');
assert.equal(documented.sourceSha256,createHash('sha256').update(readFileSync(path.join(packageRoot,'AsyncSQLite.goose'))).digest('hex'));
function sourcePath(file){return path.resolve(packageRoot,file);}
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
  assert.equal((await page.goto(origin+'/examples/database-tasks')).status(),200);
  await page.waitForFunction(()=>globalThis.gooseSolid?.accepted===true);
  const buttons=page.locator('.example-file-tab');
  assert.equal(await buttons.count(),6);
  for(let i=0;i<files.length;i++){
   await buttons.nth(i).click();
   const panel=page.locator('#example-file-panel-'+i); await panel.waitFor({state:'visible'});
   assert.equal(await panel.locator('pre code').textContent(),readFileSync(sourcePath(files[i]),'utf8'));
  }
  assert.equal(await page.locator('.example-output pre code').textContent(),expected);
  assert.equal(await page.locator('iframe').count(),0);
  checks.push({engine:name,check:'Example exposes six exact authored source tabs, verified two-line output, and no iframe'});
  await page.goto(origin+'/extensions/database/async-tasks');
  assert.equal((await page.locator('h1').first().textContent()).trim(),'Async database tasks');
  assert.match(await page.locator('main').textContent(),/Loading|SQLite|cancellation/i);
  const docsCode=(await page.locator('main pre code').allTextContents()).join('\n');
  assert(docsCode.includes(readFileSync(path.join(packageRoot,'AsyncSQLite.goose'),'utf8')));
  assert.match(docsCode,/Loaded: Ada/);
  assert.match(docsCode,/Active: true/);
  assert.equal(await page.locator('iframe').count(),0);
  checks.push({engine:name,check:'Learn page renders the database example with code and output'});
  assert.deepEqual(errors,[]);
 }finally{await browser.close();}
}
mkdirSync(path.join(root,'build/db-review'),{recursive:true});
const report={checks,fullSuiteRun:false,benchmarksRun:false,sourceFiles:files,expectedOutput:expected,documentedSourceSha256:documented.sourceSha256};
writeFileSync(path.join(root,'build/db-review/site-checks.json'),JSON.stringify(report,null,2)+'\n');
console.log(checks.length,'database publication observations passed');

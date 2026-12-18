// Publication proof against an existing preview; no listener or timing run.
import assert from 'node:assert/strict';
import {chromium,firefox} from 'playwright';
import {readFileSync,writeFileSync,existsSync,readdirSync,mkdirSync} from 'node:fs';
import path from 'node:path';import os from 'node:os';
import {testPort} from './ports.mjs';
const origin=process.env.GANDR_SITE_ORIGIN??'http://127.0.0.1:5575';testPort(new URL(origin).port,5575);
const checks=[];
function executable(name,type){if(existsSync(type.executablePath()))return type.executablePath();const cache=path.join(os.homedir(),'.cache/ms-playwright');for(const entry of readdirSync(cache).filter(x=>x.startsWith(name==='chromium'?'chromium_headless_shell-':'firefox-')).sort().reverse()){const file=path.join(cache,entry,name==='chromium'?'chrome-headless-shell-linux64/chrome-headless-shell':'firefox/firefox');if(existsSync(file))return file;}throw Error('Missing browser '+name);}
for(const[name,type]of[['chromium',chromium],['firefox',firefox]]){
 const browser=await type.launch({headless:true,executablePath:executable(name,type)});
 try{
  const page=await browser.newPage();const errors=[];page.on('pageerror',e=>errors.push(String(e)));
  const response=await page.goto(origin+'/learn/quick-start');assert.equal(response.status(),200);
  const text=await page.locator('article').textContent();assert(text.includes('gandr new --interactive'));assert(text.includes('--with=ui'));
  checks.push({engine:name,check:'published interactive quick start',status:'passed'});
  await page.goto(origin+'/learn/examples/interactive-scaffold');
  const codes=await page.locator('article pre code').allTextContents();
  for(const file of ['packages/cli/scaffold_questions.goose','packages/cli/scaffolding.goose'])assert(codes.some(t=>t.trim()===readFileSync(file,'utf8').trim()),file);
  await page.getByRole('button',{name:'scaffolding.goose',exact:true}).click();
  await page.waitForFunction(()=>document.querySelector('#example-file-1')?.getAttribute('aria-pressed')==='true');
  assert.equal(await page.locator('#example-file-panel-1').isVisible(),true);
  checks.push({engine:name,check:'exact questionnaire/copier sources and working source selector',status:'passed'});
  await page.goto(origin+'/features');assert((await page.locator('main').textContent()).includes('Interactive scaffolding'));
  assert.equal((await page.request.get(origin+'/roadmap/implemented')).status(),404);
  await page.goto(origin+'/roadmap');assert((await page.locator('main').textContent()).includes('B296'));assert(!(await page.locator('main').textContent()).includes('B310'));
  assert.deepEqual(errors,[]);checks.push({engine:name,check:'current feature and partial/completed backlog publication',status:'passed'});
 }finally{await browser.close();}
}
mkdirSync('build/interactive-scaffold',{recursive:true});writeFileSync('build/interactive-scaffold/site-report.json',JSON.stringify({origin,checks,fullSuiteRun:false,listenerStarted:false},null,2)+'\n');console.log(checks.length+' interactive scaffold publication checks passed');

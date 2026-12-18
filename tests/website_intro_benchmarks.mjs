import assert from 'node:assert/strict';
import {readFileSync,writeFileSync,existsSync,readdirSync} from 'node:fs';
import path from 'node:path';import os from 'node:os';
import {chromium,firefox} from 'playwright';
const origin='http://127.0.0.1:5575',checks=[];
const data=JSON.parse(readFileSync('build/benchmark-site/index.json')).performance;
function executable(name,type){if(existsSync(type.executablePath()))return type.executablePath();const cache=path.join(os.homedir(),'.cache/ms-playwright');for(const d of readdirSync(cache).filter(x=>x.startsWith(name==='chromium'?'chromium_headless_shell-':'firefox-')).sort((a,b)=>b.localeCompare(a,undefined,{numeric:true}))){const f=path.join(cache,d,name==='chromium'?'chrome-headless-shell-linux64/chrome-headless-shell':'firefox/firefox');if(existsSync(f))return f;}}
for(const[name,type]of[['chromium',chromium],['firefox',firefox]]){
 const browser=await type.launch({headless:true,executablePath:executable(name,type)});
 try{
  const page=await browser.newPage({viewport:{width:1440,height:1000}}),errors=[];page.on('pageerror',e=>errors.push(String(e)));
  assert.equal((await page.goto(origin+'/')).status(),200);await page.waitForFunction(()=>globalThis.gooseSolid?.accepted);
  const hero=await page.locator('.hero-copy').textContent();assert.match(hero,/Perfect for LLMs and the developers who love them/);assert.match(hero,/Fast for the user. Fast for the agent/);assert.match(hero,/streaming is planned/);assert.match(hero,/goals we are validating/);assert.equal(await page.locator('#doc-hero-counter').textContent(),readFileSync('website/snippets/Counter.gsx','utf8'));assert(!readFileSync('website/snippets/Counter.gsx','utf8').includes('aria-live'));checks.push(name+': requested intro and exact minimal Counter source');
  await page.getByRole('button',{name:'+1',exact:true}).click();await page.waitForFunction(()=>document.querySelector('.live-preview strong')?.textContent==='2');checks.push(name+': Counter still executes');
  await page.goto(origin+'/learn/why-gandr');const text=await page.locator('.docs-content').textContent();assert(text.indexOf('What Gandr gives you')<text.indexOf('Why Goose?'));assert.match(text,/lifetime annotations/);assert.match(text,/We took/);assert.equal(await page.locator('.docs-content details summary').count(),14);assert(await page.locator('.docs-content a[href="https://aardappel.github.io/goose/index.html#why-goose"]').count());await page.locator('.docs-content details summary').first().click();assert(await page.locator('.docs-content details').first().getAttribute('open')!==null);checks.push(name+': feature-first Why Gandr reuses all attributed Goose accordions');
  await page.goto(origin+'/benchmarks');const table=page.locator('table.performance-matrix');const headers=await table.locator('thead th').allTextContents();assert.equal(headers.length,8);const gandr=headers.indexOf('Gandr');assert.equal(headers[gandr+1],'Gandr rank');for(const framework of data.frameworks){const label=framework.name.split(' ')[0],header=table.locator('thead th').filter({has:page.locator('.benchmark-framework').filter({hasText:new RegExp('^'+label+'$')})});assert.equal(await header.count(),1);if(label!=='Gandr'){const version=header.locator('.benchmark-version');assert.equal(await version.textContent(),framework.name.slice(label.length+1));assert(await version.evaluate(n=>getComputedStyle(n).display==='block'&&parseFloat(getComputedStyle(n).fontSize)<parseFloat(getComputedStyle(n.parentElement).fontSize)));}}const rows=table.locator('tbody tr');assert.equal(await rows.count(),data.matrix.length);
  for(const [i,row]of data.matrix.entries()){
   const values=row.values,min=Math.min(...values.map(v=>v.median)),cells=rows.nth(i).locator('td');assert.equal(await cells.count(),7);let column=0;
   for(const [j,value]of values.entries()){
    const rank=1+values.filter(v=>v.median<value.median).length,percent=min>0?Math.max(0,(value.median/min-1)*100):value.median===0?0:null;
    assert.equal(value.rank,rank);assert.equal(value.slowerThanFastestPercent,percent);const cell=cells.nth(column++);assert.equal(await cell.locator('a').textContent(),value.median.toFixed(1));assert.equal(await cell.locator('a').getAttribute('href'),value.raw);assert.equal(await cell.locator('small').count(),0);
    if(data.frameworks[j].name==='Gandr'){const rankCell=cells.nth(column++);assert.equal(await rankCell.getAttribute('class'),'benchmark-rank');assert.equal(await rankCell.locator('.benchmark-rank-value').textContent(),String(rank));const names=values.flatMap((v,k)=>v.median===min?[data.frameworks[k].name.split(' ')[0]]:[]);assert.deepEqual(row.fastestFrameworks,names);const baseline=names.join(' / ');assert.equal(await rankCell.locator('small').textContent(),value.median===min?(names.length>1?'Tied fastest':'Fastest'):percent===null?'n/a vs '+baseline+' (zero baseline)':percent.toFixed(1)+'% slower than '+baseline);}
   }
  }
  checks.push(name+': 54 plain duration cells and nine Gandr-only rank/slowdown cells name the fastest framework');
  for(const route of ['/learn/concepts/text','/reference/text'])assert.equal((await page.goto(origin+route)).status(),200);
  if(!process.argv.includes('--before-completion')){assert.equal((await page.request.get(origin+'/roadmap/implemented')).status(),404);checks.push(name+': completed archive remains private');}
  assert.deepEqual(errors,[]);
 }finally{await browser.close();}
}
writeFileSync('build/editable-text-review/website-publication.json',JSON.stringify({checks,benchmarkRun:false,fullSuiteRun:false},null,2)+'\n');console.log(checks.length+' affected website publication checks passed');

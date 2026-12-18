// Focused feature listing/source publication checks; use the running reserved preview.
import assert from 'node:assert/strict';
import {chromium,firefox} from 'playwright';
import {readFileSync,readdirSync,existsSync,writeFileSync,mkdirSync} from 'node:fs';
import os from 'node:os';
import path from 'node:path';
const entries=[...readFileSync('website/features/catalog.goose','utf8').matchAll(/^\s*add\("([^"]+)",\s*"([^"]+)"/gm)].map(m=>({category:m[1],title:m[2]}));
const categories=[...new Set(entries.map(e=>e.category))];
assert(entries.length>0);
const origin=process.env.GANDR_SITE_ORIGIN??'http://127.0.0.1:5575', checks=[];
const {testPort}=await import('./ports.mjs');testPort(new URL(origin).port,5575);
mkdirSync('build/features-review',{recursive:true});
function executable(name,type){if(existsSync(type.executablePath()))return type.executablePath();const cache=path.join(os.homedir(),'.cache/ms-playwright');for(const entry of readdirSync(cache).filter(x=>x.startsWith(name==='chromium'?'chromium_headless_shell-':'firefox-')).sort().reverse()){const file=path.join(cache,entry,name==='chromium'?'chrome-headless-shell-linux64/chrome-headless-shell':'firefox/firefox');if(existsSync(file))return file;}throw Error('Missing browser '+name);}
for(const[name,type]of[['chromium',chromium],['firefox',firefox]]){
 const browser=await type.launch({headless:true,executablePath:executable(name,type)});
 try{
 const page=await browser.newPage({viewport:{width:1440,height:1000}}),errors=[];
 page.on('pageerror',e=>errors.push(String(e)));
 assert.equal((await page.goto(origin+'/features')).status(),200);
 assert.deepEqual(await page.locator('.feature-list-group h2').allTextContents(),categories);
 assert.deepEqual(await page.locator('.feature-list-group summary strong').allTextContents(),entries.map(e=>e.title));
 assert.equal(await page.locator('.capability-card, .capability-status').count(),0);
 assert.equal(await page.locator('.feature-list-group details').count(),entries.length);
 const feature=page.locator('.feature-list-group details').first();
 assert.equal(await feature.getAttribute('open'),null);
 await feature.locator('summary').click();assert(await feature.locator('p').isVisible());
 assert.doesNotMatch(await page.locator('.feature-listing').textContent(),/B\d{3}/);
 for(const a of await page.locator('.feature-list-group li a').all()){
 const href=await a.getAttribute('href');assert.equal((await page.request.get(origin+href)).status(),200,href);
 }
 checks.push({engine:name,check:'Exact canonical categories/features, no repeated categories or work-item cards, and working guide/example links'});
 assert.equal((await page.request.get(origin+'/roadmap/implemented')).status(),404);
 assert.equal((await page.request.get(origin+'/source/backlog')).status(),404);
 checks.push({engine:name,check:'Completed backlog archive is kept private while curated Features remains public'});
 await page.goto(origin+'/features');await page.locator('.nav-source').click();
 const sources=await page.locator('pre code').allTextContents();
 for(const file of ['website/routes/features.gsx','website/features/catalog.goose','website/site.css'])assert(sources.includes(readFileSync(file,'utf8')),file);
 await page.setViewportSize({width:390,height:844});await page.goto(origin+'/features');
 assert(await page.evaluate(()=>document.documentElement.scrollWidth<=innerWidth));
 if(name==='chromium')await page.screenshot({path:'build/features-review/mobile.png',fullPage:true});
 assert.deepEqual(errors,[]);
 checks.push({engine:name,check:'Exact authored Source/catalog/CSS and narrow-screen layout'});
 }finally{await browser.close();}
}
writeFileSync('build/features-review/browser-checks.json',JSON.stringify({checks,fullSuiteRun:false,benchmarksRun:false},null,2)+'\n');
console.log(checks.length,'feature overview publication observations passed');

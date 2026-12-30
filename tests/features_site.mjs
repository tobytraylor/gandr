// Focused feature listing/source publication checks; use the running reserved preview.
import assert from 'node:assert/strict';
import {chromium,firefox} from 'playwright';
import {readFileSync,readdirSync,existsSync,writeFileSync,mkdirSync} from 'node:fs';
import os from 'node:os';
import path from 'node:path';
import {createHash} from 'node:crypto';
import {spawnSync} from 'node:child_process';
const entries=[...readFileSync('website/features/catalog.goose','utf8').matchAll(/^\s*add\((.*)\);$/gm)].map(m=>{
 const [category,title,description,href='',parent='']=JSON.parse('['+m[1]+']');
 return {category,title,description,href,parent};
});
const categories=[...new Set(entries.map(e=>e.category))];
const displayed=categories.flatMap(category=>entries.filter(e=>e.category===category&&!e.parent).flatMap(root=>[root,...entries.filter(e=>e.category===category&&e.parent===root.title)]));
assert(entries.length>0);
const origin=process.env.GANDR_SITE_ORIGIN??'http://127.0.0.1:5575', checks=[];
const {testPort}=await import('./ports.mjs');
const siteUrl=new URL(origin);
if(['localhost','127.0.0.1'].includes(siteUrl.hostname))testPort(siteUrl.port,5575);
mkdirSync('build/features-review',{recursive:true});
function executable(name,type){if(existsSync(type.executablePath()))return type.executablePath();const cache=path.join(os.homedir(),'.cache/ms-playwright');for(const entry of readdirSync(cache).filter(x=>x.startsWith(name==='chromium'?'chromium_headless_shell-':'firefox-')).sort().reverse()){const file=path.join(cache,entry,name==='chromium'?'chrome-headless-shell-linux64/chrome-headless-shell':'firefox/firefox');if(existsSync(file))return file;}throw Error('Missing browser '+name);}
// Use the actual native-rendered page for this static section; no full site build.
if(process.argv.includes('--core-comparison-only')){
 const html=readFileSync(process.env.GANDR_FEATURE_REVIEW_HTML??'build/core-feature-comparison/features.html','utf8');
 const css=readFileSync('website/site.css','utf8');
 const manifest=JSON.parse(readFileSync('build/site-capabilities/manifest.json','utf8'));
 const comparisons=manifest.coreComparisons;
 assert.equal(comparisons.length,10);
 for(const row of comparisons)for(const [file,sha]of [[row.source,row.sourceSha256],[row.pendingSource,row.pendingSourceSha256]]){
  if(file)assert.equal(createHash('sha256').update(readFileSync(file)).digest('hex'),sha,file);
 }
 const rejected=spawnSync('scripts/gsxc',['website/snippets/SyncShowPending.gsx','--root','App','--out','build/features-review/rejected-show'],{encoding:'utf8'});
 assert.notEqual(rejected.status,0);
 assert.match(rejected.stderr+rejected.stdout,/Show currently requires the async-view profile/);
 const reviewOrigin='http://127.0.0.1:'+testPort(undefined,5589);
 for(const[name,type]of[['chromium',chromium],['firefox',firefox]]){
  const browser=await type.launch({headless:true,executablePath:executable(name,type)});
  try{
   const page=await browser.newPage({viewport:{width:1440,height:1000},javaScriptEnabled:false});
   await page.route('**/*',route=>{
    const pathname=new URL(route.request().url()).pathname;
    return route.fulfill(pathname==='/features'?{status:200,contentType:'text/html',body:'<!doctype html><html><head><meta charset="utf-8"><meta name="viewport" content="width=device-width, initial-scale=1"><link rel="stylesheet" href="/site.css"></head><body>'+html+'</body></html>'}:pathname==='/site.css'?{status:200,contentType:'text/css',body:css}:{status:204,body:''});
   });
   await page.goto(reviewOrigin+'/features');
   assert.equal(await page.locator('[data-core-comparison]').count(),comparisons.length);
   assert.equal(await page.locator('.core-comparison iframe').count(),0);
   for(const row of comparisons){
    const card=page.locator('[data-core-comparison="'+row.id+'"]');
    assert.deepEqual(await card.locator('h4').allTextContents(),['Works now','Pending core work']);
    assert.equal(await card.locator('.core-comparison-profile').textContent(),row.profile);
    for(const link of await card.locator('header a').all())assert.match(await link.getAttribute('href'),/^https:\/\/github\.com\/tobytraylor\/gandr\/blob\/main\/docs\/roadmap\/B\d{3}\.md$/);
    await card.locator('.core-comparison-working summary').click();
    if(row.source)assert.equal(await card.locator('[data-core-source] code').textContent(),readFileSync(row.source,'utf8'));
    await card.locator('.core-comparison-pending summary').click();
    const pending=card.locator('.core-comparison-pending');
    assert(await pending.locator('pre').isVisible());
    if(row.pendingKind==='rejected')assert.equal(await pending.locator('[data-core-rejected-source] code').textContent(),readFileSync(row.pendingSource,'utf8'));
    else assert.equal(await pending.locator('summary').textContent(),'Scenario only — API not selected');
   }
   const readerCopy=await page.locator('.core-comparison').evaluate(el=>{const clone=el.cloneNode(true);clone.querySelectorAll('pre,code').forEach(node=>node.remove());return clone.textContent;});
   assert.doesNotMatch(readerCopy,/\bB\d{3}\b/);
   for(const width of [1440,390]){
    await page.setViewportSize({width,height:1000});
    assert(await page.evaluate(()=>document.documentElement.scrollWidth<=innerWidth),'page overflow at '+width);
    const card=page.locator('[data-core-comparison]').first();
    const working=await card.locator('.core-comparison-working').boundingBox();
    const pending=await card.locator('.core-comparison-pending').boundingBox();
    if(name==='chromium')await card.screenshot({path:'build/features-review/core-grid-'+width+'.png'});
    assert(width===1440?Math.abs(working.y-pending.y)<2:pending.y>=working.y+working.height-1);
   }
   checks.push({engine:name,check:'Source-exact core grid, rejected Show control, labeled scenarios, responsive columns and native disclosures without JavaScript'});
  }finally{await browser.close();}
 }
 writeFileSync('build/features-review/core-comparison-checks.json',JSON.stringify({checks,fullSiteBuild:false,fullSuiteRun:false},null,2)+'\n');
 console.log('PASS core feature comparison in Chromium and Firefox');
 process.exit(0);
}
for(const[name,type]of[['chromium',chromium],['firefox',firefox]]){
 const browser=await type.launch({headless:true,executablePath:executable(name,type)});
 try{
 const page=await browser.newPage({viewport:{width:1440,height:1000},reducedMotion:'reduce'}),errors=[];
 page.on('pageerror',e=>errors.push(String(e)));
 assert.equal((await page.goto(origin+'/features')).status(),200);
 assert.deepEqual(await page.locator('.feature-list-group h2').allTextContents(),categories);
 assert.deepEqual(await page.locator('.feature-list-group li > strong').allTextContents(),displayed.map(e=>e.title));
 assert.equal(await page.locator('.capability-card, .capability-status, .feature-list-group details, .feature-list-group summary').count(),0);
 const rows=page.locator('.feature-list-group li');
 for(let i=0;i<displayed.length;i++){
 const feature=displayed[i],row=rows.nth(i),description=row.locator(':scope > .feature-description');
 assert(await description.isVisible(),feature.title);
 assert.equal(await description.textContent(),feature.description);
 const link=row.locator(':scope > a');
 assert.equal(await link.count(),feature.href?1:0,feature.title);
 if(feature.href)assert.equal(await link.getAttribute('href'),feature.href);
 assert.deepEqual(await row.locator(':scope > ul > li > strong').allTextContents(),entries.filter(e=>e.category===feature.category&&e.parent===feature.title).map(e=>e.title));
 }
 assert.doesNotMatch(await page.locator('.feature-listing').textContent(),/B\d{3}/);
 for(const a of await page.locator('.feature-list-group li a').all()){
 const href=await a.getAttribute('href');
 const response=siteUrl.protocol==='https:'?await page.request.head(origin+href,{timeout:15000}):await page.request.get(origin+href);
 assert.equal(response.status(),200,href);
 }
 checks.push({engine:name,check:'Exact categorized nested feature list, visible descriptions, optional end links and working documentation targets'});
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

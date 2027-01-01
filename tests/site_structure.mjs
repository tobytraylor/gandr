import assert from 'node:assert/strict';
import {chromium,firefox} from 'playwright';
import {readFileSync,readdirSync,existsSync,writeFileSync,mkdirSync} from 'node:fs';
import path from 'node:path';import os from 'node:os';
import {routeSourceBytes,routeSourcePaths} from './route_sources.mjs';
const origin='http://127.0.0.1:5575',checks=[];
function executable(name,type){if(existsSync(type.executablePath()))return type.executablePath();const cache=path.join(os.homedir(),'.cache/ms-playwright');for(const entry of readdirSync(cache).filter(x=>x.startsWith(name==='chromium'?'chromium_headless_shell-':'firefox-')).sort().reverse()){const file=path.join(cache,entry,name==='chromium'?'chrome-headless-shell-linux64/chrome-headless-shell':'firefox/firefox');if(existsSync(file))return file;}throw Error('Missing browser '+name);}

mkdirSync('build/site-structure-review',{recursive:true});
const catalog=JSON.parse(readFileSync('build/site-examples/manifest.json'));
for(const[name,type]of[['chromium',chromium],['firefox',firefox]]){
const browser=await type.launch({headless:true,executablePath:executable(name,type)});
try{
 const page=await browser.newPage({viewport:{width:1440,height:1000}}),errors=[];page.on('pageerror',e=>errors.push(String(e)));
 await page.goto(origin+'/learn/examples');assert.equal(await page.locator('h1').textContent(),'Examples');
 assert.equal(await page.locator('.docs-example-links li a').count(),catalog.examples.filter(e=>e.section==='examples').length);
 assert.equal(await page.locator('.nav-links a[href="/examples"]').count(),0);assert.equal(await page.locator('.docs-sidebar').count(),1);
 assert.equal((await page.request.get(origin+'/examples')).status(),200);
 await page.goto(origin+'/learn/why-goose');assert.equal(await page.locator('.docs-content h1').textContent(),'Why Goose');
 assert(await page.locator('.docs-content a[href="https://aardappel.github.io/goose/index.html#why-goose"]').count()>0);
 assert(await page.locator('.docs-content a[href="/learn/goose/features"]').count()>0);
 await page.goto(origin+'/learn/why-gandr');assert.equal(await page.locator('#why-goose').count(),0);
 assert((await page.locator('.docs-content').textContent()).includes('waiting for a language like Goose'));
 checks.push({engine:name,check:'Examples share Learn, old links work, separate Why Gandr and attributed Why Goose articles'});
 await page.goto(origin+'/learn/routing');const headings=await page.locator('.docs-content h2').allTextContents();
 for(const name of ['The application root','Parentheses have two distinct meanings','The active route and query parameters'])assert(headings.includes(name));
 await Promise.all([page.waitForURL('**/source/page/learn/routing'),page.locator('.nav-source').click()]);const manifest=JSON.parse(readFileSync('build/website-source/build/gandr/manifest.json')),route=manifest.routes.find(r=>r.path==='/learn/routing');
 const files=routeSourcePaths(process.cwd(),route);
 assert.deepEqual(await page.locator('.source-input h2').allTextContents(),files.map(f=>f.replace(/^website\//,'')));
 assert.deepEqual(await page.locator('.source-input pre code').allTextContents(),routeSourceBytes(process.cwd(),route));
 checks.push({engine:name,check:'Practical router guide and application-relative Source names preserve exact Markdown/layout/CSS bytes'});
 for(const url of ['/learn/examples/route-layouts','/samples/todo','/learn/examples/auth-application']){
  const entry=catalog.examples.find(e=>e.path===url);await page.goto(origin+url);await page.waitForFunction(()=>globalThis.gooseSolid?.accepted);
  const explorer=page.locator('.example-file-explorer'),tabs=page.getByRole('group',{name:'Project source files'});
  await explorer.getByRole('button',{name:'List',exact:true}).click();
  assert(await explorer.locator('.example-file-list').isVisible());
  const relative=entry.projectFiles.at(-1).path,index=entry.projectFiles.length-1;
  await explorer.getByRole('button',{name:relative,exact:true}).click();
  assert.equal(await page.locator('#example-file-panel-'+index+' pre code').textContent(),readFileSync(entry.project+'/'+relative,'utf8'));
  assert.equal(await tabs.getByRole('button',{name:relative,exact:true}).getAttribute('aria-pressed'),'true');
  assert.equal(await page.locator('.example-file-tabs, .example-project-layout').count(),0);
  const pickerBounds=await explorer.boundingBox(),codeBounds=await page.locator('.example-source-files').boundingBox();
  assert(pickerBounds.y+pickerBounds.height<=codeBounds.y+1);assert(Math.abs(pickerBounds.x-codeBounds.x)<2);assert(Math.abs(pickerBounds.width-codeBounds.width)<2);
  await explorer.getByRole('button',{name:'Tree',exact:true}).click();assert(await explorer.locator('.example-file-tree').isVisible());
  // Open authored nested paths without inventing a second source list.
  for(const detail of await explorer.locator('details').all())await detail.evaluate(node=>node.open=true);
  await explorer.getByRole('button',{name:'Open '+relative,exact:true}).filter({visible:true}).click();
  assert(await page.locator('#example-file-panel-'+index).isVisible());
  if(url.includes('auth'))assert(await explorer.locator('details').count()>1);
  await explorer.getByRole('button',{name:'List',exact:true}).click();assert.equal(await tabs.getByRole('button',{name:relative,exact:true}).getAttribute('aria-pressed'),'true');assert(await page.locator('#example-file-panel-'+index).isVisible());
  await page.setViewportSize({width:390,height:844});assert(await page.evaluate(()=>document.documentElement.scrollWidth<=innerWidth+1));await page.setViewportSize({width:1440,height:1000});
 }
 checks.push({engine:name,check:'One List/Tree file picker replaces the strip above full-width code, preserving selected real files and narrow-screen layout'});
 assert.deepEqual(errors,[]);
}finally{await browser.close();}
}
writeFileSync('build/site-structure-review/checks.json',JSON.stringify({checks,fullSuiteRun:false,benchmarksRun:false},null,2)+'\n');console.log(checks.length,'site structure observations passed');

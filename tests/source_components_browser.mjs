import assert from 'node:assert/strict';
import {chromium,firefox} from 'playwright';
import {readFileSync,readdirSync,existsSync,writeFileSync,mkdirSync} from 'node:fs';
import path from 'node:path';import os from 'node:os';
import {routeSourceBytes,routeSourcePaths} from './route_sources.mjs';

const origin='http://127.0.0.1:5575',checks=[];mkdirSync('build/source-components-review',{recursive:true});
const manifest=JSON.parse(readFileSync('build/website-source/build/gandr/manifest.json'));
function executable(name,type){if(existsSync(type.executablePath()))return type.executablePath();const cache=path.join(os.homedir(),'.cache/ms-playwright');for(const d of readdirSync(cache).filter(x=>x.startsWith(name==='chromium'?'chromium_headless_shell-':'firefox-')).sort().reverse()){const p=path.join(cache,d,name==='chromium'?'chrome-headless-shell-linux64/chrome-headless-shell':'firefox/firefox');if(existsSync(p))return p;}throw Error('Missing '+name);}
for(const[name,type]of[['chromium',chromium],['firefox',firefox]]){
 const browser=await type.launch({headless:true,executablePath:executable(name,type)});
 try{
  const page=await browser.newPage({viewport:{width:1280,height:900}}),errors=[];page.on('pageerror',e=>errors.push(String(e)));
  await page.goto(origin+'/source/page');
  const root=readFileSync('website/routes/index.gsx','utf8');
  assert.equal(await page.locator('.source-input').first().locator('pre code').textContent(),root);
  assert(!(await page.locator('.source-input h2').allTextContents()).some(name=>name==='site.css'||name==='components.gsx'));
  assert.equal(await page.getByRole('link',{name:'Shared components and global CSS',exact:true}).count(),1);
  const nav=page.locator('a.source-component-link[href="/source/components#component-SiteNav"]').first();assert.equal(await nav.count(),1);
  assert.equal(await page.locator('a.source-component-link[href*="component-Title"]').count(),0);
  await nav.click();await page.waitForURL('**/source/components#component-SiteNav');assert.equal(await page.locator('#component-SiteNav').count(),1);
  assert.deepEqual(await page.locator('.source-input pre code').allTextContents(),[readFileSync('website/components.gsx','utf8'),readFileSync('website/site.css','utf8')]);
  const ids=await page.locator('[id^="component-"]').evaluateAll(nodes=>nodes.map(n=>n.id));assert.equal(new Set(ids).size,ids.length);
  await page.goto(origin+'/source/page/extensions/ui');
  const uiRoot=readFileSync('docs/extensions/ui/index.md','utf8');
  assert.equal(await page.locator('.source-input').first().locator('pre code').textContent(),uiRoot);
  const local=page.locator('a.source-component-link[href="/source/page/extensions/ui#component-file0-UiScopeNote"]').first();
  assert.equal(await local.count(),1);
  assert.equal(await page.locator('a.source-component-link[href="/source/components#component-SiteNav"]').count(),1);
  await local.click();await page.waitForURL('**/source/page/extensions/ui#component-file0-UiScopeNote');
  assert.equal(await page.locator('#component-file0-UiScopeNote').count(),1);
  const route=manifest.routes.find(r=>r.path==='/demos/route-layouts/details');await page.goto(origin+'/source/page/demos/route-layouts/details');
  const files=routeSourcePaths(process.cwd(),route);assert.deepEqual(await page.locator('.source-input h2').allTextContents(),files.map(f=>f.replace(/^website\//,'')));
  assert.deepEqual(await page.locator('.source-input pre code').allTextContents(),routeSourceBytes(process.cwd(),route));
  // Layout definitions are part of the route provenance and receive an
  // anchor in the exact captured layout source. This keeps the target local
  // to the route while preserving the source byte view.
  assert.equal(await page.locator('a#component-file1-Layout').count(),1);
  assert.equal(await page.locator('a#component-file2-Layout').count(),1);
  assert.equal(await page.locator('a[id="component-Layout"]').count(),0);
  assert.deepEqual(errors,[]);checks.push({engine:name,check:'Source preserves exact page/layout/CSS bytes, links shared uses, and gives each captured local definition a unique route anchor'});
 }finally{await browser.close();}
}
writeFileSync('build/source-components-review/browser-checks.json',JSON.stringify({checks,fullSuiteRun:false,benchmarksRun:false},null,2)+'\n');console.log(checks.length,'source component browser observations passed');

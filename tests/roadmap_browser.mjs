import assert from 'node:assert/strict';
import {readFileSync,writeFileSync,readdirSync,existsSync,mkdirSync} from 'node:fs';
import path from 'node:path';import os from 'node:os';import {fileURLToPath} from 'node:url';
import {chromium,firefox} from 'playwright';
import {backlogEntries} from './capabilities.mjs';
import {createHash} from 'node:crypto';
import {testPort} from './ports.mjs';
const root=fileURLToPath(new URL('../',import.meta.url));
const origin=process.env.GANDR_SITE_ORIGIN??'http://127.0.0.1:5575';testPort(new URL(origin).port,5575);
const output=path.resolve(root,process.env.GANDR_ROADMAP_OUTPUT??'build/roadmap-review');mkdirSync(output,{recursive:true});const checks=[];
const generated=JSON.parse(readFileSync(path.join(root,'build/site-capabilities/manifest.json'),'utf8'));
const phases=['core','framework','extensions','performance','one','proposals','later'];
function executable(name,type){if(existsSync(type.executablePath()))return type.executablePath();const cache=path.join(os.homedir(),'.cache/ms-playwright');for(const entry of readdirSync(cache).filter(x=>x.startsWith(name==='chromium'?'chromium_headless_shell-':'firefox-')).sort().reverse()){const file=path.join(cache,entry,name==='chromium'?'chrome-headless-shell-linux64/chrome-headless-shell':'firefox/firefox');if(existsSync(file))return file;}throw Error('Missing browser '+name);}
function check(label,engine){checks.push({engine,label,status:'passed'});console.log('PASS',engine,label);}
for(const[name,type]of[['chromium',chromium],['firefox',firefox]]){
 const browser=await type.launch({headless:true,executablePath:executable(name,type)});
 try{
  const entries=backlogEntries(root);
  assert.equal(generated.sourceSha256,createHash('sha256').update(readFileSync(path.join(root,'docs/design/burndown.md'))).digest('hex'));
  const expectedPending=entries.filter(entry=>!['implemented','cancelled'].includes(entry.status)).map(entry=>entry.id).sort();
  const audit=await browser.newPage();await audit.goto(origin+'/roadmap');
  assert.deepEqual(await audit.locator('.roadmap-items > li').evaluateAll(nodes=>nodes.map(n=>n.id).sort()),expectedPending);
  assert.equal(await audit.locator('.capability-card,.release-acceptance').count(),0);
  assert.equal(await audit.locator('#B297,#B298,#B069').count(),0);
  await audit.goto(origin+'/roadmap/details');
  assert.deepEqual(await audit.locator('#burndown .capability-card').evaluateAll(nodes=>nodes.map(n=>n.id)),entries.filter(entry=>!['implemented','cancelled'].includes(entry.status)).map(entry=>entry.id));
  assert.equal(await audit.locator('.release-item[id^="R"]').count(),24);
  for(const id of ['P01','P02','P03','P04','P05','P06'])assert.equal(await audit.locator('#'+id).count(),1);
  assert.match(await audit.locator('#P03').textContent(),/persistent backend is deferred until\s*1\.0/);
  assert.equal((await audit.request.get(origin+'/roadmap/implemented')).status(),404);
  assert.equal((await audit.request.get(origin+'/source/backlog')).status(),404);
  assert.equal((await audit.request.get(origin+Object.values(generated.assets)[0].url)).status(),404);
  await audit.close();check('Canonical pending statuses and preserved release criteria',name);
  const page=await browser.newPage({viewport:{width:1280,height:900}});const errors=[];page.on('pageerror',e=>errors.push(String(e)));
  await page.goto(origin+'/roadmap');assert.equal(await page.locator('h1').textContent(),'Roadmap');
  assert.deepEqual(await page.locator('[data-roadmap-phase]').evaluateAll(nodes=>nodes.map(n=>n.dataset.roadmapPhase)),phases);
  for(const phase of phases){const rows=generated.roadmapEntries.filter(row=>row.phase===phase);assert.equal(await page.locator(`#${phase} .roadmap-items > li`).count(),rows.length);}
  const hierarchy=await page.locator('.roadmap-items > li').evaluateAll(nodes=>nodes.map(node=>({id:node.id,phase:node.closest('[data-roadmap-phase]').dataset.roadmapPhase,category:node.closest('[data-roadmap-category]').dataset.roadmapCategory})));
  for(const row of generated.roadmapEntries){assert.deepEqual(hierarchy.find(item=>item.id===row.id),{id:row.id,phase:row.phase,category:row.category});}
  for(const phase of phases){
   const expected=[...new Set(generated.roadmapEntries.filter(row=>row.phase===phase).map(row=>row.category))];
   assert.deepEqual(await page.locator(`#${phase} > .roadmap-category > h3`).allTextContents(),expected);
  }
  assert.equal(hierarchy.find(row=>row.id==='B022').phase,'one');
  assert.equal(await page.locator('#connected,#preview,#beta').count(),0);
  check('Milestone/category/item hierarchy preserves every pending item and category',name);
  await page.getByRole('navigation',{name:'Release phases'}).getByRole('link',{name:'0.1 Core Language',exact:true}).click();await page.waitForURL(origin+'/roadmap#core');
  await page.getByRole('link',{name:'B295',exact:true}).click();await page.waitForURL(origin+'/roadmap/details#B295');assert.equal(await page.locator('#B295').count(),1);
  await page.goto(origin+'/roadmap');await page.locator('.nav-source').click();await page.waitForURL(origin+'/source/page/roadmap');
  const catalog=page.locator('.source-input').filter({has:page.getByRole('heading',{name:'roadmap/roadmap_catalog.goose',exact:true})});
  assert.equal(await catalog.locator('pre code').textContent(),readFileSync(path.join(root,'website/roadmap/roadmap_catalog.goose'),'utf8'));
  check('Phase jumps, backlog links and exact authored roadmap Source',name);
  for(const[view,width,height]of[['desktop',1280,900],['mobile',375,844]]){
   await page.setViewportSize({width,height});await page.goto(origin+'/roadmap');
   assert(await page.evaluate(()=>document.documentElement.scrollWidth<=window.innerWidth+1),`${name} ${view} horizontal overflow`);
   const first=page.locator('.roadmap-items li').first();assert(await first.isVisible());
   await page.screenshot({path:path.join(output,`roadmap-${name}-${view}.png`)});
  }
  assert.deepEqual(errors,[]);check('Dense desktop/mobile layout without horizontal scrolling or page errors',name);
  await page.close();
  const context=await browser.newContext({javaScriptEnabled:false,viewport:{width:390,height:844}});const plain=await context.newPage();await plain.goto(origin+'/roadmap');
  assert.equal(await plain.locator('.roadmap-items > li').count(),generated.roadmapEntries.length);assert.equal(await plain.locator('.capability-card,.release-acceptance,details').count(),0);
  check('All pending rows render without JavaScript or expansion controls',name);await context.close();
 }finally{await browser.close();}
}
writeFileSync(path.join(output,'browser-checks.json'),JSON.stringify({origin,pending:generated.roadmapEntries.length,checks,fullSuiteRun:false},null,2)+'\n');
console.log(checks.length,'roadmap/capability observations passed');

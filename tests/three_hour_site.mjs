// Publication checks for the source-backed December16 afternoon increment.
import assert from 'node:assert/strict';
import {readFileSync, writeFileSync, mkdirSync} from 'node:fs';
import {chromium, firefox} from 'playwright';
import {routeSourcePaths} from './route_sources.mjs';

const origin=process.env.GANDR_SITE_URL || 'http://127.0.0.1:5575';
const routes=JSON.parse(readFileSync('build/website-source/build/gandr/manifest.json')).routes;
const catalog=JSON.parse(readFileSync('build/site-examples/manifest.json'));
const observations=[];
const cases=[
  {slug:'record-callback',file:'examples/components/RecordCallback.gsx',button:'Save profile',text:'Bea'},
  {slug:'enum-callback',file:'examples/components/EnumCallback.gsx',button:null,text:'¡Hola, Ada!'},
  {slug:'imported-record',file:'examples/modules/record-result/App.gsx',button:'Increment',text:'3 (true)'},
  {slug:'record-effect',file:'examples/reactivity/RecordEffect.gsx',button:'Update profile',text:'Bea (38)'},
];
for(const [engine,type] of [['chromium',chromium],['firefox',firefox]]){
 const browser=await type.launch({headless:true});
 try {
  const page=await browser.newPage();const errors=[];page.on('pageerror',e=>errors.push(e.message));
  for(const item of cases){
   assert.equal((await page.goto(origin+'/learn/examples/'+item.slug)).status(),200);
   await page.waitForFunction(()=>globalThis.gooseSolid?.accepted===true);
   assert((await page.locator('pre code').allTextContents()).includes(readFileSync(item.file,'utf8')));
   await page.getByRole('button',{name:'Preview',exact:true}).click();
   await page.waitForFunction(()=>document.querySelector('.example-preview-panel iframe')?.contentWindow?.gooseSolid?.accepted===true);
   const frame=page.frameLocator('.example-preview-panel iframe');
   if(item.button)await frame.getByRole('button',{name:item.button,exact:true}).click();else await frame.getByRole('button').first().click();
   await frame.getByText(item.text,{exact:true}).waitFor();
   await page.getByRole('button',{name:'Code',exact:true}).click();
   await page.getByRole('button',{name:'Preview',exact:true}).click();
   await frame.getByText(item.text,{exact:true}).waitFor();
   const path='/demos/'+item.slug,route=routes.find(r=>r.path===path);
   const sources=routeSourcePaths(process.cwd(),route);assert(sources.includes(item.file));
   assert.equal((await page.goto(origin+'/source/page'+path)).status(),200);
   assert.deepEqual(await page.locator('.source-input pre code').allTextContents(),sources.map(p=>readFileSync(p,'utf8')));
   observations.push({engine,check:'canonical source, retained executing preview and exact Source chain',example:item.slug});
  }
  assert.equal((await page.goto(origin+'/reference/callbacks')).status(),200);
  for(const name of ['ExampleRecordCallbackSource','ExampleEnumCallbackSource'])assert.equal(await page.locator(`[data-example-player="${name}"]`).count(),1);
  assert.equal((await page.goto(origin+'/reference/effect')).status(),200);
  assert.equal(await page.locator('[data-example-player="ExampleRecordEffectSource"]').count(),1);
  observations.push({engine,check:'Reference embeds canonical callback and effect players'});
  assert.equal((await page.goto(origin+'/samples/filesystem-site')).status(),200);
  await page.waitForFunction(()=>globalThis.gooseSolid?.accepted===true);
  const sample=catalog.examples.find(e=>e.path==='/samples/filesystem-site');assert(sample);
  const expected=sample.projectFiles.map(f=>readFileSync(sample.project+'/'+f.path,'utf8'));
  assert.deepEqual(await page.locator('.example-file-panel pre code').allTextContents(),expected);
  await page.getByRole('button',{name:'Tree',exact:true}).click();
  await page.getByText('routes',{exact:true}).click();
  await page.getByRole('button',{name:'Open routes/counter.gsx',exact:true}).click();
  const panel=page.locator('.example-file-panel:not(.is-hidden) pre code');assert.equal(await panel.textContent(),readFileSync(sample.project+'/routes/counter.gsx','utf8'));
  const downloadManifest=await page.request.get(origin+sample.download.replace(/\.zip$/,'.json'));assert.equal(downloadManifest.status(),200);
  const archiveMeta=await downloadManifest.json();assert.deepEqual(archiveMeta.files.map(f=>f.path).sort(),sample.projectFiles.map(f=>sample.project+'/'+f.path).sort());
  const zip=await page.request.get(origin+sample.download);assert.equal(zip.status(),200);
  assert.deepEqual(await zip.body(),readFileSync('build/filesystem-site-downloads/filesystem-site-source.zip'));
  assert.equal((await page.goto(origin+'/learn/building/development')).status(),200);
  assert.equal(await page.locator('[data-example-player="ExampleFilesystemSiteSource"]').count(),1);
  assert.equal((await page.goto(origin+'/learn/examples/development-reload')).status(),200);
  await page.waitForFunction(()=>globalThis.gooseSolid?.accepted===true);
  const reload=catalog.examples.find(e=>e.path==='/learn/examples/development-reload');assert(reload);
  assert.deepEqual(await page.locator('.example-file-panel pre code').allTextContents(),reload.projectFiles.map(f=>readFileSync(reload.project+'/'+f.path,'utf8')));
  assert.equal(await page.getByRole('button',{name:'Preview',exact:true}).count(),0);
  observations.push({engine,check:'development workflow displays the exact executed sources and instructions without a misleading embedded preview'});
  assert.deepEqual(errors,[]);
  observations.push({engine,check:'complete sample files, tree selection, exact download and canonical configuration in guide'});
 } finally {await browser.close();}
}
mkdirSync('build/three-hour-dec16',{recursive:true});
writeFileSync('build/three-hour-dec16/site-increments.json',JSON.stringify({origin,observations},null,2)+'\n');
console.log(`PASS afternoon website increments: ${observations.length} browser observations`);

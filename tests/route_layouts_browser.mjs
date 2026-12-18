// Actual filesystem-built routes, source grouping and documentation players.
import assert from 'node:assert/strict';
import {chromium,firefox} from 'playwright';
import {readFileSync,writeFileSync,readdirSync,existsSync,mkdirSync} from 'node:fs';
import path from 'node:path';import os from 'node:os';
import {routeSourceBytes,routeSourcePaths} from './route_sources.mjs';
const origin='http://127.0.0.1:5575',checks=[];mkdirSync('build/route-layouts-review',{recursive:true});
const manifest=JSON.parse(readFileSync('build/website-source/build/gandr/manifest.json')),catalog=JSON.parse(readFileSync('build/site-examples/manifest.json')),entry=catalog.examples.find(e=>e.path==='/learn/examples/route-layouts');
function executable(name,type){if(existsSync(type.executablePath()))return type.executablePath();const cache=path.join(os.homedir(),'.cache/ms-playwright');for(const d of readdirSync(cache).filter(x=>x.startsWith(name==='chromium'?'chromium_headless_shell-':'firefox-')).sort().reverse()){const p=path.join(cache,d,name==='chromium'?'chrome-headless-shell-linux64/chrome-headless-shell':'firefox/firefox');if(existsSync(p))return p;}throw Error('Missing '+name);}
for(const[name,type]of[['chromium',chromium],['firefox',firefox]]){
 const browser=await type.launch({headless:true,executablePath:executable(name,type)});
 try{
  const page=await browser.newPage({viewport:{width:1280,height:900}}),errors=[];page.on('pageerror',e=>errors.push(String(e)));
  const route=manifest.routes.find(r=>r.path==='/demos/route-layouts/details');
  await page.goto(origin+route.path);await page.waitForFunction(()=>globalThis.gooseSolid?.accepted);
  assert.equal(await page.title(),'Nested page / Gandr');assert.deepEqual(await page.locator('#solid-view p').allTextContents(),['Outer count: 0','Nested count: 100','Page count: 20']);
  assert.equal(await page.evaluate(()=>gooseSolid.metrics.textWrites.length),0);
  const asset=await page.locator('#solid-state').getAttribute('data-wasm');assert.equal(asset,'/_pages/'+route.module+'.wasm');assert.deepEqual(await(await page.request.get(origin+asset)).body(),readFileSync('build/public/pages/'+route.module+'.wasm'));
  await page.evaluate(()=>globalThis.layoutButtons=Array.from(document.querySelectorAll('#solid-view button')));
  for(const[label,field,value]of[['Increment page',2,'21'],['Increment outer layout',0,'1'],['Increment nested layout',1,'101']]){
   await page.getByRole('button',{name:label,exact:true}).click();await page.waitForFunction(({field,value})=>gooseSolid.exports.read(field)===BigInt(value),{field,value});
  }
  assert.deepEqual(await page.locator('#solid-view p').allTextContents(),['Outer count: 1','Nested count: 101','Page count: 21']);
  assert(await page.evaluate(()=>layoutButtons.every((node,i)=>node===document.querySelectorAll('#solid-view button')[i])));
  assert.deepEqual(await page.evaluate(()=>gooseSolid.metrics.textWrites),[{id:2,text:'21'},{id:0,text:'1'},{id:1,text:'101'}]);checks.push({engine:name,check:'Matched SSR/Wasm, page title, independent signals and retained DOM across nested layouts'});
  await page.getByRole('link',{name:'View route sources',exact:true}).click();const files=routeSourcePaths(process.cwd(),route);assert.deepEqual(await page.locator('.source-input pre code').allTextContents(),routeSourceBytes(process.cwd(),route));
  assert.deepEqual(await page.locator('.source-input h2').allTextContents(),files.map(f=>f.replace(/^website\//,'')));checks.push({engine:name,check:'Source shows exact leaf, outer/inner layout and CSS in manifest order'});
  await page.goto(origin+'/demos/route-layouts');await page.waitForFunction(()=>globalThis.gooseSolid?.accepted);assert.deepEqual(await page.locator('#solid-view p').allTextContents(),['Outer count: 0','Page count: 10']);assert.equal(await page.title(),'Layout index / Gandr');
  const indexAsset=await page.locator('#solid-state').getAttribute('data-wasm');assert.notEqual(indexAsset,asset);await page.getByRole('link',{name:'Nested page',exact:true}).click();await page.waitForFunction(()=>globalThis.gooseSolid?.accepted&&gooseSolid.exports.read(2)===20n);assert.equal(await page.evaluate(()=>gooseSolid.exports.read(0)),0n);checks.push({engine:name,check:'Named index and nested leaf load separate modules and fresh full-document layout state'});
  await page.goto(origin+'/learn/examples/route-layouts');await page.waitForFunction(()=>globalThis.gooseSolid?.accepted);assert.equal(await page.getByRole('group',{name:'Project source files'}).getByRole('button').count(),4);
  for(let i=0;i<entry.projectFiles.length;i++){
   const file=entry.projectFiles[i].path;await page.getByRole('group',{name:'Project source files'}).getByRole('button',{name:file,exact:true}).click();assert.equal(await page.locator('#example-file-panel-'+i+' pre code').textContent(),readFileSync(entry.project+'/'+file,'utf8'));
  }
  await page.getByRole('button',{name:'Preview',exact:true}).click();const live=await(await page.locator('#example-preview-panel iframe').elementHandle()).contentFrame();await live.waitForFunction(()=>globalThis.gooseSolid?.accepted);await live.getByRole('button',{name:'Increment page',exact:true}).click();await live.waitForFunction(()=>gooseSolid.exports.read(2)===21n);checks.push({engine:name,check:'Four-file example tabs show exact authoring sources and an executing nested route preview'});
  await page.goto(origin+'/learn/building/layouts');await page.waitForFunction(()=>globalThis.gooseSolid?.accepted);const player=page.locator('[data-example-player="ExampleRouteLayoutsSource"]');assert.equal(await player.locator('pre code:visible').textContent(),readFileSync(entry.source,'utf8'));await player.getByRole('button',{name:'Preview',exact:true}).click();const frame=await(await player.locator('iframe').elementHandle()).contentFrame();await frame.waitForFunction(()=>globalThis.gooseSolid?.accepted);await frame.getByRole('button',{name:'Increment nested layout',exact:true}).click();await frame.waitForFunction(()=>gooseSolid.exports.read(1)===101n);assert.deepEqual(errors,[]);checks.push({engine:name,check:'New Learn article uses the same real layout source and running preview'});
 }finally{await browser.close();}
}
writeFileSync('build/route-layouts-review/browser-checks.json',JSON.stringify({checks,fullSuiteRun:false,benchmarksRun:false},null,2)+'\n');console.log(checks.length,'route-layout browser observations passed');

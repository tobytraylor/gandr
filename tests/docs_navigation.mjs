import assert from 'node:assert/strict';
import {spawn} from 'node:child_process';
import {readFileSync,writeFileSync,existsSync,readdirSync} from 'node:fs';
import path from 'node:path';import os from 'node:os';
import {fileURLToPath} from 'node:url';
import {chromium,firefox} from 'playwright';
import {routeSourceBytes} from './route_sources.mjs';
import {ports} from './ports.mjs';
const root=fileURLToPath(new URL('../',import.meta.url)),origin=`http://127.0.0.1:${ports.site}`,checks=[];
const check=(name,target='http')=>{checks.push({name,target});console.log(`PASS ${target}: ${name}`);};
const manifest=JSON.parse(readFileSync(path.join(root,'build/website-source/build/gandr/manifest.json')));
const routes=manifest.routes.filter(r=>r.path==='/learn'||r.path.startsWith('/learn/')||r.path==='/reference'||r.path.startsWith('/reference/'));assert(routes.length>=44);
function executable(name,type){if(existsSync(type.executablePath()))return type.executablePath();const cache=path.join(os.homedir(),'.cache/ms-playwright');for(const dir of readdirSync(cache).filter(d=>d.startsWith(name==='chromium'?'chromium_headless_shell-':'firefox-')).sort((a,b)=>b.localeCompare(a,undefined,{numeric:true}))){const p=path.join(cache,dir,name==='chromium'?'chrome-headless-shell-linux64/chrome-headless-shell':'firefox/firefox');if(existsSync(p))return p;}}
const server=spawn(path.join(root,'build/reactor'),[String(ports.site)],{cwd:root,stdio:['ignore','pipe','pipe']});let log='';server.stdout.on('data',b=>log+=b);server.stderr.on('data',b=>log+=b);
try{
 let ready=false;for(let i=0;i<100;i++){if(server.exitCode!==null)throw Error(log);try{ready=(await fetch(origin+'/health')).ok;}catch{}if(ready)break;await new Promise(r=>setTimeout(r,30));}assert(ready,log);
 const links=new Set();
 for(const route of routes){const response=await fetch(origin+route.path);assert.equal(response.status,200);const html=await response.text();assert(!html.includes('solid-state'),route.path);assert(html.includes('id="docs-outline"'));assert(html.includes('class="docs-outline-list"'));assert(html.includes('href="/source/page'+route.path+'"'));for(const m of html.matchAll(/href="(\/[^"#]*)(?:#[^"]*)?"/g))links.add(m[1]);}
 check(`all ${routes.length} documentation pages render native outlines, source links and no application Wasm`);
 for(const href of links)assert.equal((await fetch(origin+href)).status,200,href);
 check('all native documentation and grouped sidebar destinations resolve');
 const comparison=await(await fetch(origin+'/benchmarks')).text();assert(comparison.includes('<title>Benchmarks / Gandr</title>'));assert(comparison.includes('performance-matrix'));assert(comparison.includes('href="/benchmarks/history"'));
 const history=await(await fetch(origin+'/benchmarks/history')).text();assert(history.includes('<title>Benchmark history / Gandr</title>'));assert(history.includes('Benchmarks, with receipts.'));
 assert.equal(await(await fetch(origin+'/performance')).text(),comparison);
 assert.equal(await(await fetch(origin+'/performance/?from=legacy')).text(),comparison);
 assert.equal((await fetch(origin+'/source/page/performance')).status,200);
 check('Benchmarks is the comparison, history remains separate and the old Performance entry is compatible');
 assert.equal((await fetch(origin+'/learn/building/deployment')).status,404);check('missing deployment capabilities stay out of the published documentation');
 for(const[name,type]of[['chromium',chromium],['firefox',firefox]]){
  const browser=await type.launch({headless:true,executablePath:executable(name,type)});
  try{
   const page=await browser.newPage({viewport:{width:1440,height:1000},reducedMotion:'reduce'});const errors=[];page.on('pageerror',e=>errors.push(String(e)));
   await page.goto(origin+'/learn');await page.waitForSelector('#docs-outline [aria-current="location"]');
   const geometry=await page.evaluate(()=>{const r=s=>{const b=document.querySelector(s).getBoundingClientRect();return{x:b.x,right:b.right,y:b.y};};return{left:r('.docs-sidebar'),article:r('.docs-content'),toc:r('.docs-toc')};});assert(geometry.left.right<geometry.article.x);assert(geometry.article.right<geometry.toc.x);
   assert.equal(await page.locator('.docs-learn-links').isVisible(),true);assert.equal(await page.locator('.docs-reference-links').isVisible(),false);check('desktop Learn layout has independent left navigation, article and right outline',name);
   const targets=await page.locator('.docs-content h2').evaluateAll(nodes=>nodes.map(n=>n.id));assert(targets.length>=6);
   for(const id of [targets[3],targets[1],targets[4]]){
    await page.evaluate(id=>{const h=document.getElementById(id),header=document.querySelector('.site-header').getBoundingClientRect();scrollTo({top:h.getBoundingClientRect().top+scrollY-header.bottom-16,behavior:'instant'});},id);
    await page.waitForFunction(id=>document.querySelector('#docs-outline [aria-current="location"]')?.getAttribute('href')==='#'+id,id);
   }
   check('outline follows downward and upward scrolling and chooses exactly one active heading',name);assert.equal(await page.locator('#docs-outline [aria-current="location"]').count(),1);
   await page.evaluate(()=>scrollTo({top:0,behavior:'instant'}));await page.locator(`#docs-outline a[href="#${targets[3]}"]`).click();
   await page.waitForFunction(id=>location.hash==='#'+id&&document.querySelector('#docs-outline [aria-current="location"]')?.getAttribute('href')==='#'+id,targets[3]);
   check('outline clicks use real anchors and update the active section at the sticky-header offset',name);
   await page.goto(origin+'/learn#'+targets[4]);await page.waitForFunction(id=>document.querySelector('#docs-outline [aria-current="location"]')?.getAttribute('href')==='#'+id,targets[4]);
   await page.evaluate(()=>dispatchEvent(new PageTransitionEvent('pageshow',{persisted:true})));await page.waitForFunction(()=>document.querySelectorAll('#docs-outline [aria-current="location"]').length===1);check('direct hash loads and history restoration recalculate the current section',name);
   await page.locator('.nav-links a',{hasText:'Reference'}).click();await page.waitForURL(origin+'/reference');assert(await page.locator('.docs-reference-links').isVisible());assert(!(await page.locator('.docs-learn-links').isVisible()));
   await page.goBack();await page.waitForURL(origin+'/learn#'+targets[4]);
   await page.waitForFunction(id=>document.querySelector('#docs-outline [aria-current="location"]')?.getAttribute('href')==='#'+id,targets[4]);
   await page.goForward();await page.waitForURL(origin+'/reference');assert(await page.locator('.docs-reference-links').isVisible());
   check('real Back and Forward restore the heading selection and correct documentation section',name);
   await page.locator('.docs-reference-links a[href="/reference/signal"]').evaluate(link=>{for(let parent=link.parentElement;parent;parent=parent.parentElement)if(parent.tagName==='DETAILS')parent.open=true;});await page.locator('.docs-reference-links a[href="/reference/signal"]').click();assert.equal(await page.locator('.docs-sidebar a[aria-current="page"]').textContent(),'signal');assert.equal(await page.locator('.nav-links a[aria-current="true"]').textContent(),'Reference');
   assert.equal(await page.locator('.docs-content pre').first().textContent(),readFileSync(path.join(root,'website/snippets/Counter.gsx'),'utf8'));check('Reference navigation selects actual keyword pages and displays the checked source',name);
   await page.locator('.nav-source').click();const route=routes.find(r=>r.path==='/reference/signal');assert.deepEqual(await page.locator('.source-input pre code').allTextContents(),routeSourceBytes(root,route));check('Reference Source views retain exact Markdown and GSX template provenance',name);
   await page.goto(origin+'/learn/concepts/stores');
   assert.equal(await page.locator('#doc-store-update').textContent(),readFileSync(path.join(root,'examples/reactivity/StoreUpdate.gsx'),'utf8'));
   assert.equal(await page.locator('.docs-sidebar a[aria-current="page"]').textContent(),'Draft updates and stores');
   await page.locator('.docs-learn-links a[href="/learn/building/todo"]').evaluate(link=>{for(let parent=link.parentElement;parent;parent=parent.parentElement)if(parent.tagName==='DETAILS')parent.open=true;});await page.locator('.docs-learn-links a[href="/learn/building/todo"]').click();
   assert.equal(await page.locator('.docs-content a[href="/samples/todo"]').count(),1);
   assert((await page.locator('.docs-content').textContent()).includes('client-only'));
   await page.goto(origin+'/reference/update');
   assert.equal(await page.locator('.docs-sidebar a[aria-current="page"]').textContent(),'update');
   assert((await page.locator('.docs-content').textContent()).includes('Props and derived signals are read-only'));
   check('draft and Todo guides link supported profiles and display the exact compile-checked draft source',name);
   for(const width of [320,390,768,1280]){await page.setViewportSize({width,height:900});await page.goto(origin+'/reference/signal');assert(await page.evaluate(()=>document.documentElement.scrollWidth<=innerWidth+1),String(width));}
   check('documentation fits phone, tablet and desktop widths without horizontal page overflow',name);
   await page.setViewportSize({width:390,height:844});await page.goto(origin+'/reference/signal');
   await page.screenshot({path:path.join(root,`results/docs-${name}-mobile.png`)});
   await page.setViewportSize({width:1440,height:1000});await page.goto(origin+'/learn');await page.screenshot({path:path.join(root,`results/docs-${name}-desktop.png`)});assert.deepEqual(errors,[]);
   const nojs=await browser.newContext({javaScriptEnabled:false,viewport:{width:1440,height:1000}});const staticPage=await nojs.newPage();await staticPage.goto(origin+'/learn');assert(await staticPage.locator('#docs-outline a').count()>6);await staticPage.locator('.nav-links a',{hasText:'Reference'}).click();assert(await staticPage.locator('.docs-reference-links').isVisible());await staticPage.locator('.docs-reference-links > details > summary').filter({hasText:/^Language$/}).click();await staticPage.locator('.docs-reference-links a[href="/reference/async"]').click();assert.equal(await staticPage.locator('h1').textContent(),'async / await');await nojs.close();check('Learn, Reference and outline links remain useful with JavaScript disabled',name);
  }finally{await browser.close();}
 }
 assert(!log.includes('runtime error'),log);
}finally{server.kill('SIGTERM');await new Promise(r=>server.once('exit',r));}
writeFileSync(path.join(root,'build/docs-navigation-review/docs-browser-checks.json'),JSON.stringify({date:new Date().toISOString(),checks,documents:routes.length,scope:'Native Learn/Reference navigation and Goose-generated heading outlines; independent browser scroll presentation. No Solid scroll code, client router or unsupported feature guides.'},null,2)+'\n');
console.log(`${checks.length} documentation navigation checks passed`);

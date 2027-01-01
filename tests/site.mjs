import {ports} from './ports.mjs';
import assert from 'node:assert/strict';
import {spawn} from 'node:child_process';
import {readFileSync,writeFileSync,existsSync,readdirSync} from 'node:fs';
import {fileURLToPath} from 'node:url';
import path from 'node:path';
import os from 'node:os';
import {gzipSync} from 'node:zlib';
import {createHash} from 'node:crypto';
import {chromium,firefox} from 'playwright';
import {checkExampleExplorer} from './example-explorer.mjs';
import {checkCapabilities} from './capabilities.mjs';
import {routeSourceBytes} from './route_sources.mjs';
const root=fileURLToPath(new URL('../',import.meta.url)),origin=`http://127.0.0.1:${ports.site}`;
const routeManifest=JSON.parse(readFileSync(path.join(root,'build/website-source/build/gandr/manifest.json')));
const homeRoute=routeManifest.routes.find(r=>r.path==='/');
const homeWasm=`/_pages/${homeRoute.module}.wasm`;
const examples=JSON.parse(readFileSync(path.join(root,'build/site-examples/manifest.json')));
const checks=[],engines=[];
const check=(name,target='native-http',evidence={})=>{checks.push({name,target,...evidence});console.log(`PASS ${target}: ${name}`);};
function executable(name,type){
  const explicit=process.env[`PROTOTYPE_${name.toUpperCase()}_EXECUTABLE`];if(explicit)return explicit;
  if(existsSync(type.executablePath()))return type.executablePath();
  const cache=path.join(os.homedir(),'.cache/ms-playwright');
  for(const dir of readdirSync(cache).filter(d=>d.startsWith(name==='chromium'?'chromium_headless_shell-':'firefox-')).sort((a,b)=>b.localeCompare(a,undefined,{numeric:true}))){
    const file=path.join(cache,dir,name==='chromium'?'chrome-headless-shell-linux64/chrome-headless-shell':'firefox/firefox');if(existsSync(file))return file;
  }
}
const server=spawn(path.join(root,'build/reactor'),[String(ports.site)],{cwd:root,stdio:['ignore','pipe','pipe']});
let log='';server.stdout.on('data',b=>{log+=b;});server.stderr.on('data',b=>{log+=b;});
try{
  let ready=false;for(let i=0;i<100;i++){if(server.exitCode!==null)throw Error(log);try{ready=(await fetch(origin+'/health')).ok;}catch{}if(ready)break;await new Promise(r=>setTimeout(r,30));}assert(ready,log);
  const html=await(await fetch(origin+'/')).text();assert.match(html,/<title>Gandr/);assert.match(html,/Think in signals/);assert(html.includes(homeWasm));assert.match(html,/syntax-keyword/);
  const editorManifestBytes=readFileSync(path.join(root,'build/vscode-downloads/manifest.json'));
  const editorManifest=JSON.parse(editorManifestBytes);
  const editorManifestResponse=await fetch(origin+'/downloads/vscode/manifest.json');
  assert.equal(editorManifestResponse.status,200);
  assert.deepEqual(Buffer.from(await editorManifestResponse.arrayBuffer()),editorManifestBytes);
  for(const [url,asset] of Object.entries(editorManifest.assets)) {
    const response=await fetch(origin+url);
    assert.equal(response.status,200,url);
    assert.equal(response.headers.get('content-type').split(';')[0],asset.contentType,url);
    const bytes=Buffer.from(await response.arrayBuffer());
    assert.equal(bytes.length,asset.bytes,url);
    assert.equal(createHash('sha256').update(bytes).digest('hex'),asset.sha256,url);
    assert.deepEqual(bytes,readFileSync(path.join(root,asset.file)),url);
  }
  assert.equal((await fetch(origin+'/downloads/vscode/not-an-asset.vsix')).status,404);
  check('private editor downloads match the validated build manifest and exact packaged bytes');
  assert.match(html,/<header/);assert.match(html,/<nav/);assert.match(html,/<a[^>]*href="\/learn"/);
  assert.match(html,/<p\b[^>]*class="hero-description"[^>]*>A full-stack fine-grained reactive framework built on/);
  assert.match(html,/href="https:\/\/aardappel.github.io\/goose\/"[^>]*>Goose<\/a> that:/);
  assert.match(html,/<ul\b[^>]*class="project-goals"[^>]*>\s*<li\b[^>]*>Makes signals a first-class language construct/);
  assert.match(html,/Is concise for people and LLMs to write/);
  assert.match(html,/target: as fast as SolidJS/);
  assert.match(html,/target: faster than Rust \/ Leptos/);
  assert.match(html,/id="design-assertions"[^>]*>Our design assertions/);
  assert.match(html,/Static types, compiler checks and lint rules help agents catch and repair/);
  assert.match(html,/A minimal vocabulary and one canonical way/);
  assert.match(html,/manual lifetime annotations/);
  const navigation=html.match(/<nav[^>]*aria-label="Main navigation"[\s\S]*?<\/nav>/)[0]; assert(navigation.indexOf('href="/examples"')<navigation.indexOf('href="/learn"')); assert(!navigation.includes('href="/#'));
  check('native Goose renders the landing content, semantic navigation and state image from GSX');
  for(const[path,mime]of[['/site.css','text/css'],[homeWasm,'application/wasm']]){const response=await fetch(origin+path);assert.equal(response.status,200);assert(response.headers.get('content-type').startsWith(mime));}
  check('site assets have correct CSS and Wasm content types');
  const logo=await fetch(origin+'/logo.png');assert.equal(logo.status,200);assert.match(logo.headers.get('content-type'),/^image\/png/);
  assert.deepEqual(Buffer.from(await logo.arrayBuffer()),readFileSync(path.join(root,'website/public/logo.png')));
  assert.match(html,/<img[^>]*src="\/logo.png"/);check('the supplied starter logo is served unchanged as PNG and used in GSX');
  for(const url of ['/learn/routing','/learn/leptos']){
    const entry=routeManifest.routes.find(r=>r.path===url);assert(entry.file.endsWith('.md'));assert.equal(entry.layouts.length,1);
    const document=await(await fetch(origin+url)).text();assert(document.includes('href="/source/page'+url+'"'));assert(!document.includes('solid-state'));
  }
  check('Markdown routes use their matching GSX template and route-specific source link without browser Wasm');

  const source=await(await fetch(origin+'/source/site')).text();assert.match(source,/syntax-tag/);assert.match(source,/&lt;/);assert(!source.includes('<button onClick='));
  assert.match(await(await fetch(origin+'/source/readme')).text(),/LLM coding agents/);
  assert.match(await(await fetch(origin+'/source/documentation')).text(),/guide-goose-values/);
  assert.equal((await fetch(origin+'/source/../../etc/passwd')).status,404);
  check('source views show escaped checked-in code through explicit routes');
  const docs=await(await fetch(origin+'/learn')).text();
  assert.match(docs,/Getting started with Goose/);
  assert(docs.includes('href="https://aardappel.github.io/goose/docs/tutorial.html"'));
  assert.match(docs,/Static types, compiler checks and lint rules give agents guardrails/);
  const documentationPaths=routeManifest.routes.filter(r=>r.path==='/learn'||r.path.startsWith('/learn/')).map(r=>r.path); assert.equal(documentationPaths.length,44);
  assert.deepEqual(routeManifest.routes.map(r=>r.path),['/','/benchmarks','/benchmarks/history',...documentationPaths,...examples.examples.map(e=>e.path),'/examples/todo','/samples','/features','/optimizations','/roadmap'].sort());
  for(const path of ['/learn/','/learn?topic=signals','/%64ocs','/learn/routing','/learn/routing/']){
    const response=await fetch(origin+path);assert.equal(response.status,200,path);
    assert(!(await response.text()).includes('solid-state'),path);
  }
  const routing=await(await fetch(origin+'/learn/routing')).text();assert.match(routing,/Files become pages/);assert.match(routing,/<title>File routing \/ Gandr/);
  assert.equal((await fetch(origin+'/_pages/not-built.wasm')).status,404);
  assert.equal((await fetch(origin+'/learn/not-a-page')).status,404);
  check('discovered nested pages, metadata, query URLs and per-page Wasm are served from the generated manifest');
  const expectedHeads=[
    ['/', 'Gandr — Think in signals. Ship in binaries.', 'A full-stack fine-grained reactive framework built on Goose, with first-class signals and concise code for people and LLMs.'],
    ['/learn', 'Meet Gandr / Documentation', 'Learn Gandr signals, compilation, runtime foundations and local setup.'],
    ['/learn/routing', 'File routing / Gandr', 'Build pages with Gandr filesystem routing and page-specific WebAssembly.'],
  ];
  for(const [url,title,description] of expectedHeads){
    const markup=await(await fetch(origin+url)).text();const [head,body]=markup.split('</head>');
    assert(head.includes(`<title>${title}</title>`),url);assert.equal([...head.matchAll(/<title>/g)].length,1);
    assert(head.includes(`<meta name="description" content="${description}">`),url);
    assert.equal([...head.matchAll(/<meta name="description"/g)].length,1);assert(!/<(?:title|meta)\b/.test(body),url);
  }
  check('GSX Title/Meta declarations populate each document head exactly once and never enter the body');
  const benchmarkIndex=JSON.parse(readFileSync(path.join(root,'build/benchmark-site/index.json')));
  const benchmarkHtml=await(await fetch(origin+'/benchmarks/history')).text();
  assert.match(benchmarkHtml,/Benchmarks, with receipts/);assert(!benchmarkHtml.includes('solid-state'));
  for(const run of benchmarkIndex.runs){
    assert(benchmarkHtml.includes(run.id));
    const metadata=await fetch(origin+run.manifest);assert.equal(metadata.status,200);
    assert(metadata.headers.get('content-type').startsWith('application/json'));
    assert.deepEqual(await metadata.json(),JSON.parse(readFileSync(path.join(root,benchmarkIndex.assets[run.manifest]))));
  }
  for(const [url,file]of Object.entries(benchmarkIndex.assets)){
    const response=await fetch(origin+url);assert.equal(response.status,200);
    assert.deepEqual(Buffer.from(await response.arrayBuffer()),readFileSync(path.join(root,file)));
  }
  assert.equal((await fetch(origin+'/benchmarks/data/not-a-run/manifest.json')).status,404);
  assert.equal((await fetch(origin+'/benchmarks/data/%2e%2e/%2e%2e/etc/passwd')).status,404);
  check('static GSX benchmark history and exact raw JSON downloads match stored runs without client Wasm');
  const performance=benchmarkIndex.performance;
  assert(performance,'A complete performance run must be published before testing this page');
  assert.equal(performance.frameworks.length,6);
  assert.equal(performance.matrix.length,9);
  for(const name of ['React','Vue','Solid','Leptos','Gandr','Svelte'])assert(performance.frameworks.some(f=>f.name.startsWith(name)));
  const performanceResponse=await fetch(origin+'/performance');assert.equal(performanceResponse.status,200);
  const performanceHtml=await performanceResponse.text();
  assert.match(performanceHtml,/<title>Benchmarks \/ Gandr/);assert(!performanceHtml.includes('solid-state'));
  assert(performanceHtml.includes(performance.id));
  for(const framework of performance.frameworks)for(const part of framework.name.split(' '))assert(performanceHtml.includes(part));
  const full=await(await fetch(origin+performance.summary)).json();
  assert.equal(full.results.length,performance.frameworks.length*performance.matrix.length);
  for(const row of performance.matrix)for(const cell of row.values){
    const raw=full.results.find(r=>r.benchmark===row.case&&r.framework===cell.framework);
    assert.equal(cell.median,raw.values.total.median);
    assert.equal(cell.samples,raw.values.total.values.length);
    assert(performanceHtml.includes(cell.raw));
  }
  const delivery=JSON.parse(readFileSync(path.join(root,'website/benchmarks/wasm-delivery.json')));
  const sum=(files,kind,wasmOnly=false)=>files.filter(f=>!wasmOnly||f.path.endsWith('.wasm')).reduce((n,f)=>n+f[kind],0);
  const sizeRows=[
    ['Wasm, uncompressed','rawBytes',true],['Wasm, gzip','gzipBytes',true],
    ['Supporting JavaScript, gzip','gzipBytes',false],['Wasm + JavaScript, uncompressed','rawBytes',false],
    ['Wasm + JavaScript, gzip','gzipBytes',false],
  ];
  for(const [label,kind,wasmOnly] of sizeRows){
    const numbers=['goose','leptos'].map(name=>((sum(delivery[name],kind,wasmOnly)-(label.startsWith('Supporting')?sum(delivery[name],kind,true):0))/1024).toFixed(1));
    for(const value of numbers)assert(performanceHtml.includes('>'+value+'</td>'),label);
  }
  assert(performanceHtml.includes('id="wasm-size"'));
  assert(performanceHtml.includes(delivery.gooseBuildRun)&&performanceHtml.includes(delivery.leptosBuildRun));
  check('performance page preserves a complete six-build comparison and links the exact stored samples');
  const tradeoffs=await(await fetch(origin+'/learn/leptos')).text();
  const roadmap=await(await fetch(origin+'/optimizations')).text();
  for(const body of [tradeoffs,roadmap]){assert(!body.includes('solid-state'));assert.match(body,/<h1\b/);}
  assert.match(tradeoffs,/ArcRwSignal&lt;String&gt;/);
  for(const text of ['Memory safety does not require a GC','20,000-row','Automatic async','working_with_signals.html','reactive_stores'])assert(tradeoffs.includes(text),text);
  for(const body of [performanceHtml,roadmap]){
    for(const text of ['Cheaper bookkeeping.','Measured Goose-only comparison','Reduce remaining draft and discovery costs.','Build-time comparison.'])assert(body.includes(text),text);
    assert(body.includes('/learn/leptos'));
  }
  assert.match(roadmap,/id="implemented"/);assert.match(roadmap,/id="planned"/);
  assert.match(performanceHtml,/id="planned-optimizations"/);
  const dirty=JSON.parse(readFileSync(path.join(root,'results/collection-dirty/adaptive-comparison.json')));
  for(const body of [performanceHtml,roadmap]){
    assert(body.includes(dirty.run));assert(!body.includes('performance validation pending'));
    for(const row of dirty.rows)for(const role of ['before','after'])for(const metric of ['scriptMs','totalMs']){
      assert(body.includes('>'+row[role][metric].toFixed(1)+'</td>'));
    }
  }
  check('tradeoff and roadmap pages distinguish tested scope, matched dirty-row evidence and planned investigations');

  const release=await(await fetch(origin+'/roadmap')).text();
  assert.match(release,/<title>Release roadmap \/ Gandr/);assert(!release.includes('solid-state'));
  assert.match(release,/self-hosted developer preview/);assert.match(release,/acceptance details below are a proposal/);
  const releaseIds=Array.from({length:24},(_,i)=>`R${String(i+1).padStart(2,'0')}`);
  assert.deepEqual([...release.matchAll(/id="(R\d{2})"/g)].map(m=>m[1]),releaseIds);
  assert.equal([...release.matchAll(/class="release-acceptance"/g)].length,24);
  assert.equal([...release.matchAll(/id="P\d{2}"/g)].length,6);
  const backlog=readFileSync(path.join(root,'docs/design/burndown.md'),'utf8');
  for(const ref of new Set([...release.matchAll(/\bB\d{3}\b/g)].map(m=>m[0])))assert(backlog.includes(`**${ref} `),ref);
  check('release checklist preserves 24 stable gates, six proposed preview criteria and valid implementation references');

  const publicExamples=examples.examples.filter(e=>!e.chapter);
  assert(publicExamples.length>0);assert.equal(new Set(publicExamples.map(e=>e.path)).size,publicExamples.length);
  const exampleBodies=[];
  for(const entry of publicExamples){
    const response=await fetch(origin+entry.path);assert.equal(response.status,200);
    const body=await response.text();assert(body.includes(entry.source));exampleBodies.push([entry.path,body]);
    const route=routeManifest.routes.find(r=>r.path===entry.path);assert(route);
    assert.equal(body.includes('solid-state'),Boolean(entry.preview));
    if(entry.preview)assert.equal((await fetch(origin+entry.preview)).status,200,entry.preview);
    for(const ref of entry.capability.match(/B\d{3}/g))assert(backlog.includes(`**${ref} `),ref);
  }
  check('source-backed example catalog has unique discovered pages, live targets and valid capability references');

  const pages=new Map([['/',html],['/learn',docs]]),hrefs=new Set();
  const features=await(await fetch(origin+'/features')).text();
  for(const[base,body]of[['/',html],['/learn',docs],['/performance',performanceHtml],['/learn/leptos',tradeoffs],['/optimizations',roadmap],['/roadmap',release],['/features',features],...exampleBodies])for(const match of body.matchAll(/href="([^"]+)"/g)){
    const href=match[1];if(!href.startsWith('/')&&!href.startsWith('#'))continue;
    const url=new URL(href,origin+base);hrefs.add(url.pathname+url.hash);
    if(!pages.has(url.pathname)){const response=await fetch(url);assert.equal(response.status,200,href);pages.set(url.pathname,await response.text());}
    if(url.hash)assert(pages.get(url.pathname).includes(`id="${url.hash.slice(1)}"`),href);
  }
  check('all local navigation and demo/source links resolve, including fragment targets','native-http',{links:hrefs.size});
  const manifest=JSON.parse(readFileSync(path.join(root,'build/website-source/build/gandr',homeRoute.module,'manifest.json')));
  assert.equal(manifest.root,'Page');assert.equal(manifest.fields.filter(f=>f.kind==='signal').length,2);assert.equal(manifest.events.length,4);
  check('counter and example selection are compiler-generated signals and events');
  for(const[name,type]of[['chromium',chromium],['firefox',firefox]]){
    const browser=await type.launch({headless:true,executablePath:executable(name,type)});engines.push({name,version:browser.version()});
    try{
      const ssr=await browser.newContext({javaScriptEnabled:false,viewport:{width:1440,height:1000}});const staticPage=await ssr.newPage();await staticPage.goto(origin+'/');
      assert.equal(await staticPage.locator('#doc-hero-counter').textContent(),readFileSync(path.join(root,'website/snippets/Counter.gsx'),'utf8'));
      assert.match(await staticPage.locator('h1').innerText(),/Think in signals/);assert.equal(await staticPage.locator('.live-preview > div > div > span:first-child').innerText(),'0');assert.equal(await staticPage.locator('.live-preview > div > div > span:nth-child(2) > strong').innerText(),'0');
      assert((await staticPage.locator('.hero-code:visible').innerText()).includes('\n'));assert.equal(await staticPage.locator('main').count(),1);
      assert.equal(await staticPage.locator('.hero-code:visible .syntax-keyword').first().innerText(),'fn');
      assert.notEqual(await staticPage.locator('.hero-code:visible .syntax-keyword').first().evaluate(el=>getComputedStyle(el).color),await staticPage.locator('.hero-code:visible code').evaluate(el=>getComputedStyle(el).color));
      check('complete landing content and highlighted code render with JavaScript disabled',name);await ssr.close();
      const page=await browser.newPage({viewport:{width:1440,height:1050}});const errors=[];page.on('pageerror',e=>errors.push(String(e)));
      await page.goto(origin+'/');await page.waitForFunction(()=>globalThis.gooseSolid?.accepted);
      const boot=await page.evaluate(()=>({copies:gooseSolid.metrics.copies,writes:gooseSolid.metrics.textWrites.length,attrs:gooseSolid.metrics.attributeWrites.length}));
      assert.deepEqual(boot,{copies:1,writes:0,attrs:0});check('generated Wasm resumes the native image without initial text or attribute rewrites',name);
      assert.equal(await page.title(),expectedHeads[0][1]);
      assert.equal(await page.locator('head meta[name="description"]').getAttribute('content'),expectedHeads[0][2]);
      assert.equal(await page.locator('body title, body meta').count(),0);
      check('component-authored head metadata survives Wasm activation without body placeholders',name);
      await page.evaluate(()=>{globalThis.savedHeading=document.querySelector('h1');globalThis.savedButton=document.querySelector('.live-preview > div > button:first-of-type');});
      await page.locator('.live-preview > div > button:first-of-type').click();await page.locator('.live-preview > div > button:first-of-type').click();await page.locator('.live-preview > div > button:first-of-type').click();
      assert.equal(await page.locator('.live-preview > div > div > span:first-child').innerText(),'3');assert.equal(await page.locator('.live-preview > div > div > span:nth-child(2) > strong').innerText(),'6');
      assert(await page.evaluate(()=>savedHeading===document.querySelector('h1')&&savedButton===document.querySelector('.live-preview > div > button:first-of-type')));
      check('live signal increments and derived values update without replacing surrounding DOM',name);
      assert.equal(await page.getByRole('button',{name:/Async direction/}).count(),0);
      assert.equal(await page.locator('.design-preview').count(),0);
      assert(await page.locator('.live-preview').isVisible());
      await page.locator('.live-preview > div > button:last-of-type').click();assert.equal(await page.locator('.live-preview > div > div > span:first-child').innerText(),'0');assert(await page.locator('.live-preview > div > button:last-of-type').isDisabled());
      assert.equal(await page.locator('.hero-code:visible .syntax-keyword').first().innerText(),'fn');
      check('example selector preserves syntax colors, labels design syntax and retains counter state',name);
      await page.reload();await page.waitForFunction(()=>globalThis.gooseSolid?.accepted);await page.keyboard.press('Tab');
      assert.equal(await page.evaluate(()=>document.activeElement.textContent),'Skip to content');await page.keyboard.press('Enter');assert.equal(new URL(page.url()).hash,'#content');
      check('keyboard navigation exposes a working skip link and semantic navigation',name);
      await page.goto(origin+'/');await page.waitForFunction(()=>globalThis.gooseSolid?.accepted);
      for(const width of [320,390,768,1440]){await page.setViewportSize({width,height:1000});
        const size=await page.evaluate(()=>({viewport:innerWidth,page:document.documentElement.scrollWidth,code:document.querySelector('.showcase').getBoundingClientRect().right,
          overflow:[...document.querySelectorAll('body *')].filter(el=>el.getBoundingClientRect().right>innerWidth+1&&getComputedStyle(el).position!=='absolute').map(el=>({tag:el.tagName,class:el.className,right:el.getBoundingClientRect().right})).slice(0,8)}));
        assert(size.page<=size.viewport+1,JSON.stringify({width,...size}));assert(size.code<=width+1,JSON.stringify({width,...size}));
      }
      check('landing layout fits 320px, 390px, 768px and desktop without page overflow',name);
      await page.goto(origin+'/');assert(await page.locator('.brand-logo').evaluate(img=>img.complete&&img.naturalWidth>0));
      await page.goto(origin+'/');await page.evaluate(()=>scrollTo(0,0));
      await page.waitForFunction(()=>document.documentElement.style.getPropertyValue('--page-scroll-y')==='0');
      const logoGeometry=await page.locator('.hero-logo').evaluate(img=>{const a=img.getBoundingClientRect(),b=document.querySelector('.site-header').getBoundingClientRect();return{width:a.width,top:a.top,bottom:a.bottom,navBottom:b.bottom,z:+getComputedStyle(img).zIndex};});
      assert(logoGeometry.width===520&&logoGeometry.top<logoGeometry.navBottom&&logoGeometry.bottom>logoGeometry.navBottom);
      assert.equal(await page.locator('.site-header .brand').evaluate(el=>+getComputedStyle(el).opacity),0);
      await page.evaluate(()=>scrollTo(0,600));
      await page.waitForFunction(()=>+document.documentElement.style.getPropertyValue('--page-scroll-y')>=600);
      assert.equal(await page.locator('.site-header .brand').evaluate(el=>+getComputedStyle(el).opacity),1);
      assert.equal(await page.locator('.hero-logo').evaluate(el=>+getComputedStyle(el).opacity),0);
      assert.equal(await page.locator('.site-header').evaluate(el=>Math.round(el.getBoundingClientRect().top)),0);
      await page.evaluate(()=>scrollTo(0,0));
      await page.waitForFunction(()=>document.documentElement.style.getPropertyValue('--page-scroll-y')==='0');
      check('large landing logo crosses the navbar and gives way to its sticky compact logo on scroll',name);
      await page.setViewportSize({width:1440,height:1050});await page.screenshot({path:path.join(root,`results/site-${name}-desktop.png`),fullPage:true});
      await page.setViewportSize({width:390,height:844});await page.screenshot({path:path.join(root,`results/site-${name}-mobile.png`),fullPage:true});
      const requests=[];page.on('request',request=>requests.push(request.url()));
      const inventory=JSON.parse(readFileSync(path.join(root,'docs/examples.json'),'utf8'));
      for(const [lesson,examples] of [
        ['/learn/goose',[['doc-goose-basics','GooseBasics.goose']]],
        ['/learn/goose/memory-and-arrays',[['doc-goose-arrays','GooseArrays.goose'],['doc-goose-inline','GooseInline.goose'],['doc-goose-references','GooseReferences.goose']]],
      ]){
        await page.goto(origin+lesson);
        for(const [id,file] of examples){
          assert.equal(await page.locator('#'+id).textContent(),readFileSync(path.join(root,'website/snippets',file),'utf8'));
          const snippet=inventory.snippets.find(entry=>entry.id===id);
          if(snippet.mode==='run')assert.equal(await page.locator('#'+id+'-output').textContent(),snippet.stdout);
          else {assert.equal(await page.locator('#'+id+'-output').count(),0);assert((await page.locator('article').textContent()).includes(snippet.diagnostic));}
        }
      }
      await page.goto(origin+'/learn');
      assert.match(await page.locator('h1').innerText(),/Meet Gandr/);assert.equal(await page.locator('article').count(),1);
      await page.getByRole('link',{name:'Quick start',exact:true}).click();assert.equal(new URL(page.url()).pathname,'/learn/quick-start');assert.match(await page.locator('article').innerText(),/make build/);await page.goto(origin+'/learn');
      assert(!requests.some(url=>url.endsWith('.wasm')));check('GSX documentation is readable, navigable and needs no Wasm for static content',name);
      await page.goto(origin+'/reference/callbacks');
      assert.equal(await page.locator('#doc-bool-callbacks').textContent(),readFileSync(path.join(root,'examples/reactivity/examples/BoolCallbacks.gsx'),'utf8'));
      await page.goto(origin+'/learn');
      await page.getByRole('link',{name:'Routing and layouts',exact:true}).click();assert.equal(new URL(page.url()).pathname,'/learn/routing');
      assert.match(await page.locator('h1').innerText(),/Files become pages/);assert.equal(await page.title(),'File routing / Gandr');
      assert(!requests.some(url=>url.endsWith('.wasm')));await page.goBack();assert.equal(new URL(page.url()).pathname,'/learn');
      assert.equal(await page.title(),expectedHeads[1][1]);
      assert.equal(await page.locator('head meta[name="description"]').getAttribute('content'),expectedHeads[1][2]);
      check('file-discovered documentation pages navigate and support browser history without Wasm',name);
      await page.setViewportSize({width:320,height:844});assert(await page.evaluate(()=>document.documentElement.scrollWidth<=innerWidth+1));
      for(const url of ['/learn/routing','/learn/leptos']){
        await page.goto(origin+url);
        if(url==='/learn/routing'){
          assert.equal(await page.locator('pre #doc-route-page').textContent(),readFileSync(path.join(root,'website/snippets/RoutePage.gsx'),'utf8'));
          assert.equal(await page.locator('pre #doc-route-head').textContent(),readFileSync(path.join(root,'website/snippets/RouteHead.gsx'),'utf8'));
        }
        await page.locator('.nav-source').click();
        assert.equal(new URL(page.url()).pathname,'/source/page'+url);
        const entry=routeManifest.routes.find(r=>r.path===url);
        const sources=await page.locator('.source-input pre code').allTextContents();
        assert.deepEqual(sources,routeSourceBytes(root,entry));
      }
      check('Markdown/template source views preserve both authored inputs and the starter logo loads',name);

      for(const [route,file] of [['/source/site','website/routes/index.gsx'],['/source/components','website/components.gsx'],['/source/docs','docs/learn/index.md'],['/source/server','website/server.goose'],['/source/readme','README.md'],['/source/release-plan','docs/design/release-plan.md'],['/source/backlog','docs/design/burndown.md']]){
        await page.goto(origin+route);assert.equal(await page.locator('pre code').textContent(),readFileSync(path.join(root,file),'utf8'));
        if(file.endsWith('.gsx')||file.endsWith('.goose')||file==='README.md')assert(await page.locator('pre .syntax-keyword').count()>0);
      }
      check('highlighted GSX, Goose and Markdown source views preserve exact source text',name);
      await page.goto(origin+'/benchmarks/history');
      assert.equal(await page.title(),'Benchmark history / Gandr');
      assert.equal(await page.locator('.benchmark-table tbody tr').count(),benchmarkIndex.runs.reduce((sum,run)=>sum+run.results,0));
      assert(!requests.some(url=>url.endsWith('.wasm')));
      for(const width of [320,390,1440]){
        await page.setViewportSize({width,height:844});
        assert(await page.evaluate(()=>document.documentElement.scrollWidth<=innerWidth+1),`${name} benchmark width ${width}`);
      }
      // History grows with retained runs; viewport captures stay below browser image-size limits.
      await page.screenshot({path:path.join(root,`results/benchmarks-${name}-desktop.png`)});
      await page.setViewportSize({width:390,height:844});
      await page.screenshot({path:path.join(root,`results/benchmarks-${name}-mobile.png`)});
      check('benchmark history shows measured cases and remains readable on mobile without Wasm',name);
      await page.goto(origin+'/benchmarks');
      assert.equal(await page.title(),'Benchmarks / Gandr');
      assert.equal(await page.locator('.performance-matrix tbody tr').count(),9);
      const sizeCells=await page.locator('.wasm-size-matrix tbody tr').evaluateAll(rows=>rows.map(row=>[...row.querySelectorAll('td')].map(cell=>cell.textContent)));
      assert.deepEqual(sizeCells,sizeRows.map(([label,kind,wasmOnly])=>['goose','leptos'].map(name=>((sum(delivery[name],kind,wasmOnly)-(label.startsWith('Supporting')?sum(delivery[name],kind,true):0))/1024).toFixed(1))));

      for(let i=0;i<performance.matrix.length;i++){
        const row=page.locator('.performance-matrix tbody tr').nth(i);
        const values=performance.matrix[i].values;
        assert.deepEqual(await row.locator('td a').allTextContents(),values.map((v,j)=>{
          const rank=1+values.filter(other=>other.median<v.median).length;
          assert.equal(v.rank,rank);
          return v.median.toFixed(1);
        }));
      }
      for(const width of [320,390,768,1440]){
        await page.setViewportSize({width,height:1000});
        assert(await page.evaluate(()=>document.documentElement.scrollWidth<=innerWidth+1),`${name} performance width ${width}`);
      }
      await page.screenshot({path:path.join(root,`results/performance-${name}-desktop.png`),fullPage:true});
      await page.setViewportSize({width:390,height:844});
      await page.screenshot({path:path.join(root,`results/performance-${name}-mobile.png`),fullPage:true});
      assert(!requests.some(url=>url.endsWith('.wasm')));
      const noScript=await browser.newContext({javaScriptEnabled:false});
      const staticPerformance=await noScript.newPage();await staticPerformance.goto(origin+'/performance');
      assert.equal(await staticPerformance.locator('.performance-matrix tbody tr').count(),9);await noScript.close();
      check('performance matrix matches raw medians, fits small screens and works without JavaScript',name);
      for(const [route,heading] of [['/learn/leptos','Gandr and Leptos'],['/optimizations','Optimization roadmap']]){
        await page.goto(origin+route);assert.equal(await page.locator('h1').textContent(),heading);
        assert.equal(await page.locator('script[src*="_pages"]').count(),0);
        for(const width of [320,390,768,1440]){
          await page.setViewportSize({width,height:900});
          assert(await page.evaluate(()=>document.documentElement.scrollWidth<=innerWidth+1),`${name} ${route} width ${width}`);
        }
      }
      check('implementation tradeoffs and shared optimization roadmap render without client Wasm across phone and desktop widths',name);
      const releaseContext=await browser.newContext({javaScriptEnabled:false});
      const releasePage=await releaseContext.newPage();
      await releasePage.goto(origin+'/roadmap');
      assert.equal(await releasePage.locator('h1').textContent(),'Road to release');
      assert.deepEqual(await releasePage.locator('.release-item').evaluateAll(items=>items.map(item=>item.id)),releaseIds);
      assert.equal(await releasePage.locator('.preview-checklist > li').count(),6);
      for(const state of await releasePage.locator('.release-state').allTextContents())assert.match(state,/ (Open|Partial)$/);
      for(const width of [320,390,768,1440]){
        await releasePage.setViewportSize({width,height:900});
        assert(await releasePage.evaluate(()=>document.documentElement.scrollWidth<=innerWidth+1),`${name} release width ${width}`);
        assert.equal(await releasePage.locator('nav[aria-label="Main navigation"]').getByRole('link',{name:'Roadmap',exact:true}).isVisible(),true);
      }
      await releasePage.screenshot({path:path.join(root,`results/roadmap-${name}-desktop.png`)});
      await releasePage.setViewportSize({width:390,height:844});
      await releasePage.screenshot({path:path.join(root,`results/roadmap-${name}-mobile.png`)});
      await releasePage.getByRole('link',{name:'R03',exact:true}).click();
      assert.equal(new URL(releasePage.url()).hash,'#R03');
      await releaseContext.close();
      check('release checklist is linked, readable at phone and desktop widths and usable without JavaScript',name);
      await checkCapabilities({root,origin,browser,name,check});
      await checkExampleExplorer(browser,name,check,root,origin,examples);
      assert.deepEqual(errors,[]);check('source inspection and small-screen docs work without browser errors',name);
    }finally{await browser.close();}
  }
}finally{
  if(server.exitCode===null&&server.signalCode===null){
    const closed=new Promise(resolve=>server.once('exit',resolve));server.kill('SIGTERM');await closed;
  }
  if(server.exitCode!==0)throw Error(`Site test server exited ${server.exitCode ?? server.signalCode}: ${log}`);
}
const wasm=readFileSync(path.join(root,'build/public/pages',homeRoute.module+'.wasm'));
writeFileSync(path.join(root,'results/site-checks.json'),JSON.stringify({date:new Date().toISOString(),checks,engines,wasmBytes:wasm.length,gzipBytes:gzipSync(wasm).length},null,2)+'\n');
console.log(`${checks.length} site checks passed. Site Wasm: ${wasm.length} bytes (${gzipSync(wasm).length} gzip).`);

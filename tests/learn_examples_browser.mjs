#!/usr/bin/env node
/*
 * Browser proof for the generated Learn curriculum/project publication.
 * The caller owns an already-running site; this script never starts a listener.
 */
import assert from 'node:assert/strict';
import {createHash} from 'node:crypto';
import {existsSync, mkdirSync, readFileSync, readdirSync, writeFileSync} from 'node:fs';
import os from 'node:os';
import path from 'node:path';
import {chromium, firefox} from 'playwright';

const root=path.resolve(new URL('../',import.meta.url).pathname);
const origin=process.env.GANDR_LEARN_ORIGIN||'http://127.0.0.1:5590';
const out=path.resolve(process.env.GANDR_LEARN_BROWSER_OUT||'build/learn-projects/browser');
mkdirSync(out,{recursive:true});
function firstExisting(values){for(const value of values){const resolved=path.resolve(root,value);if(existsSync(resolved))return resolved;}throw new Error(`missing required generated input: ${values.join(', ')}`);}
const navPath=process.env.GANDR_LEARN_NAV?path.resolve(root,process.env.GANDR_LEARN_NAV):firstExisting(['build/learn-curriculum/learn-curriculum.json','build/dec25-release/learn-alignment/nav/learn-curriculum.json']);
const manifestPath=process.env.GANDR_LEARN_PROJECT_MANIFEST?path.resolve(root,process.env.GANDR_LEARN_PROJECT_MANIFEST):firstExisting(['build/learn-projects/manifest.json','build/learn-projects/assets.json']);
const nav=JSON.parse(readFileSync(navPath,'utf8'));
const manifest=JSON.parse(readFileSync(manifestPath,'utf8'));
const assetManifestPath=Array.isArray(manifest.assets)?manifestPath:path.join(path.dirname(manifestPath),'assets.json');
const assetManifest=Array.isArray(manifest.assets)?manifest:JSON.parse(readFileSync(assetManifestPath,'utf8'));
const lessons=nav.sections.flatMap(section=>section.groups.flatMap(group=>group.lessons));
const expectedLinks=lessons.map(lesson=>[lesson.url,lesson.title]);
const assets=assetManifest.assets||[];
const manifestLessons=assetManifest.lessons||[];
assert.equal(nav.version,1,'Learn curriculum schema version');
assert(lessons.length>0,'Learn curriculum is empty');
function executable(name,type){
  if(existsSync(type.executablePath()))return type.executablePath();
  const cache=path.join(os.homedir(),'.cache/ms-playwright');
  if(!existsSync(cache))throw new Error(`missing ${name} Playwright cache`);
  for(const entry of readdirSync(cache).filter(x=>x.startsWith(name==='chromium'?'chromium_headless_shell-':'firefox-')).sort().reverse()){
    const file=path.join(cache,entry,name==='chromium'?'chrome-headless-shell-linux64/chrome-headless-shell':'firefox/firefox');
    if(existsSync(file))return file;
  }
  throw new Error(`missing ${name} executable`);
}
function sidebarLinks(page){
  return page.locator('nav.docs-learn-links:not(.docs-reference-links) > *').evaluateAll(nodes=>{
    const result=[];
    const aggregate=node=>node.matches?.('.docs-example-links')||node.querySelector?.('.docs-example-links');
    for(const node of nodes){if(aggregate(node))continue;for(const link of node.querySelectorAll('a[href]'))result.push([link.getAttribute('href'),link.textContent.trim()]);}
    return result;
  });
}
async function checkSidebar(page){
  const response=await page.goto(origin+'/learn',{waitUntil:'domcontentloaded'}); assert.equal(response?.status(),200);
  assert.deepEqual(await sidebarLinks(page),expectedLinks,'rendered Learn sidebar differs from canonical hierarchy');
  const renderedHeadings=await page.locator('nav.docs-learn-links > details.docs-nav-group:not(.docs-example-links)').evaluateAll(groups=>groups.map(group=>{
    const title=group.querySelector(':scope > summary')?.textContent.trim();
    const content=group.querySelector(':scope > .docs-nav-content');
    const nested=content?[...content.children].filter(child=>child.matches('details.docs-nav-subgroup')).map(child=>child.querySelector(':scope > summary')?.textContent.trim()):[];
    return {title,groups:nested.length?nested:[title]};
  }));
  assert.deepEqual(renderedHeadings,nav.sections.map(section=>({title:section.title,groups:section.groups.map(group=>group.title)})),'rendered Learn section/subgroup order differs');
  return {lessons:expectedLinks.length,sections:nav.sections.length};
}
function expectedForLesson(url){
  const row=manifestLessons.find(item=>item.url===url);
  return row?.examples||[];
}
async function checkFooters(page){
  const sectionUrls=nav.sections.slice(0,3).map(section=>new Set(section.groups.flatMap(group=>group.lessons.map(lesson=>lesson.url))));
  const selected=[];
  for(const urls of sectionUrls){
    const item=manifestLessons.find(candidate=>urls.has(candidate.url)&&candidate.examples?.length);
    if(item)selected.push(item);
  }
  const first=manifestLessons.find(candidate=>candidate.url==='/learn/first-component'&&candidate.examples?.length);
  if(first&&!selected.includes(first))selected.push(first);
  const candidates=selected;
  const checked=[];
  for(const lesson of candidates){
    const response=await page.goto(origin+lesson.url,{waitUntil:'domcontentloaded'}); assert.equal(response?.status(),200,lesson.url);
    const links=await page.locator('.learn-local-examples li').evaluateAll(nodes=>nodes.map(node=>({url:node.querySelector('a').getAttribute('href'),text:node.textContent.trim()})));
    assert.deepEqual(links.map(link=>link.url),lesson.examples.map(example=>example.download),`${lesson.url}: footer download set`);
    for(const example of lesson.examples){
      const link=links.find(item=>item.url===example.download&&item.text.includes(example.title));
      assert(link,`${lesson.url}: footer title ${example.title}`);
      const label=example.executionClass==='gandr-project'?'runnable app':example.executionClass==='native-goose'?'native Goose program':'source bundle: requires its documented profile';
      assert(link.text.includes(label),`${lesson.url}: explicit execution label for ${example.title}`);
    }
    checked.push({url:lesson.url,downloads:links.map(link=>link.url)});
  }
  return {checked,manifestLessons:manifestLessons.length};
}
async function checkFirstCounter(page){
  const response=await page.goto(origin+'/learn/first-component',{waitUntil:'domcontentloaded'}); assert.equal(response?.status(),200);
  const article=page.locator('article.docs-content'); assert(await article.count());
  const sourceText=await article.textContent(); assert((sourceText||'').trim().length>0,'first-component article is empty');
  const player=page.locator('.docs-example-player[data-example-player="DocBlock_first_counterSource"]');
  assert.equal(await player.count(),1,'first-counter inline player missing');
  const preview=player.getByRole('button',{name:'Preview',exact:true}); assert.equal(await preview.count(),1,'first-counter Preview button missing');
  await preview.click();
  const frame=player.locator('.example-preview-panel iframe'); await frame.waitFor();
  const child=await frame.elementHandle(); assert(child); const content=await child.contentFrame(); assert(content);
  await content.getByRole('button',{name:'Clicked 0 times',exact:true}).waitFor();
  await content.getByRole('button',{name:'Clicked 0 times',exact:true}).click();
  await content.getByRole('button',{name:'Clicked 1 times',exact:true}).waitFor();
  await player.getByRole('button',{name:'Code',exact:true}).click();
  await player.getByRole('button',{name:'Preview',exact:true}).click();
  await content.getByRole('button',{name:'Clicked 1 times',exact:true}).waitFor();
  return {status:'passed',preview:true,clicks:1};
}
async function checkEveryLesson(page){
  const checked=[];
  for(const lesson of lessons){
    const response=await page.request.get(origin+lesson.url);assert.equal(response.status(),200,lesson.url);
    const html=await response.text();
    const links=await page.evaluate(markup=>{const doc=new DOMParser().parseFromString(markup,'text/html');return [...doc.querySelectorAll('.learn-local-examples a[href]')].map(node=>node.getAttribute('href'));},html);
    assert.deepEqual(links,expectedForLesson(lesson.url).map(example=>example.download),lesson.url+' full lesson/download association');
    checked.push(lesson.url);
  }
  return checked;
}
async function checkI18n(page){
  const response=await page.goto(origin+'/demos/i18n',{waitUntil:'domcontentloaded'});assert.equal(response?.status(),200);
  await page.getByText('Hello, Ada!',{exact:true}).waitFor();
  await page.getByText('2 messages',{exact:true}).waitFor();
  await page.waitForFunction(()=>globalThis.gooseSolid?.accepted===true);
  assert.equal(await page.evaluate(()=>globalThis.gooseSolid.metrics.textWrites.length),0,'isolated i18n SSR resume wrote text');
  await page.getByRole('button',{name:'Español',exact:true}).click();
  await page.getByText('¡Hola, Ada!',{exact:true}).waitFor();
  await page.getByText('2 mensajes',{exact:true}).waitFor();
  await page.getByRole('button',{name:'Fewer messages',exact:true}).click();
  await page.getByText('Exactamente un mensaje',{exact:true}).waitFor();
  const callbackPage=await page.goto(origin+'/demos/enum-callback',{waitUntil:'domcontentloaded'});assert.equal(callbackPage?.status(),200);
  await page.getByRole('button',{name:'Hello, Ada!',exact:true}).click();
  await page.getByRole('button',{name:'¡Hola, Ada!',exact:true}).waitFor();
  await page.getByRole('button',{name:'English',exact:true}).click();
  await page.getByRole('button',{name:'Hello, Ada!',exact:true}).waitFor();
  const recordPage=await page.goto(origin+'/demos/record-text-arguments',{waitUntil:'domcontentloaded'});assert.equal(recordPage?.status(),200);
  await page.getByText('3',{exact:true}).waitFor();
  await page.getByRole('button',{name:'Exact UTF-8',exact:true}).click();
  await page.getByText('7',{exact:true}).waitFor();
  await page.getByRole('button',{name:'Empty UTF-8',exact:true}).click();
  await page.getByText('1',{exact:true}).waitFor();
  const enumPage=await page.goto(origin+'/demos/enum-context',{waitUntil:'domcontentloaded'});assert.equal(enumPage?.status(),200);
  await page.getByText('Locale.en',{exact:true}).waitFor();
  await page.getByRole('button',{name:'Update',exact:true}).click();
  await page.getByText('Locale.es',{exact:true}).waitFor();
  return {i18n:'initial English, Spanish and plural update; zero SSR restore writes',enumCallback:'English/Spanish callback',recordTextArguments:'3/7/1 UTF-8 draft update',enumContext:'initial en, changed es'};
}
async function checkDownloads(page){
  const checks=[];
  for(const asset of assets){
    const response=await page.request.get(origin+asset.url); assert.equal(response.status(),200,asset.url);
    const body=await response.body();
    assert.equal(body.length,asset.bytes,`${asset.url}: byte length`);
    assert.equal(createHash('sha256').update(body).digest('hex'),asset.sha256,`${asset.url}: sha256`);
    checks.push({url:asset.url,bytes:body.length,sha256:asset.sha256});
  }
  const missing=await page.request.get(origin+'/downloads/learn/not-listed.zip'); assert.equal(missing.status(),404,'unknown download should 404');
  const traversal=await page.request.get(origin+'/downloads/learn/%2e%2e/not-listed.zip'); assert.equal(traversal.status(),404,'traversal download should 404');
  return {assets:checks,unknownStatus:missing.status(),traversalStatus:traversal.status()};
}
const report=[];
for(const [name,type] of [['chromium',chromium],['firefox',firefox]]){
  const browser=await type.launch({headless:true,executablePath:executable(name,type)});
  try{
    const page=await browser.newPage(); const errors=[],graphicsEnvironmentDiagnostics=[];
    page.on('pageerror',error=>errors.push(String(error)));
    page.on('console',message=>{if(message.type()!=='error')return;
      const text=message.text()+' '+(message.location().url||'');
      // This lane checks Learn/project behavior. The separate graphics suite
      // owns GPU rendering; retain Firefox's known unavailable-WebGL messages
      // explicitly, while keeping every other browser error fatal.
      if(name==='firefox'&&text.includes('/graphics/shared/vendor/three.module.js')&&/AllowWebgl2:false|Error creating WebGL context|WebGL context could not be created/.test(text))graphicsEnvironmentDiagnostics.push(text);
      else errors.push(text);
    });
    const sidebar=await checkSidebar(page); const footers=await checkFooters(page); const firstCounter=await checkFirstCounter(page); const allLessons=await checkEveryLesson(page); const coexistence=await checkI18n(page); const downloads=await checkDownloads(page);
    assert.deepEqual(errors,[],`${name}: browser errors`);
    report.push({engine:name,sidebar,footers,firstCounter,allLessons,coexistence,downloads,errors,graphicsEnvironmentDiagnostics,graphicsConformanceClaim:false});
  }finally{await browser.close();}
}
writeFileSync(path.join(out,'learn-browser-checks.json'),JSON.stringify({origin,navPath,manifestPath,report,listenersStarted:false},null,2)+'\n');
console.log(`PASS Learn browser curriculum, footer/download and first-counter checks: ${origin}`);

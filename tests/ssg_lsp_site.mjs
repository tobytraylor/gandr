// Focused publication against an existing server, never starts a listener.
import assert from 'node:assert/strict';
import {readFileSync,writeFileSync,existsSync,readdirSync,mkdirSync} from 'node:fs';
import path from 'node:path';import os from 'node:os';
import {chromium,firefox} from 'playwright';
import {testPort} from './ports.mjs';
const origin=process.env.GANDR_SITE_ORIGIN??'http://127.0.0.1:5575';testPort(new URL(origin).port,5575);const checks=[];
const config=readFileSync('examples/routing/prerender/build.goose','utf8');
const examples=['Invalid.gsx','Correct.gsx'].map(file=>readFileSync('examples/tooling/lsp/'+file,'utf8'));
function executable(name,type){if(existsSync(type.executablePath()))return type.executablePath();const cache=path.join(os.homedir(),'.cache/ms-playwright');for(const entry of readdirSync(cache).filter(x=>x.startsWith(name==='chromium'?'chromium_headless_shell-':'firefox-')).sort().reverse()){const file=path.join(cache,entry,name==='chromium'?'chrome-headless-shell-linux64/chrome-headless-shell':'firefox/firefox');if(existsSync(file))return file;}throw Error('Missing browser '+name);}
for(const[name,type]of[['chromium',chromium],['firefox',firefox]]){
 const browser=await type.launch({headless:true,executablePath:executable(name,type)});
 try{
  const page=await browser.newPage();const errors=[];page.on('pageerror',error=>errors.push(String(error)));
  async function visit(url){const response=await page.goto(origin+url);assert.equal(response.status(),200,url);}
  await visit('/learn/building/rendering');assert((await page.locator('article pre code').allTextContents()).includes(config));const rendering=await page.locator('article').textContent();assert(rendering.includes('hosting.json')&&rendering.includes('Other')&&rendering.includes('server'));
  await visit('/learn/examples/prerender');assert((await page.locator('article pre code').allTextContents()).includes(config));assert.equal(await page.getByRole('button',{name:'Preview',exact:true}).count(),0);checks.push({engine:name,check:'actual Goose prerender configuration and mixed-host documentation',status:'passed'});
  await visit('/reference/editor');const codes=await page.locator('article pre code').allTextContents();for(const expected of examples)assert(codes.includes(expected));assert((await page.locator('article').textContent()).includes('gandr lsp'));
  const player=page.locator('[data-example-player="ExampleLanguageServerSource"]');await page.waitForFunction(()=>globalThis.gooseSolid?.accepted);await player.getByRole('button',{name:'Correct.gsx',exact:true}).click();assert.equal(await player.getByRole('button',{name:'Correct.gsx',exact:true}).getAttribute('aria-pressed'),'true');assert.equal(await player.getByRole('button',{name:'Preview',exact:true}).count(),0);checks.push({engine:name,check:'checked diagnostic/repair files and working code-only source selection',status:'passed'});
  await visit('/features');const features=await page.locator('main').textContent();assert(features.includes('Compiler-owned diagnostics')&&features.includes('Per-route prerendering'));
  await visit('/roadmap');const pending=await page.locator('main').textContent();assert(pending.includes('B100')&&pending.includes('B312'));assert(!pending.includes('B313')&&!pending.includes('B314'));
  assert.equal((await page.request.get(origin+'/roadmap/implemented')).status(),404);assert.equal((await page.request.get(origin+'/source/backlog')).status(),404);checks.push({engine:name,check:'completed backlog archive is private',status:'passed'});
  await visit('/source/page/reference/editor');const sources=await page.locator('.source-input pre code').allTextContents();assert(sources.includes(readFileSync('docs/reference/editor.md','utf8')));assert(sources.includes(readFileSync('website/layouts/documentation.gsx','utf8')));assert.deepEqual(errors,[]);checks.push({engine:name,check:'exact standalone Markdown and layout Source with no page errors',status:'passed'});
 }finally{await browser.close();}
}
mkdirSync('build/ssg-lsp',{recursive:true});writeFileSync('build/ssg-lsp/site-report.json',JSON.stringify({origin,checks,fullSuiteRun:false,listenerStarted:false},null,2)+'\n');console.log(checks.length+' SSG/LSP site publication checks passed');

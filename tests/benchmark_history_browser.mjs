// Focused B075 publication checks.  The parent native build must be current.
import assert from 'node:assert/strict';
import {spawn} from 'node:child_process';
import {readFileSync,writeFileSync,existsSync,readdirSync} from 'node:fs';
import path from 'node:path';
import os from 'node:os';
import {chromium,firefox} from 'playwright';
import {ports} from './ports.mjs';

const root=path.resolve(new URL('..',import.meta.url).pathname);
const origin=process.env.GANDR_HISTORY_ORIGIN||`http://127.0.0.1:${ports.site}`;
const manifest=JSON.parse(readFileSync(path.join(root,'build/benchmark-site/history-compiled/manifest.json'),'utf8'));
const ids=manifest.pages.flatMap(p=>p.runs); assert.equal(new Set(ids).size,ids.length);
const checks=[];
function executable(name,type){
  if(existsSync(type.executablePath()))return type.executablePath();
  const cache=path.join(os.homedir(),'.cache/ms-playwright');
  const prefix=name==='chromium'?'chromium_headless_shell-':'firefox-';
  const dir=readdirSync(cache).filter(x=>x.startsWith(prefix)).sort((a,b)=>b.localeCompare(a,undefined,{numeric:true}))[0];
  return path.join(cache,dir,name==='chromium'?'chrome-headless-shell-linux64/chrome-headless-shell':'firefox/firefox');
}
const external=Boolean(process.env.GANDR_HISTORY_ORIGIN);
const server=external?null:spawn(path.join(root,'build/reactor'),[String(ports.site)],{cwd:root,stdio:'ignore'});
try {
  let ready=false; for(let i=0;i<120;i++){try{ready=(await fetch(origin+'/health')).ok;}catch{} if(ready)break; await new Promise(r=>setTimeout(r,50));}
  assert(ready,'reactor did not become ready');
  for(const [name,type] of [['chromium',chromium],['firefox',firefox]]){
    const browser=await type.launch({headless:true,executablePath:executable(name,type)});
    try { const page=await browser.newPage(); const seen=[];
      for(const p of manifest.pages){
        const response=await page.goto(origin+p.path); assert.equal(response.status(),200);
        assert.match(await page.title(),/Benchmark history/);
        const blocks=await page.locator('section.benchmark-run').count(); assert(blocks<=8);
        assert.deepEqual(await page.locator('section.benchmark-run').evaluateAll(es=>es.map(e=>e.id.slice(4))),p.runs);
        seen.push(...await page.locator('section.benchmark-run').evaluateAll(es=>es.map(e=>e.id.slice(4))));
        assert.equal(await page.locator(`a[href="${p.path}"]`).count(),1);
        const sourceHref=await page.locator('a.nav-source').getAttribute('href'); assert.equal(sourceHref,`/source/benchmark-history/${p.number}`);
        const raw=await page.locator('a[href^="/benchmarks/data/"]').first().getAttribute('href'); assert.equal((await fetch(origin+raw)).status,200);
        await page.goto(origin+sourceHref);
        const generatedText=readFileSync(path.join(root,`build/benchmark-site/history/page-${p.number}.gsx`),'utf8');
        assert((await page.locator('pre code').allTextContents()).includes(generatedText));
      }
      assert.deepEqual(seen,ids);
      await page.goto(origin+'/source/benchmark-history/template');
      const authoredText=readFileSync(path.join(root,'website/routes/benchmarks/history.gsx'),'utf8');
      assert((await page.locator('pre code').allTextContents()).includes(authoredText));
      assert.equal((await fetch(origin+'/benchmarks/history/page/999')).status,404);
      checks.push({engine:name,pages:manifest.pages.length,runs:seen.length});
    } finally { await browser.close(); }
  }
} finally { if(server) server.kill('SIGTERM'); }
writeFileSync(path.join(root,'build/benchmark-site/history-browser-checks.json'),JSON.stringify({fullSuiteRun:false,checks},null,2)+'\n');
console.log('B075 benchmark history browser checks passed');

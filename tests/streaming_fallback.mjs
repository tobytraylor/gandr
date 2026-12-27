// Generic HTML placement: remove the initial fallback once, then append packets.
import assert from 'node:assert/strict';
import {readFileSync,mkdirSync,writeFileSync} from 'node:fs';
import {chromium,firefox} from 'playwright';
const checks=[];
for(const[name,engine]of[['chromium',chromium],['firefox',firefox]]){
 const browser=await engine.launch({headless:true});
 try{
  const page=await browser.newPage();const errors=[];page.on('pageerror',e=>errors.push(e.message));
  await page.setContent('<main><p>Before</p><template data-region-fallback="12-3-1"></template><p>Loading</p><template data-region="12-3-1"></template><p>After</p></main>');
  await page.addScriptTag({content:readFileSync('packages/browser/streaming.js','utf8')});
  const append=html=>page.evaluate(html=>{
   const packet=document.createElement('template');packet.dataset.gandrPatch='12-3-1';packet.innerHTML=html;
   const script=document.createElement('script');document.body.append(packet,script);GandrStream.patch(script);
  },html);
  await append('<p>First result</p>');
  assert.deepEqual(await page.locator('main p').allTextContents(),['Before','First result','After']);
  assert.equal(await page.locator('template[data-region-fallback]').count(),0);
  checks.push(name+': first result replaces the fallback and preserves surrounding output');
  await append('<p>Second result</p>');
  assert.deepEqual(await page.locator('main p').allTextContents(),['Before','First result','Second result','After']);
  checks.push(name+': later packets retain and append to the result');
  await page.evaluate(()=>{const script=document.createElement('script');document.body.append(script);GandrStream.finish(script,'12-3-1',2);});
  assert.equal(await page.locator('template').count(),0);assert.deepEqual(errors,[]);
  checks.push(name+': final completion removes the placement anchor');
 }finally{await browser.close();}
}
mkdirSync('build/async-core-batch/streaming',{recursive:true});
writeFileSync('build/async-core-batch/streaming/fallback-placement.json',JSON.stringify({checks,fullSuiteRun:false,benchmarksRun:false},null,2)+'\n');
console.log('PASS fallback placement: '+checks.length+' browser checks');

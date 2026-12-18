// Generated Loading boundary -> native HTTP chunks -> generic browser placement.
import assert from 'node:assert/strict';
import {spawn,execFileSync} from 'node:child_process';
import {readFileSync,writeFileSync,mkdirSync} from 'node:fs';
import http from 'node:http';
import {chromium,firefox} from 'playwright';
if(!process.argv.includes('--no-build'))execFileSync('python3',['scripts/build-stream-loading-http.py'],{stdio:'inherit'});
const port=JSON.parse(readFileSync('config/ports.json')).tests.regions,origin=`http://127.0.0.1:${port}`;
const child=spawn('build/async-core-batch/loading/http-server',[String(port)],{stdio:['ignore','pipe','pipe']});
let log='';child.stdout.on('data',b=>log+=b);child.stderr.on('data',b=>log+=b);
const exited=new Promise(resolve=>child.once('exit',(code,signal)=>resolve({code,signal})));
const pause=ms=>new Promise(r=>setTimeout(r,ms)),checks=[];
try{
 let ready=false;for(let i=0;i<100;i++){if(child.exitCode!==null)throw Error(log);try{if((await fetch(origin+'/stats')).ok){ready=true;break;}}catch{}await pause(20);}assert(ready,log);
 let observed;
 const html=await new Promise((resolve,reject)=>{
  const request=http.get(origin+'/demos/loading-streaming',response=>{
   assert.equal(response.statusCode,200);assert.equal(response.headers['transfer-encoding'],'chunked');response.setEncoding('utf8');let all='';
   response.on('data',bytes=>{all+=bytes;if(!observed&&all.includes('Loading…')){assert(!all.includes('id="solid-state"'));observed=fetch(origin+'/stats').then(r=>r.json()).then(s=>assert(s.active_ops>0));}});
   response.on('end',async()=>{try{assert(observed,'fallback arrived before completion');await observed;resolve(all);}catch(e){reject(e);}});response.on('error',error=>{mkdirSync('build/async-core-batch/loading',{recursive:true});writeFileSync('build/async-core-batch/loading/partial-http.html',all);reject(Error(error.message+'; partial tail: '+all.slice(-400)));});
  });request.on('error',reject);
 });
 assert(html.includes('data-region-fallback="'));assert(html.includes('data-gandr-patch="'));assert(html.includes('id="solid-state"'));
 checks.push('native fallback bytes arrive while child requests are pending; final patches and ready image follow');
 for(const[name,engine]of[['chromium',chromium],['firefox',firefox]]){
  const browser=await engine.launch({headless:true});
  try{
   const page=await browser.newPage(),errors=[],refetch=[];page.on('pageerror',e=>errors.push(e.message));page.on('request',r=>{if(r.url().includes('/compiled-async/input/'))refetch.push(r.url());});
   await page.goto(origin+'/demos/loading-streaming',{waitUntil:'commit'});
   await page.getByText('Loading…',{exact:true}).waitFor();
   await page.waitForFunction(()=>globalThis.gooseSolid?.accepted);
   assert.deepEqual(await page.locator('#solid-view p').allTextContents(),['14']);
   assert.equal(await page.locator('template[data-region-fallback],template[data-region],template[data-gandr-patch]').count(),0);
   assert.deepEqual(refetch,[]);assert.deepEqual(errors,[]);assert.equal(await page.evaluate(()=>gooseSolid.metrics.copies),1);
   checks.push(name+': fallback replaced by child content; completed state activates once without refetch');
  }finally{await browser.close();}
 }
}finally{child.kill('SIGTERM');const end=await exited;assert.equal(end.code,0,log);}
mkdirSync('build/async-core-batch/loading',{recursive:true});
writeFileSync('build/async-core-batch/loading/http-checks.json',JSON.stringify({checks,fullSuiteRun:false,benchmarksRun:false},null,2)+'\n');
console.log('PASS streaming Loading: '+checks.length+' HTTP/browser checks');

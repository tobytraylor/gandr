import assert from 'node:assert/strict';
import {mkdirSync,writeFileSync} from 'node:fs';
import {createRoutePreloader} from '../packages/browser/route-preload.js';
const origin='https://example.test', paths=Array.from({length:12},(_,i)=>'/_pages/page_'+i.toString(16).padStart(64,'0')+'.wasm');
const plan={version:1,enabled:true,routes:paths.map((asset,i)=>({path:'/page-'+i,assets:[asset]}))};
const sleep=ms=>new Promise(resolve=>setTimeout(resolve,ms)),checks=[];
let calls=[],time=0,active=0,peak=0,fail=false;
const request=async(input,options={})=>{
 const url=new URL(input,origin);calls.push({path:url.pathname,options});
 if(url.pathname==='/_gandr/route-assets.json')return new Response(JSON.stringify(plan),{headers:{'Content-Type':'application/json'}});
 active++;peak=Math.max(peak,active);try{await sleep(15);if(fail)throw Error('controlled failure');if(options.signal?.aborted)throw Error('aborted');return new Response(new Uint8Array([0,97,115,109,1,0,0,0]),{headers:{'Content-Type':'application/wasm'}});}finally{active--;}
};
let api=createRoutePreloader({origin,fetch:request,now:()=>time});
assert.equal(await api.warm('https://elsewhere.test/page-0'),false);assert.equal(calls.length,0);
assert.equal(await api.warm(origin+'/unknown'),false);assert.equal(calls.filter(x=>x.path.startsWith('/_pages/')).length,0);
checks.push('Only build-allowlisted same-origin asset destinations are eligible; no destination HTML/data request');
const first=api.warm(origin+'/page-0?filter=one');await sleep(3);
const response=await api.fetchAsset(paths[0]);assert.equal(await first,true);assert.deepEqual([...new Uint8Array(await response.arrayBuffer())],[0,97,115,109,1,0,0,0]);
assert.equal(calls.filter(x=>x.path===paths[0]).length,1);assert.equal(api.snapshot().hits,1);
await api.warm(origin+'/page-0?filter=two');assert.equal(calls.filter(x=>x.path===paths[0]).length,1);
checks.push('Demand fetch joins pending static asset and repeated destinations reuse bytes independently of query data');
time=30_001;await api.fetchAsset(paths[0]);assert.equal(calls.filter(x=>x.path===paths[0]).length,2);api.dispose();
checks.push('Expired speculative bytes fall back to ordinary demand fetch');
calls=[];peak=0;api=createRoutePreloader({origin,fetch:request});
const outcomes=await Promise.all(paths.map((_,i)=>api.warm(origin+'/page-'+i)));assert.equal(outcomes.filter(Boolean).length,8);assert(peak<=2);assert(api.snapshot().cached<=8);assert(api.snapshot().bytes<=4*1024*1024);api.dispose();
checks.push('Speculation admits at most eight assets and runs at most two requests concurrently');
fail=true;api=createRoutePreloader({origin,fetch:request});assert.equal(await api.warm(origin+'/page-0'),false);fail=false;assert.equal((await api.fetchAsset(paths[0])).status,200);api.dispose();
checks.push('A failed prefetch does not poison ordinary navigation fetch');
mkdirSync('build/route-preload-review',{recursive:true});writeFileSync('build/route-preload-review/transport-checks.json',JSON.stringify({checks,fullSuiteRun:false},null,2)+'\n');console.log(checks.length,'route preloading transport checks passed');

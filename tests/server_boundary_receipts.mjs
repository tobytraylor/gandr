// Negative publication checks use copies only; canonical sources/artifacts stay untouched.
import assert from 'node:assert/strict';
import {readFileSync,writeFileSync,mkdirSync} from 'node:fs';
import {spawnSync} from 'node:child_process';
import {createHash} from 'node:crypto';
import {fileURLToPath} from 'node:url';
const profiles=['server-loading','server-errored','server-reveal','dashboard','owned-text','text-inputs','nested-errored'];
const root=fileURLToPath(new URL('../',import.meta.url));
const out=root+'/build/server-boundary-receipts';mkdirSync(out,{recursive:true});const cases=[];
const hash=bytes=>createHash('sha256').update(bytes).digest('hex');
for(const slug of profiles){
 const original=JSON.parse(readFileSync(root+'/build/example-verification/'+slug+'.json'));
 const check=(label,mutate,valid=false)=>{const receipt=structuredClone(original);mutate(receipt.examples[0]);const file=out+'/'+slug+'-'+label+'.json';writeFileSync(file,JSON.stringify(receipt));const result=spawnSync(root+'/scripts/gexample-verify',[file],{cwd:root,encoding:'utf8'});assert.equal(result.status===0,valid,label+': '+result.stdout+result.stderr);if(!valid)assert(result.stderr.trim().length>0);cases.push(slug+':'+label);};
 check('valid',()=>{},true);
 check('source-hash',e=>e.source.sha256='0'.repeat(64));
 check('artifact-hash',e=>e.artifacts[0].sha256='0'.repeat(64));
 if(slug.startsWith('server-')||slug==='dashboard')check('missing-browser-model',e=>e.artifacts=e.artifacts.filter(a=>!a.path.endsWith('_browser.goose')));
 if(slug.startsWith('server-')||slug==='dashboard')check('missing-rpc-registry',e=>e.artifacts=e.artifacts.filter(a=>!a.path.endsWith('server-functions.json')));
 check('missing-wasm',e=>e.artifacts=e.artifacts.filter(a=>!a.path.endsWith('.wasm')));
 check('missing-required-test',e=>e.requiredTests.pop());
 check('missing-observation',e=>e.tests.pop());
 check('failed-observation',e=>e.tests[0].status='failed');
 check('wrong-target',e=>e.tests[0].target='other');
 check('unknown-profile',e=>e.id='not-a-profile');
 check('stale-plan-hash',e=>e.sourcePlan.sha256='0'.repeat(64));
 check('altered-plan',e=>{const plan=JSON.parse(readFileSync(root+'/'+e.sourcePlan.path));plan.namespace='wrong_namespace';const bytes=JSON.stringify(plan);const path='build/server-boundary-receipts/'+slug+'-altered-plan.json';writeFileSync(root+'/'+path,bytes);e.sourcePlan={path,sha256:hash(bytes)};});
}
writeFileSync(out+'/checks.json',JSON.stringify({status:'passed',cases,fullSuiteRun:false},null,2)+'\n');console.log(cases.length+' boundary receipt checks passed');

import assert from 'node:assert/strict';
import {readFileSync,writeFileSync} from 'node:fs';
import {createGooseImports} from '../packages/browser/vendor/runtime.js';
import {createMemoryAccess} from '../packages/browser/vendor/memory.js';
import {createSolid} from '../packages/browser/solid-bridge.js';

const dir=new URL('../build/loading/',import.meta.url),checks=[],nativeCases=[];
for(const folder of [dir,...['loading_edge','loading_legacy_single','loading_legacy_multi','loading_legacy_static'].map(name=>new URL('../'+name+'/',dir))]){
  const memory={memory:null,memory64:false,reserve:null};let output='';
  const goose=createGooseImports(createMemoryAccess(memory),{
    writeStdout:bytes=>output+=new TextDecoder().decode(bytes),
    writeStderr:bytes=>{throw Error(new TextDecoder().decode(bytes));},
  });
  const instance=new WebAssembly.Instance(new WebAssembly.Module(readFileSync(new URL('conformance.wasm',folder))),{
    goose,env:{gs_os_arg_count:()=>0n,gs_os_arg:()=>{throw Error('unexpected argument');},gs_os_write_file:()=>{throw Error('unexpected file write');}},
  });
  memory.memory=instance.exports.memory;memory.reserve=instance.exports['goose.reserve'];instance.exports._start();
  assert.equal(output,readFileSync(new URL('native-output.txt',folder),'utf8'));nativeCases.push(...output.trim().split('\n'));
  checks.push(`${folder.pathname.split('/').filter(Boolean).at(-1)} native/Wasm lifecycle outcomes match`);
}
for(const[file,accepted,shown,wasm]of[['state.bin',true,0n,'../public/loading-boundaries.wasm'],['state-open.bin',true,1n,'../public/loading-boundaries.wasm'],['pending.bin',false,0n,'../public/loading-boundaries.wasm'],['../loading_legacy_static/state.bin',true,3n,'../loading_legacy_static/client.wasm']]){
  const targets=new Map();
  const dom={querySelector(key){if(!targets.has(key))targets.set(key,{textContent:'',setAttribute(){},removeAttribute(){},remove(){}});return targets.get(key);}};
  let requests=0;const effects=[];
  const app=await createSolid(new WebAssembly.Module(readFileSync(new URL(wasm,dir))),readFileSync(new URL(file,dir)),{
    document:dom,fetch:()=>{requests++;throw Error('resume must not start network work');},writeStdout:bytes=>effects.push(new TextDecoder().decode(bytes)),
  });
  assert.equal(app.accepted,accepted);if(accepted)assert.equal(app.exports.read(0),shown);
  assert.equal(requests,0);assert.equal(app.metrics.textWrites.length,0);assert.equal(app.metrics.branchWrites.length,0);assert.equal(app.tasks.trace.length,0);
  if(!accepted)assert.equal(effects.length,0);
  app.dispose();checks.push(`${file}: ${accepted?'completed state resumes without refetch or DOM writes':'pending state rejects without work/effects'}`);
}
writeFileSync(new URL('focused-checks.json',dir),JSON.stringify({date:new Date().toISOString(),source:'examples/async/Loading.gsx',checks,nativeCases,fullSuiteRun:false},null,2)+'\n');
console.log(`${checks.length} Loading Wasm/resumption checks passed (${nativeCases.length} lifecycle cases)`);

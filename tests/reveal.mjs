import assert from 'node:assert/strict';
import {readFileSync,writeFileSync} from 'node:fs';
import {createGooseImports} from '../packages/browser/vendor/runtime.js';
import {createMemoryAccess} from '../packages/browser/vendor/memory.js';
import {createSolid} from '../packages/browser/solid-bridge.js';
const root=new URL('../',import.meta.url),checks=[],nativeCases=[];
const profiles=['reveal-policies/sequential','reveal-policies/together','reveal-policies/natural','reveal-policies/expanded','reveal-policies/minimal','reveal-policies/synchronous'];
for(const name of profiles){
  const dir=new URL('build/'+name+'/',root),memory={memory:null,memory64:false,reserve:null};let output='';
  const goose=createGooseImports(createMemoryAccess(memory),{writeStdout:bytes=>output+=new TextDecoder().decode(bytes),writeStderr:bytes=>{throw Error(new TextDecoder().decode(bytes));}});
  const wasm=new WebAssembly.Instance(new WebAssembly.Module(readFileSync(new URL('conformance.wasm',dir))),{goose,env:{gs_os_arg_count:()=>0n,gs_os_arg:()=>{throw Error('unexpected argument');},gs_os_write_file:()=>{throw Error('unexpected write');}}});
  memory.memory=wasm.exports.memory;memory.reserve=wasm.exports['goose.reserve'];wasm.exports._start();
  assert.equal(output,readFileSync(new URL('native-output.txt',dir),'utf8'),name);nativeCases.push(...output.trim().split('\n'));checks.push(name+': native/Wasm lifecycle outcomes match');
  if(name.endsWith('/minimal')||name.endsWith('/synchronous'))continue;
  const client=new WebAssembly.Module(readFileSync(new URL('client.wasm',dir)));
  for(const[file,accepted,open]of [['pending.bin',false,0n],['closed.bin',true,0n],['open.bin',true,1n]]){
    let requests=0;const effects=[];const dom={querySelector(){return {textContent:'',setAttribute(){},removeAttribute(){},remove(){}};}};
    const app=await createSolid(client,readFileSync(new URL(file,dir)),{document:dom,fetch:()=>{requests++;throw Error('resume must not dispatch work');},writeStdout:bytes=>effects.push(new TextDecoder().decode(bytes))});
    assert.equal(app.accepted,accepted,name+':'+file);assert.equal(requests,0);assert.equal(app.tasks.trace.length,0);assert.equal(app.metrics.textWrites.length,0);assert.equal(app.metrics.branchWrites.length,0);
    if(accepted)assert.equal(app.exports.read(0),open);else assert.equal(effects.length,0);
    app.dispose();checks.push(name+':'+file+' '+(accepted?'completed image resumes without refetch or DOM rewriting':'pending image rejects without work or effects'));
  }
}
const wrongClient=new WebAssembly.Module(readFileSync(new URL('build/reveal-policies/together/client.wasm',root)));
const mismatch=await createSolid(wrongClient,readFileSync(new URL('build/reveal-policies/sequential/open.bin',root)),{document:{querySelector(){return null;}},fetch:()=>{throw Error('mismatched policy must not fetch');}});
assert.equal(mismatch.accepted,false);assert.equal(mismatch.tasks.trace.length,0);mismatch.dispose();checks.push('mismatched policy schema rejects before activation');
writeFileSync(new URL('build/reveal/focused-checks.json',root),JSON.stringify({checks,nativeCases,fullSuiteRun:false},null,2)+'\n');
console.log(`${checks.length} Reveal Wasm/resumption checks passed (${nativeCases.length} lifecycle cases)`);

import assert from 'node:assert/strict';
import {readFileSync,writeFileSync} from 'node:fs';
import {createGooseImports} from '../packages/browser/vendor/runtime.js';
import {createMemoryAccess} from '../packages/browser/vendor/memory.js';
import {createSolid} from '../packages/browser/solid-bridge.js';
const root=new URL('../',import.meta.url),report=JSON.parse(readFileSync(new URL('build/nested-reveal/policy-checks.json',root))),checks=[];
for(const {name,cases}of report.profiles){
 const dir=new URL('build/nested-reveal-policies/'+name+'/',root),memory={memory:null,memory64:false,reserve:null};let output='';
 const goose=createGooseImports(createMemoryAccess(memory),{writeStdout:b=>output+=new TextDecoder().decode(b),writeStderr:b=>{throw Error(new TextDecoder().decode(b));}});
 const wasm=new WebAssembly.Instance(new WebAssembly.Module(readFileSync(new URL('conformance.wasm',dir))),{goose,env:{gs_os_arg_count:()=>0n,gs_os_arg:()=>{throw Error('unexpected argument');},gs_os_write_file:()=>{throw Error('unexpected write');}}});
 memory.memory=wasm.exports.memory;memory.reserve=wasm.exports['goose.reserve'];wasm.exports._start();assert.equal(output,readFileSync(new URL('native-output.txt',dir),'utf8'));assert.equal(output.trim().split('\n').length,cases);checks.push(name+': native/Wasm lifecycle parity');
 if(['deep','sever'].includes(name))continue;
 const client=new WebAssembly.Module(readFileSync(new URL('client.wasm',dir)));
 for(const [file,accepted]of [['ready.bin',true],['pending.bin',false]]){
  const effects=[];const app=await createSolid(client,readFileSync(new URL(file,dir)),{document:{querySelector(){return {textContent:'',setAttribute(){},removeAttribute(){},remove(){}};}},fetch:()=>{throw Error('resume must not fetch');},writeStdout:b=>effects.push(new TextDecoder().decode(b))});
  assert.equal(app.accepted,accepted,name+':'+file);assert.equal(app.tasks.trace.length,0);assert.equal(app.metrics.branchWrites.length,0);if(!accepted)assert.equal(effects.length,0);app.dispose();checks.push(name+':'+file+' completed-only resumption');
 }
}
const wrong=new WebAssembly.Module(readFileSync(new URL('build/nested-reveal-policies/together-natural/client.wasm',root)));
const app=await createSolid(wrong,readFileSync(new URL('build/nested-reveal-policies/sequential-natural/ready.bin',root)),{document:{querySelector(){return null;}},fetch:()=>{throw Error('mismatched schema must not fetch');}});assert.equal(app.accepted,false);assert.equal(app.tasks.trace.length,0);app.dispose();checks.push('mismatched nested policy schema rejects');
writeFileSync(new URL('build/nested-reveal/wasm-checks.json',root),JSON.stringify({checks,lifecycleCases:report.profiles.reduce((n,p)=>n+p.cases,0),fullSuiteRun:false},null,2)+'\n');console.log(checks.length,'nested Reveal Wasm/resumption checks passed');

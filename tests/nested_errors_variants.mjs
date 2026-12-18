import assert from 'node:assert/strict';
import {readFileSync,writeFileSync} from 'node:fs';
import {createGooseImports} from '../packages/browser/vendor/runtime.js';
import {createMemoryAccess} from '../packages/browser/vendor/memory.js';
import {createSolid} from '../packages/browser/solid-bridge.js';
export async function verifyNestedErrorVariants(){
 const report=JSON.parse(readFileSync('build/nested-error-variants/checks.json')),checks=[];
 for(const profile of report.profiles){
  const dir='build/nested-error-variants/'+profile.name,state={memory:null,memory64:false,reserve:null};let output='';
  const goose=createGooseImports(createMemoryAccess(state),{writeStdout:b=>output+=new TextDecoder().decode(b),writeStderr:b=>{throw Error(new TextDecoder().decode(b));}});
  const wasm=new WebAssembly.Instance(new WebAssembly.Module(readFileSync(dir+'/probe.wasm')),{goose,env:{gs_os_arg_count:()=>0n,gs_os_arg:()=>{},gs_os_write_file:()=>{throw Error('unexpected write');}}});state.memory=wasm.exports.memory;state.reserve=wasm.exports['goose.reserve'];wasm.exports._start();assert.equal(output,readFileSync(dir+'/native-output.txt','utf8'));
  for(const [name,accepted]of[['ready',true],['error',true],['pending',false]]){
   let effects='';const app=await createSolid(new WebAssembly.Module(readFileSync(dir+'/client.wasm')),readFileSync(dir+'/'+name+'.bin'),{document:{querySelector(){return{textContent:'',setAttribute(){},removeAttribute(){},remove(){}}}},fetch(){throw Error('resume must not refetch');},writeStdout:b=>effects+=new TextDecoder().decode(b)});
   assert.equal(app.accepted,accepted,profile.name+':'+name);assert.equal(app.tasks.trace.length,0);assert.equal(app.metrics.branchWrites.length,0);
   const expected=accepted?Array.from({length:profile.count},(_,i)=>i).filter(i=>name!=='error'||!profile.failedSlots.includes(i)).map(i=>String(14+i*80)+'\n').join(''):'';
   assert.equal(effects,expected,profile.name+':'+name+' visible effects');app.dispose();checks.push(profile.name+':'+name);
  }
 }
 const result={checks,count:checks.length,lifecycleCases:report.profiles.reduce((n,p)=>n+p.cases,0),fullSuiteRun:false};writeFileSync('build/nested-error-variants/wasm-checks.json',JSON.stringify(result,null,2)+'\n');return result;
}
if(process.argv[1]===new URL(import.meta.url).pathname)console.log((await verifyNestedErrorVariants()).count,'nested-error variant image/effect checks passed');

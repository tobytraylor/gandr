import assert from 'node:assert/strict';
import {readFileSync,writeFileSync} from 'node:fs';
import {fileURLToPath} from 'node:url';
import {createGooseImports} from '../packages/browser/vendor/runtime.js';
import {createMemoryAccess} from '../packages/browser/vendor/memory.js';
import {createSolid} from '../packages/browser/solid-bridge.js';
import {verifyNestedErrorVariants} from './nested_errors_variants.mjs';
const root=fileURLToPath(new URL('../',import.meta.url));
export async function verifyNestedErrors(){
 const dir=root+'build/nested-errors',state={memory:null,memory64:false,reserve:null};let output='';
 const goose=createGooseImports(createMemoryAccess(state),{writeStdout:b=>output+=new TextDecoder().decode(b),writeStderr:b=>{throw Error(new TextDecoder().decode(b));}});
 const instance=new WebAssembly.Instance(new WebAssembly.Module(readFileSync(dir+'/conformance.wasm')),{goose,env:{gs_os_arg_count:()=>0n,gs_os_arg:()=>{},gs_os_write_file:()=>{throw Error('unexpected filesystem write');}}});state.memory=instance.exports.memory;state.reserve=instance.exports['goose.reserve'];instance.exports._start();assert.equal(output,readFileSync(dir+'/native-output.txt','utf8'));
 const module=new WebAssembly.Module(readFileSync(root+'build/public/nested-errored.wasm'));
 const checks=['native-wasm-nested-errors'];
 const rejected=['error-mask','epoch','inactive-info','ready-mask','unhandled-sibling','loading-mask','schema','negative-code','private-category','message-length','message-utf8','message-tail'];
 const images=[['ready',true],['error',true],['parent-error',true],['pending',false],...rejected.map(name=>['bad-'+name,false])];
 for(const [name,valid]of images){
  const app=await createSolid(module,readFileSync(dir+'/'+name+'.bin'),{document:{querySelector(){return{textContent:'',setAttribute(){},removeAttribute(){},remove(){}}}},fetch(){throw Error('resumption must not fetch');},writeStdout:()=>{}});assert.equal(app.accepted,valid,name);assert.equal(app.tasks.trace.length,0);assert.equal(app.metrics.branchWrites.length,0);app.dispose();
 }
 const variants=await verifyNestedErrorVariants();checks.push('completed-image-resumption');return{checks,cases:output.trim().split('\n').length,imageChecks:images.length,variants};
}
if(process.argv[1]===fileURLToPath(import.meta.url)){const report=await verifyNestedErrors();writeFileSync(root+'build/nested-errors/wasm-checks.json',JSON.stringify({...report,fullSuiteRun:false},null,2)+'\n');console.log(report.cases+' nested error cases agree across native and executed Wasm; resumption checks pass');}

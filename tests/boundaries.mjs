import assert from 'node:assert/strict';
import {readFileSync,writeFileSync} from 'node:fs';
import {execFileSync} from 'node:child_process';
import {fileURLToPath} from 'node:url';
import {createGooseImports} from '../packages/browser/vendor/runtime.js';
import {createMemoryAccess} from '../packages/browser/vendor/memory.js';
import {createSolid} from '../packages/browser/solid-bridge.js';
export const profiles=['boundary-children','loading-errored','reveal-errored'];
export async function verifyBoundary(root,slug,namespace){
 const dir=new URL('build/'+slug+'/',new URL('file://'+root+'/'));let output='';const state={memory:null,memory64:false,reserve:null};
 const native=execFileSync(fileURLToPath(new URL('conformance',dir)),[],{cwd:root,encoding:'utf8'});assert.equal(native,readFileSync(new URL('native-output.txt',dir),'utf8'));
 const goose=createGooseImports(createMemoryAccess(state),{writeStdout:b=>output+=new TextDecoder().decode(b),writeStderr:b=>{throw Error(new TextDecoder().decode(b));}});
 const wasm=new WebAssembly.Instance(new WebAssembly.Module(readFileSync(new URL('conformance.wasm',dir))),{goose,env:{gs_os_arg_count:()=>0n,gs_os_arg:()=>{throw Error('unexpected arg');},gs_os_write_file:()=>{throw Error('unexpected write');}}});state.memory=wasm.exports.memory;state.reserve=wasm.exports['goose.reserve'];wasm.exports._start();assert.equal(output,native);
 // The native sanitizer executable comes from the same canonical generated modules.
 assert.equal(execFileSync(fileURLToPath(new URL('conformance-asan',dir)),[],{cwd:root,encoding:'utf8',env:{...process.env,ASAN_OPTIONS:'detect_leaks=0:halt_on_error=1',UBSAN_OPTIONS:'halt_on_error=1:print_stacktrace=1'}}),native);
 const client=new WebAssembly.Module(readFileSync(root+'/build/public/'+slug+'.wasm'));const checks=['native-wasm-lifecycle'];
 for(const[file,accepted]of [['ready.bin',true],['pending.bin',false],...(slug==='boundary-children'?[]:[['error.bin',true]])]){
  const app=await createSolid(client,readFileSync(new URL(file,dir)),{document:{querySelector(){return {textContent:'',setAttribute(){},removeAttribute(){},remove(){}};}},fetch:()=>{throw Error('resume must not fetch');},writeStdout:()=>{}});assert.equal(app.accepted,accepted,slug+':'+file);assert.equal(app.tasks.trace.length,0);assert.equal(app.metrics.branchWrites.length,0);app.dispose();
 }
 checks.push('completed-image-resumption');return {checks,cases:native.trim().split('\n').length};
}
if(process.argv[1]===fileURLToPath(import.meta.url)){
 const root=fileURLToPath(new URL('../',import.meta.url)),reports=[];
 for(const slug of profiles){const report=await verifyBoundary(root,slug,slug.replaceAll('-','_'));reports.push({slug,...report});}
 // Variants independently exercise every policy and both guarded-slot positions.
 for(const {name}of [...JSON.parse(readFileSync(root+'/build/boundary-variants/checks.json')).profiles,...JSON.parse(readFileSync(root+'/build/boundary-variants/edge-checks.json')).profiles]){
  const dir=root+'/build/boundary-variants/'+name;let output='';const state={memory:null,memory64:false,reserve:null};const goose=createGooseImports(createMemoryAccess(state),{writeStdout:b=>output+=new TextDecoder().decode(b)});const wasm=new WebAssembly.Instance(new WebAssembly.Module(readFileSync(dir+'/conformance.wasm')),{goose,env:{gs_os_arg_count:()=>0n,gs_os_arg:()=>{},gs_os_write_file:()=>{}}});state.memory=wasm.exports.memory;state.reserve=wasm.exports['goose.reserve'];wasm.exports._start();assert.equal(output,readFileSync(dir+'/native-output.txt','utf8'));reports.push({slug:name,cases:output.trim().split('\n').length,checks:['variant-native-wasm-parity']});
 }
 writeFileSync(root+'/build/boundary-checks.json',JSON.stringify({reports,fullSuiteRun:false},null,2)+'\n');console.log('Boundary native/Wasm/sanitizer/resumption checks passed');
}

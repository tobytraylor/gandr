import assert from 'node:assert/strict';
import {readFileSync,writeFileSync}from'node:fs';import{execFileSync}from'node:child_process';import{fileURLToPath}from'node:url';
import{createGooseImports}from'../packages/browser/vendor/runtime.js';import{createMemoryAccess}from'../packages/browser/vendor/memory.js';import{createSolid}from'../packages/browser/solid-bridge.js';
import {framePayload} from './frame_capture.mjs';
const root=fileURLToPath(new URL('../',import.meta.url));
export async function verifyText(slug){
 const dir=root+'build/'+slug, native=readFileSync(dir+'/native-output.txt','utf8');let output='';const state={memory:null,memory64:false,reserve:null};const goose=createGooseImports(createMemoryAccess(state),{writeStdout:b=>output+=new TextDecoder().decode(b)});
 const wasm=new WebAssembly.Instance(new WebAssembly.Module(readFileSync(dir+'/conformance.wasm')),{goose,env:{gs_os_arg_count:()=>0n,gs_os_arg:()=>{},gs_os_write_file:()=>{}}});state.memory=wasm.exports.memory;state.reserve=wasm.exports['goose.reserve'];wasm.exports._start();assert.equal(output,native);
 assert.equal(execFileSync(dir+'/conformance',[],{cwd:root,encoding:'utf8'}),native);assert.equal(execFileSync(dir+'/conformance-asan',[],{cwd:root,encoding:'utf8',env:{...process.env,ASAN_OPTIONS:'detect_leaks=0:halt_on_error=1',UBSAN_OPTIONS:'halt_on_error=1'}}),native);
 const image=readFileSync(dir+'/ready.bin'),module=new WebAssembly.Module(readFileSync(root+'build/public/'+slug+'.wasm'));
 const app=await createSolid(module,image,{document:{querySelector(){return{textContent:'',setAttribute(){},removeAttribute(){},remove(){}}}},writeStdout:()=>{}});assert(app.accepted);assert.equal(app.metrics.textWrites.length,0);assert.equal(app.metrics.propertyWrites.length,0);app.dispose();
 const invalid=Buffer.from(image);const payload=framePayload(invalid);new DataView(payload.buffer,payload.byteOffset,payload.byteLength).setBigInt64(24,257n,true);const bad=await createSolid(module,invalid,{document:{querySelector(){return null}},writeStdout:()=>{}});assert(!bad.accepted);bad.dispose();
 return{slug,cases:native.trim().split('\n').length,checks:['native-wasm-owned-text','validated-image-resumption']};
}
if(process.argv[1]===fileURLToPath(import.meta.url)){const reports=[];for(const slug of['owned-text','text-inputs'])reports.push(await verifyText(slug));writeFileSync(root+'build/text-checks.json',JSON.stringify({reports,fullSuiteRun:false},null,2)+'\n');console.log('Owned text native/Wasm/sanitizer/resumption checks passed');}

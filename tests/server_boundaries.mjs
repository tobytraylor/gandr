import assert from 'node:assert/strict';
import {readFileSync,writeFileSync} from 'node:fs';
import {execFileSync} from 'node:child_process';
import {fileURLToPath} from 'node:url';
import {createGooseImports} from '../packages/browser/vendor/runtime.js';
import {createMemoryAccess} from '../packages/browser/vendor/memory.js';
import {createSolid} from '../packages/browser/solid-bridge.js';
const root=fileURLToPath(new URL('../',import.meta.url));
export async function verifyServerBoundary(slug,folder='build/'+slug,hasError=slug!=='server-loading'){
 const reports=[];
 for(const target of ['native','browser']){
  const dir=root+folder+'/probe-'+target;const native=execFileSync(dir+'/conformance',[],{cwd:root,encoding:'utf8'});assert.equal(native,readFileSync(dir+'/native-output.txt','utf8'));
  assert.equal(execFileSync(dir+'/conformance-asan',[],{cwd:root,encoding:'utf8',env:{...process.env,ASAN_OPTIONS:'detect_leaks=0:halt_on_error=1',UBSAN_OPTIONS:'halt_on_error=1:print_stacktrace=1'}}),native);
  let output='';const state={memory:null,memory64:false,reserve:null};const goose=createGooseImports(createMemoryAccess(state),{writeStdout:b=>output+=new TextDecoder().decode(b),writeStderr:b=>{throw Error(new TextDecoder().decode(b));}});const wasm=new WebAssembly.Instance(new WebAssembly.Module(readFileSync(dir+'/conformance.wasm')),{goose,env:{gs_os_arg_count:()=>0n,gs_os_arg:()=>{},gs_os_write_file:()=>{throw Error('unexpected write');}}});state.memory=wasm.exports.memory;state.reserve=wasm.exports['goose.reserve'];wasm.exports._start();assert.equal(output,native);reports.push({target,cases:native.trim().split('\n').length});
 }
 const wasmPath=slug==='dashboard'?'build/public/apps/dashboard/app.wasm':slug.startsWith('server-')?'build/public/'+slug+'.wasm':folder+'/app.wasm';const client=new WebAssembly.Module(readFileSync(root+wasmPath));
 for(const [file,accepted]of [['ready.bin',true],['pending.bin',false],...(hasError?[['error.bin',true]]:[])]){
  const app=await createSolid(client,readFileSync(root+folder+'/probe-native/'+file),{document:{querySelector(){return {textContent:'',setAttribute(){},removeAttribute(){},remove(){}};}},fetch:()=>{throw Error('completed SSR must not refetch');},writeStdout:()=>{}});assert.equal(app.accepted,accepted,slug+':'+file);assert.equal(app.tasks.trace.length,0);assert.equal(app.metrics.branchWrites.length,0);app.dispose();
 }
 return {slug,reports,checks:['native-browser-wasm-lifecycle','native-image-browser-resumption']};
}
if(process.argv[1]===fileURLToPath(import.meta.url)){
 const reports=[];for(const slug of ['server-loading','server-errored','server-reveal'])reports.push(await verifyServerBoundary(slug));reports.push(await verifyServerBoundary('dashboard','build/apps/dashboard'));for(const v of JSON.parse(readFileSync(root+'build/server-boundary-policies/checks.json')).reports)reports.push(await verifyServerBoundary(v.name,v.directory,true));writeFileSync(root+'build/server-boundary-checks.json',JSON.stringify({reports,fullSuiteRun:false},null,2)+'\n');console.log('Server boundary native/browser/Wasm/sanitizer/resumption parity passed');
}

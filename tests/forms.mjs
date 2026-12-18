import assert from 'node:assert/strict';
import {readFileSync,writeFileSync} from 'node:fs';
import {fileURLToPath} from 'node:url';
import {createGooseImports} from '../packages/browser/vendor/runtime.js';
import {createMemoryAccess} from '../packages/browser/vendor/memory.js';
import {createSolid} from '../packages/browser/solid-bridge.js';
const root=fileURLToPath(new URL('../',import.meta.url));
export async function verifyForms(){
 const out=root+'build/forms/',state={memory:null,memory64:false,reserve:null};let output='';
 const goose=createGooseImports(createMemoryAccess(state),{writeStdout:b=>output+=new TextDecoder().decode(b),writeStderr:b=>{throw Error(new TextDecoder().decode(b));}});
 const wasm=new WebAssembly.Instance(new WebAssembly.Module(readFileSync(out+'conformance.wasm')),{goose,env:{gs_os_arg_count:()=>0n,gs_os_arg:()=>{},gs_os_write_file:()=>{throw Error('unexpected write');}}});state.memory=wasm.exports.memory;state.reserve=wasm.exports['goose.reserve'];wasm.exports._start();assert.equal(output,readFileSync(out+'native-output.txt','utf8'));
 const app=await createSolid(new WebAssembly.Module(readFileSync(root+'build/public/forms.wasm')),readFileSync(out+'ready.bin'),{document:{querySelector(){return{textContent:'',setAttribute(){},removeAttribute(){},remove(){}}}},fetch(){throw Error('no initial fetch');},writeStdout:()=>{}});
 assert(app.accepted);assert.equal(app.metrics.propertyWrites.length,0);app.dispose();return{checks:['native-wasm-forms','validated-image-resumption'],cases:output.trim().split('\n').length};
}
if(process.argv[1]===fileURLToPath(import.meta.url)){const result=await verifyForms();writeFileSync(root+'build/forms/wasm-checks.json',JSON.stringify(result,null,2)+'\n');console.log(result.cases,'native/Wasm form checks passed');}

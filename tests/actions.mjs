import assert from 'node:assert/strict';
import {readFileSync,writeFileSync} from 'node:fs';
import {fileURLToPath} from 'node:url';
import {createGooseImports} from '../packages/browser/vendor/runtime.js';
import {createMemoryAccess} from '../packages/browser/vendor/memory.js';
import {createSolid} from '../packages/browser/solid-bridge.js';
const root=fileURLToPath(new URL('../',import.meta.url));
export async function verifyActions(){
 const out=root+'build/actions/',native=readFileSync(out+'native-output.txt','utf8');
 assert.equal(native.trim().split('\n').length,6);assert(native.trim().split('\n').every(s=>s.startsWith('PASS ')));
 const state={memory:null,memory64:false,reserve:null};let output='';
 const goose=createGooseImports(createMemoryAccess(state),{writeStdout:b=>output+=new TextDecoder().decode(b),writeStderr:b=>{throw Error(new TextDecoder().decode(b));}});
 const wasm=new WebAssembly.Instance(new WebAssembly.Module(readFileSync(out+'conformance.wasm')),{goose,env:{gs_os_arg_count:()=>0n,gs_os_arg:()=>{},gs_os_write_file:()=>{throw Error('unexpected write');}}});
 state.memory=wasm.exports.memory;state.reserve=wasm.exports['goose.reserve'];wasm.exports._start();assert.equal(output,native);
 const app=await createSolid(new WebAssembly.Module(readFileSync(root+'build/public/server-actions.wasm')),readFileSync(out+'ready.bin'),{document:{querySelector(){return{textContent:'',setAttribute(){},removeAttribute(){},remove(){}}}},fetch(){throw Error('initial state must not fetch');},writeStdout:()=>{}});
 assert(app.accepted);assert.equal(app.tasks.trace.length,0);assert.equal(app.metrics.propertyWrites.length,0);app.dispose();
 return{checks:['native-action-state','wasm-action-state'],cases:6,resumption:true};
}
if(process.argv[1]===fileURLToPath(import.meta.url)){const proof=await verifyActions();writeFileSync(root+'build/actions/wasm-checks.json',JSON.stringify(proof,null,2)+'\n');console.log(proof.cases,'native/executed-Wasm action checks passed');}

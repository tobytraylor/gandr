import assert from 'node:assert/strict';
import {readFileSync} from 'node:fs';
import {fileURLToPath} from 'node:url';
import path from 'node:path';
import {createGooseImports} from '../packages/browser/vendor/runtime.js';
import {createMemoryAccess} from '../packages/browser/vendor/memory.js';

const root=fileURLToPath(new URL('../',import.meta.url));
const wasm=readFileSync(path.join(root,'build/stream_output/conformance.wasm'));
let output=''; const state={memory:null,memory64:false,reserve:null};
const goose=createGooseImports(createMemoryAccess(state),{writeStdout:b=>output+=new TextDecoder().decode(b),writeStderr:b=>{throw Error(new TextDecoder().decode(b));}});
const {instance}=await WebAssembly.instantiate(wasm,{goose,env:{gs_os_arg_count:()=>0n,gs_os_arg:()=>{throw Error('unexpected args');},gs_os_write_file:()=>{throw Error('unexpected file write');}}});
state.memory=instance.exports.memory; state.reserve=instance.exports['goose.reserve']; instance.exports._start();
assert.match(output,/PASS generated output stream/);
console.log('B234 generated stream Wasm execution: pass');

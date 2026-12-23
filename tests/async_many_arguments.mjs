import assert from 'node:assert/strict';
import {readFileSync} from 'node:fs';
import {createGooseImports} from '../packages/browser/vendor/runtime.js';
import {createMemoryAccess} from '../packages/browser/vendor/memory.js';
const out=process.env.GANDR_ASYNC_MANY_ARGUMENTS_OUT; assert(out);
const state={memory:null,memory64:false,reserve:null},mem=createMemoryAccess(state);let output='';
const instance=new WebAssembly.Instance(new WebAssembly.Module(readFileSync(out+'/'+(process.env.GANDR_ASYNC_MANY_ARGUMENTS_WASM??'probe.wasm'))),{goose:createGooseImports(mem,{writeStdout:b=>output+=new TextDecoder().decode(b),writeStderr:b=>{throw Error(new TextDecoder().decode(b));}}),env:{}});
state.memory=instance.exports.memory;state.reserve=instance.exports['goose.reserve'];instance.exports._start();
assert(output.includes(process.env.GANDR_ASYNC_MANY_ARGUMENTS_EXPECT??'PASS async imported eight-argument helper Wasm')); console.log(output.trim());

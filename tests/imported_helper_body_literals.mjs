import assert from 'node:assert/strict';
import {readFileSync} from 'node:fs';
import path from 'node:path';
import {createGooseImports} from '../packages/browser/vendor/runtime.js';
import {createMemoryAccess} from '../packages/browser/vendor/memory.js';

const dir=process.argv[2], kind=process.argv[3]; const state={memory:null,memory64:false,reserve:null}; let output='';
const memory=createMemoryAccess(state); const imports={goose:createGooseImports(memory,{writeStdout(b){output+=new TextDecoder().decode(b);},writeStderr(b){throw Error(new TextDecoder().decode(b));}}),env:{}};
const api=new WebAssembly.Instance(new WebAssembly.Module(readFileSync(path.join(dir,kind==='labels'?'labels.wasm':'async.wasm'))),imports).exports;
state.memory=api.memory; state.reserve=api['goose.reserve']; api._start();
assert.match(output, new RegExp(kind==='labels'?'PASS quoted helper literals Wasm':'PASS quoted helper literals async native'));
console.log(`PASS quoted helper literals ${kind} Wasm`);

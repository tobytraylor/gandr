import assert from 'node:assert/strict';
import {readFileSync} from 'node:fs';
import path from 'node:path';
import {createGooseImports} from '../packages/browser/vendor/runtime.js';
import {createMemoryAccess} from '../packages/browser/vendor/memory.js';

const dir = process.argv[2]; const state={memory:null,memory64:false,reserve:null}; let output='';
const memory=createMemoryAccess(state);
const imports={goose:createGooseImports(memory,{writeStdout(bytes){output+=new TextDecoder().decode(bytes);},writeStderr(b){throw Error(new TextDecoder().decode(b));}}),env:{}};
const api=new WebAssembly.Instance(new WebAssembly.Module(readFileSync(path.join(dir,'probe.wasm'))),imports).exports;
state.memory=api.memory; state.reserve=api['goose.reserve']; api._start();
assert.match(output,/PASS module package Wasm/); console.log('PASS M016/M017 module package Wasm');

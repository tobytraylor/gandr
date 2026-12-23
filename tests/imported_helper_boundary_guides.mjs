import assert from 'node:assert/strict';
import {readFileSync} from 'node:fs';
import path from 'node:path';
import {createGooseImports} from '../packages/browser/vendor/runtime.js';
import {createMemoryAccess} from '../packages/browser/vendor/memory.js';

const dir = process.argv[2];
const state = {memory:null, memory64:false, reserve:null};
const memory = createMemoryAccess(state); let output='';
const imports = {goose:createGooseImports(memory,{writeStdout(bytes){output += new TextDecoder().decode(bytes);},writeStderr(b){throw Error(new TextDecoder().decode(b));}}),env:{}};
const api = new WebAssembly.Instance(new WebAssembly.Module(readFileSync(path.join(dir,'probe.wasm'))),imports).exports;
state.memory=api.memory; state.reserve=api['goose.reserve']; api._start();
assert.match(output,/PASS imported helper boundary Wasm/);
console.log('PASS M011/M013 imported helper boundary Wasm');

import assert from 'node:assert/strict';
import {readFileSync} from 'node:fs';
import path from 'node:path';
import {createGooseImports} from '../packages/browser/vendor/runtime.js';
import {createMemoryAccess} from '../packages/browser/vendor/memory.js';

const state={memory:null,memory64:false,reserve:null};
let output='';
const memory=createMemoryAccess(state);
const imports={goose:createGooseImports(memory,{
  writeStdout(bytes){output+=new TextDecoder().decode(bytes);},
  writeStderr(bytes){throw Error(new TextDecoder().decode(bytes));}
}),env:{}};
const api=new WebAssembly.Instance(new WebAssembly.Module(readFileSync(path.join(process.argv[2],'probe.wasm'))),imports).exports;
state.memory=api.memory; state.reserve=api['goose.reserve']; api._start();
assert.match(output,/PASS imported text signature repair native\/Wasm/);
console.log('PASS actual Wasm imported text signature repair');

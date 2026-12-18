// Execute the actual generated Goose conformance program in Wasm.
import assert from 'node:assert/strict';
import {readFileSync} from 'node:fs';
import {createGooseImports} from '../packages/browser/vendor/runtime.js';
import {createMemoryAccess} from '../packages/browser/vendor/memory.js';
const [wasm,expected]=process.argv.slice(2),state={memory:null,memory64:false,reserve:null};let output='';
const imports={goose:createGooseImports(createMemoryAccess(state),{writeStdout:b=>output+=new TextDecoder().decode(b),writeStderr:b=>{throw Error(new TextDecoder().decode(b));}})};
const instance=new WebAssembly.Instance(new WebAssembly.Module(readFileSync(wasm)),imports);
state.memory=instance.exports.memory;state.reserve=instance.exports['goose.reserve'];instance.exports._start();
assert.equal(output,readFileSync(expected,'utf8'));console.log('PASS native/Wasm children conformance:',wasm);

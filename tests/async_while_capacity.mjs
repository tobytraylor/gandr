import assert from 'node:assert/strict';
import {readFileSync} from 'node:fs';
import {createGooseImports} from '../packages/browser/vendor/runtime.js';
import {createMemoryAccess} from '../packages/browser/vendor/memory.js';
const state={memory:null,memory64:false,reserve:null}; let output='';
const imports=createGooseImports(createMemoryAccess(state),{writeStdout:b=>output+=new TextDecoder().decode(b),writeStderr:b=>{throw Error(new TextDecoder().decode(b));}});
const {instance}=await WebAssembly.instantiate(readFileSync('build/async-while/capacity_probe.wasm'),{goose:imports});
state.memory=instance.exports.memory; state.reserve=instance.exports['goose.reserve']; instance.exports._start();
assert.match(output,/PASS continuation queue admission fails closed/); console.log('PASS continuation queue admission native/Wasm parity');

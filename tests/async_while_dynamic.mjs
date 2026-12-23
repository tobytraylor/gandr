import assert from 'node:assert/strict';
import {readFileSync} from 'node:fs';
import {createGooseImports} from '../packages/browser/vendor/runtime.js';
import {createMemoryAccess} from '../packages/browser/vendor/memory.js';

const state = {memory:null, memory64:false, reserve:null};
let output = '';
const goose = createGooseImports(createMemoryAccess(state), {
  writeStdout(bytes) { output += new TextDecoder().decode(bytes); },
  writeStderr(bytes) { throw Error(new TextDecoder().decode(bytes)); },
});
const {instance} = await WebAssembly.instantiate(readFileSync(process.env.ASYNC_WHILE_DYNAMIC_WASM), {goose});
state.memory = instance.exports.memory;
state.reserve = instance.exports['goose.reserve'];
instance.exports._start();
assert.match(output, /PASS dynamic async while condition reset and reevaluation/);
console.log('PASS dynamic async while actual Wasm external completion proof');

import assert from 'node:assert/strict';
import {readFileSync} from 'node:fs';
import {createMemoryAccess} from '../packages/browser/vendor/memory.js';
import {createGooseImports} from '../packages/browser/vendor/runtime.js';

const out = process.env.GANDR_ASYNC_LOOP_BOUNDS_OUT || 'build/async-loop-bounds';
const state = {memory:null, memory64:false, reserve:null};
let output = '';
const imports = createGooseImports(createMemoryAccess(state), {
  writeStdout: bytes => { output += new TextDecoder().decode(bytes); },
  writeStderr: bytes => { throw new Error(new TextDecoder().decode(bytes)); },
});
const {instance} = await WebAssembly.instantiate(readFileSync(`${out}/conformance.wasm`), {goose: imports});
state.memory = instance.exports.memory;
state.reserve = instance.exports['goose.reserve'];
instance.exports._start();
assert.match(output, /PASS async count\/range bounds native\/Wasm/);
console.log('PASS async count/range bounds actual Wasm');

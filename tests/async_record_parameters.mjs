import assert from 'node:assert/strict';
import {readFileSync} from 'node:fs';
import {createGooseImports} from '../packages/browser/vendor/runtime.js';
import {createMemoryAccess} from '../packages/browser/vendor/memory.js';

const out = process.env.GANDR_ASYNC_RECORD_PARAMETERS_OUT;
assert(out, 'GANDR_ASYNC_RECORD_PARAMETERS_OUT is required');
const wasm = new WebAssembly.Module(readFileSync(`${out}/probe.wasm`));
const state = {memory:null, memory64:false, reserve:null};
const mem = createMemoryAccess(state);
let output = '';
const imports = {
  goose: createGooseImports(mem, {
    writeStdout(bytes) { output += new TextDecoder().decode(bytes); },
    writeStderr(bytes) { throw new Error(new TextDecoder().decode(bytes)); },
  }),
  env: {},
};
const instance = new WebAssembly.Instance(wasm, imports);
state.memory = instance.exports.memory;
state.reserve = instance.exports['goose.reserve'];
instance.exports._start();
assert.match(output, /PASS async record parameter Wasm/);
console.log(output.trim());

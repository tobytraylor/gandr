import { readFileSync } from 'node:fs';
import assert from 'node:assert/strict';
import { createGooseImports } from '../packages/browser/vendor/runtime.js';
import { createMemoryAccess } from '../packages/browser/vendor/memory.js';

const wasmPath = process.env.GANDR_ROUTER_QUERY_BOUNDS_WASM ||
  'build/router-query-bounds/query.wasm';
const state = {memory:null, memory64:false, reserve:null};
let output = '';
let stderr = '';
const goose = createGooseImports(createMemoryAccess(state), {
  writeStdout: bytes => { output += new TextDecoder().decode(bytes); },
  writeStderr: bytes => { stderr += new TextDecoder().decode(bytes); },
});
const wasm = new WebAssembly.Instance(
  new WebAssembly.Module(readFileSync(wasmPath)), {goose});
state.memory = wasm.exports.memory;
state.reserve = wasm.exports['goose.reserve'];
wasm.exports._start();
assert.equal(output, 'PASS B017 query boundary and transactional failure proof\n');
assert.equal(stderr, '');
process.stdout.write(output);

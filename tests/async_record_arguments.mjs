import assert from 'node:assert/strict';
import {readFileSync} from 'node:fs';
import {createGooseImports} from '../packages/browser/vendor/runtime.js';
import {createMemoryAccess} from '../packages/browser/vendor/memory.js';

const wasm = readFileSync('build/async_record_args/conformance.wasm');
const state = {memory: null, memory64: false, reserve: null};
const access = createMemoryAccess(state);
let output = '';
const imports = {goose: createGooseImports(access, {
  writeStdout(bytes) { output += new TextDecoder().decode(bytes); },
  writeStderr(bytes) { throw new Error(new TextDecoder().decode(bytes)); },
})};
const instance = new WebAssembly.Instance(new WebAssembly.Module(wasm), imports);
state.memory = instance.exports.memory;
state.reserve = instance.exports['goose.reserve'];
instance.exports._start();
assert.equal(output.trim(), 'PASS local async record argument ownership and nested forwarding\nPASS invalid record, text and boolean cells reject without trapping');
console.log('PASS local async record arguments execute in Wasm');

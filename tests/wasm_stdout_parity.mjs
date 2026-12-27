// Shared by focused native/Wasm compiler proofs; native tests own the oracle.
import assert from 'node:assert/strict';
import {readFileSync} from 'node:fs';
import {createMemoryAccess} from '../packages/browser/vendor/memory.js';
import {createGooseImports} from '../packages/browser/vendor/runtime.js';

const [wasm, native, ...extra] = process.argv.slice(2);
assert.ok(wasm && native && extra.length === 0, 'expected WASM_FILE NATIVE_STDOUT_FILE');
const state = {memory: null, memory64: false, reserve: null};
let output = '';
const imports = createGooseImports(createMemoryAccess(state), {
  writeStdout: bytes => { output += new TextDecoder().decode(bytes); },
  writeStderr: bytes => { throw new Error(new TextDecoder().decode(bytes)); },
});
const {instance} = await WebAssembly.instantiate(readFileSync(wasm), {goose: imports});
state.memory = instance.exports.memory;
state.reserve = instance.exports['goose.reserve'];
instance.exports._start();
assert.equal(output, readFileSync(native, 'utf8'));
console.log('PASS executed O2 Wasm matches native stdout');

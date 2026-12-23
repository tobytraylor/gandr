import assert from 'node:assert/strict';
import {readFileSync} from 'node:fs';
import {createGooseImports} from '../packages/browser/vendor/runtime.js';
import {createMemoryAccess} from '../packages/browser/vendor/memory.js';

const wasm = readFileSync(process.argv[2]);
const expected = readFileSync(process.argv[3], 'utf8');
const state = {memory: null, memory64: false, reserve: null};
let output = '';
const imports = createGooseImports(createMemoryAccess(state), {
  writeStdout: bytes => { output += new TextDecoder().decode(bytes); },
  writeStderr: bytes => { throw Error(new TextDecoder().decode(bytes)); },
});
const {instance} = await WebAssembly.instantiate(wasm, {goose: imports});
state.memory = instance.exports.memory;
state.reserve = instance.exports['goose.reserve'];
instance.exports._start();
assert.equal(output, expected);
console.log('Wasm scheduler adapter matches native: 9 checks');

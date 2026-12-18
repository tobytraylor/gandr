import assert from 'node:assert/strict';
import {readFileSync} from 'node:fs';
import {createGooseImports} from '../../../packages/browser/vendor/runtime.js';
import {createMemoryAccess} from '../../../packages/browser/vendor/memory.js';

const bytes = readFileSync(process.argv[2]);
const state = {memory: null, memory64: false, reserve: null};
const access = createMemoryAccess(state);
let output = '';
const goose = createGooseImports(access, {
  writeStdout(value) { output += new TextDecoder().decode(value); },
  writeStderr(value) { throw new Error(new TextDecoder().decode(value)); },
});
const instance = new WebAssembly.Instance(new WebAssembly.Module(bytes), {goose});
state.memory = instance.exports.memory;
state.reserve = instance.exports['goose.reserve'];
instance.exports._start();
assert.equal(typeof instance.exports.query_count, 'function');
const count = Number(instance.exports.query_count());
const expected = Number(process.argv[3] ?? 2);
assert.equal(count, expected);
if (process.argv[4]) {
  output = '';
  assert.equal(typeof instance.exports.query_output, 'function');
  instance.exports.query_output();
  assert.equal(output, readFileSync(process.argv[4], 'utf8'));
}
console.log(`Wasm query_count=${count}`);

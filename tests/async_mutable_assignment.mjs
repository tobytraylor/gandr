import assert from 'node:assert/strict';
import {app, loopReplace, boolReplace, plusEquals} from '../examples/async/MutableAssignment.js';
import {readFileSync} from 'node:fs';
import {createGooseImports} from '../packages/browser/vendor/runtime.js';
import {createMemoryAccess} from '../packages/browser/vendor/memory.js';
const out = process.env.GANDR_ASYNC_MUTABLE_ASSIGNMENT_OUT;
const state = {memory:null,memory64:false,reserve:null}; let wasmOutput = '';
const imports = createGooseImports(createMemoryAccess(state), {
  writeStdout: bytes => { wasmOutput += new TextDecoder().decode(bytes); },
  writeStderr: bytes => { throw Error(new TextDecoder().decode(bytes)); },
});
const {instance} = await WebAssembly.instantiate(readFileSync(`${out}/conformance.wasm`), {goose: imports});
state.memory = instance.exports.memory; state.reserve = instance.exports['goose.reserve']; instance.exports._start();
assert.equal(wasmOutput, readFileSync(`${out}/native.txt`, 'utf8'));
console.log('PASS mutable assignment actual Wasm execution');
const pending = [], keys = [];
const fetchNumber = key => new Promise(resolve => { keys.push(key); pending.push({key, resolve}); });
const result = app(3, fetchNumber);
assert.deepEqual(keys, [3]);
pending.shift().resolve(30); await Promise.resolve();
assert.deepEqual(keys, [3, 4]);
pending.shift().resolve(40);
assert.equal(await result, 70); assert.deepEqual(keys, [3, 4]);
console.log('PASS JavaScript deferred mutable assignment comparison');

{
  const pending = [], keys = [];
  const fetchNumber = key => new Promise(resolve => { keys.push(key); pending.push({key, resolve}); });
  const result = loopReplace(5, fetchNumber);
  for (const [key, value] of [[5, 50], [15, 150], [6, 60], [16, 160]]) {
    assert.equal(pending[0].key, key); pending.shift().resolve(value); await Promise.resolve();
  }
  assert.equal(await result, 310); assert.deepEqual(keys, [5, 15, 6, 16]);
}
console.log('PASS JavaScript loop replacement and local reset comparison');

{
  const pending = [], fetchNumber = key => new Promise(resolve => pending.push({key, resolve}));
  const result = boolReplace(20, fetchNumber); assert.equal(pending[0].key, 20);
  pending.shift().resolve(0); assert.equal(await result, 0);
}
{
  const pending = [], fetchNumber = key => new Promise(resolve => pending.push({key, resolve}));
  const result = plusEquals(12, fetchNumber); assert.equal(pending[0].key, 12);
  pending.shift().resolve(120); assert.equal(await result, 120);
}
console.log('PASS JavaScript bool and += comparison');

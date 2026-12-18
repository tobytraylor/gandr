import assert from 'node:assert/strict';
import {loadPair as sequential} from '../examples/compilation/sequential.js';
import {loadPair as parallel} from '../examples/compilation/parallel.js';

function deferredRequests() {
  const calls = [], pending = new Map();
  function fetchNumber(id) {
    calls.push(id);
    return new Promise(resolve => pending.set(id, resolve));
  }
  return {calls, pending, fetchNumber};
}

const seq = deferredRequests();
const sequentialResult = sequential(10, seq.fetchNumber);
await Promise.resolve();
assert.deepEqual(seq.calls, [10]);
seq.pending.get(10)(3);
await Promise.resolve();
assert.deepEqual(seq.calls, [10, 11]);
seq.pending.get(11)(4);
assert.equal(await sequentialResult, 14);

const par = deferredRequests();
const parallelResult = parallel(10, par.fetchNumber);
await Promise.resolve();
assert.deepEqual(par.calls, [10, 11]);
par.pending.get(11)(4);
par.pending.get(10)(3);
assert.equal(await parallelResult, 14);

console.log('PASS sequential and Promise.all request examples prove dispatch order and equal result');

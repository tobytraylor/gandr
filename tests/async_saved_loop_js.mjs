import assert from 'node:assert/strict';
import {accumulate, accumulatorSnapshot, loopBody, nestedBody, rangeBody, plainCount} from '../examples/async/SavedLoop.js';

function deferredFetch() {
  const pending = [];
  const keys = [];
  const fetchNumber = key => new Promise(resolve => {
    keys.push(key);
    pending.push({key, resolve});
  });
  return {pending, keys, fetchNumber};
}

async function drainOne(pending, expected) {
  assert.equal(pending.length, 1);
  assert.equal(pending[0].key, expected);
  pending.shift().resolve(expected * 10);
  await Promise.resolve();
}

{
  const {pending, keys, fetchNumber} = deferredFetch();
  const result = rangeBody(10, fetchNumber);
  for (const key of [8, 9, 10, 11, 12]) await drainOne(pending, key);
  assert.equal(await result, 10);
  assert.deepEqual(keys, [8, 9, 10, 11, 12]);
}

{
  const {pending, keys, fetchNumber} = deferredFetch();
  const result = loopBody(3, fetchNumber);
  // i=0 continues; the first actual request is therefore id + 1.
  await drainOne(pending, 4);
  await drainOne(pending, 5);
  assert.equal(await result, 3);
  assert.deepEqual(keys, [4, 5]);
}

{
  const {pending, keys, fetchNumber} = deferredFetch();
  const result = plainCount(70, fetchNumber);
  for (let i = 0; i < 70; i++) await drainOne(pending, 70 + i);
  assert.equal(await result, 70);
  assert.deepEqual(keys, Array.from({length: 70}, (_, i) => 70 + i));
  assert.equal(await plainCount(0, fetchNumber), 0);
}

{
  const {pending, keys, fetchNumber} = deferredFetch();
  const result = nestedBody(10, fetchNumber);
  await drainOne(pending, 11);
  await drainOne(pending, 21);
  assert.equal(await result, 10);
  assert.deepEqual(keys, [11, 21]);
}

{
  const {pending, keys, fetchNumber} = deferredFetch();
  const result = accumulate(3, fetchNumber);
  // Each iteration retains the accumulator across the deferred continuation.
  await drainOne(pending, 3);
  await drainOne(pending, 4);
  await drainOne(pending, 5);
  assert.equal(await result, 120);
  assert.deepEqual(keys, [3, 4, 5]);
}

{
  const {pending, keys, fetchNumber} = deferredFetch();
  const result = accumulatorSnapshot(3, fetchNumber);
  await drainOne(pending, 3);
  // `saved` is an immutable snapshot from before the deferred update.
  assert.equal(await result, 61);
  assert.deepEqual(keys, [3]);
}
console.log('PASS JavaScript saved-loop deferred Promise comparison');

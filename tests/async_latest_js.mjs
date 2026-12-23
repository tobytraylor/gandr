import assert from "node:assert/strict";
import { createAsyncLatest } from "../examples/async_latest/Comparison.js";

function deferred() {
  let resolve;
  const promise = new Promise((done) => { resolve = done; });
  return { promise, resolve };
}

const requests = [];
const controller = createAsyncLatest({
  request(name, input) {
    const item = { name, input, ...deferred() };
    requests.push(item);
    return item.promise;
  },
});

assert.throws(() => controller.snapshot(), /has not started/);
controller.start("first");
assert.deepEqual(requests.map(({ name }) => name), ["fast", "slow"]);
assert.throws(() => controller.snapshot(), /no coherent published value/);

requests[0].resolve("fast-1");
await Promise.resolve();
assert.throws(() => controller.snapshot(), /no coherent published value/);

requests[1].resolve("slow-1");
await Promise.resolve();
let view = controller.snapshot();
assert.equal(view.ready, true);
assert.deepEqual([view.fast, view.slow], ["fast-1", "slow-1"]);

controller.start("second");
assert.deepEqual(requests.slice(2).map(({ name }) => name), ["fast", "slow"]);
requests[2].resolve("fast-2");
await Promise.resolve();
view = controller.snapshot();
assert.equal(view.ready, false);
assert.deepEqual([view.fast, view.slow], ["fast-2", "slow-1"]);

// Starting a third generation leaves the second slow request in flight.
controller.start("third");
assert.deepEqual(requests.slice(4).map(({ name }) => name), ["fast", "slow"]);
view = controller.snapshot();
assert.equal(view.ready, false);
assert.deepEqual([view.fast, view.slow], ["fast-1", "slow-1"]);
requests[3].resolve("slow-stale");
await Promise.resolve();
view = controller.snapshot();
assert.equal(view.slow, "slow-1");
assert.equal(view.staleCompletions, 1);

requests[4].resolve("fast-3");
await Promise.resolve();
view = controller.snapshot();
assert.equal(view.ready, false);
assert.deepEqual([view.fast, view.slow], ["fast-3", "slow-1"]);
requests[5].resolve("slow-3");
await Promise.resolve();
view = controller.snapshot();
assert.equal(view.ready, true);
assert.deepEqual([view.fast, view.slow], ["fast-3", "slow-3"]);
assert.equal(view.acceptedCompletions, 5);
console.log("PASS plain JS async-latest dispatch, settled fallback, and stale-generation guard");

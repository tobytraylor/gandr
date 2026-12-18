// Source-backed JavaScript comparison for the six async dependency lessons.
// This intentionally uses deferred promises so startup and completion order
// are observable, rather than timing-based.
import assert from 'node:assert/strict';
import {createHash} from 'node:crypto';
import {readFileSync, writeFileSync, mkdirSync} from 'node:fs';
import path from 'node:path';

const root = path.resolve(import.meta.dirname, '..');
const names = ['Wrapped', 'Pipeline', 'Arguments', 'Sequenced', 'Branch', 'Joined'];
const checks = [];
const observations = [];

function deferredRequests() {
  const requests = [];
  function fetchNumber(key) {
    let resolve, reject;
    const promise = new Promise((done, fail) => { resolve = done; reject = fail; });
    const entry = {key, promise, resolve, reject, settled: false};
    requests.push(entry);
    return promise.finally(() => { entry.settled = true; });
  }
  return {requests, fetchNumber};
}
function started(model, keys) {
  assert.deepEqual(model.requests.map(request => request.key), keys);
}
function request(model, key, occurrence = 0) {
  const found = model.requests.filter(item => item.key === key)[occurrence];
  assert(found, `missing request ${key}#${occurrence}`);
  return found;
}
async function settles(promise) {
  let state = 'pending';
  promise.then(() => { state = 'fulfilled'; }, () => { state = 'rejected'; });
  await drain();
  return () => state;
}
async function drain(turns = 8) {
  for (let index = 0; index < turns; index++) await Promise.resolve();
}

const modules = new Map();
for (const name of names) modules.set(name, await import(`../examples/async_dependencies/${name}.js`));

// Wrapped: both inputs start before either completes; the first is transformed.
{
  const model = deferredRequests(); const result = modules.get('Wrapped').App(10, model.fetchNumber);
  started(model, [10, 11]); request(model, 10).resolve(10); request(model, 11).resolve(11);
  assert.equal(await result, 31); checks.push('wrapped-starts-two-and-doubles-first');
}
// Pipeline: the dependent 20 starts while sibling 11 remains pending.
{
  const model = deferredRequests(); const result = modules.get('Pipeline').App(10, model.fetchNumber);
  started(model, [10, 11]); request(model, 10).resolve(20); await drain();
  started(model, [10, 11, 20]); request(model, 20).resolve(200); await drain();
  const state = await settles(result); assert.equal(state(), 'pending'); request(model, 11).resolve(11);
  assert.equal(await result, 211); checks.push('pipeline-starts-dependent-before-sibling');
}
// Arguments: independent parameter-derived calls overlap and join to 21.
{
  const model = deferredRequests(); const result = modules.get('Arguments').App(10, model.fetchNumber);
  started(model, [10, 11]); request(model, 10).resolve(10); request(model, 11).resolve(11);
  assert.equal(await result, 21); checks.push('arguments-overlap-parameter-calls');
}
// Sequenced: the second request does not start until the first resolves.
{
  const model = deferredRequests(); const result = modules.get('Sequenced').App(10, model.fetchNumber);
  started(model, [10]); request(model, 10).resolve(10); await drain(); started(model, [10, 11]);
  request(model, 11).resolve(11); assert.equal(await result, 21); checks.push('sequenced-starts-second-after-first');
}
// Branch: the selected branch starts only after the condition; false selects 12.
for (const [condition, selected] of [[1, 11], [0, 12]]) {
  const model = deferredRequests(); const result = modules.get('Branch').App(10, model.fetchNumber);
  started(model, [10]); request(model, 10).resolve(condition); await drain(); started(model, [10, selected]);
  request(model, selected).resolve(selected); assert.equal(await result, selected);
}
checks.push('branch-starts-only-selected-request');
// Joined: the value can be ready while the unused owned request is pending.
{
  const model = deferredRequests(); const result = modules.get('Joined').App(10, model.fetchNumber);
  started(model, [10, 11]); request(model, 11).resolve(11); await drain();
  const state = await settles(result); assert.equal(state(), 'pending'); request(model, 10).resolve(10);
  assert.equal(await result, 11); checks.push('joined-drains-unused-request-before-return');
}
// Promise.all rejects immediately, while its other operation remains pending.
{
  const model = deferredRequests(); const result = modules.get('Joined').App(10, model.fetchNumber);
  started(model, [10, 11]); request(model, 10).reject(new Error('unused failed'));
  await assert.rejects(result, /unused failed/); assert.equal(request(model, 11).settled, false);
  request(model, 11).resolve(11); await drain(); checks.push('promise-all-rejects-before-sibling-settles');
}

const sourcesSha256 = Object.fromEntries(names.map(name => {
  const file = `examples/async_dependencies/${name}.js`;
  return [file, createHash('sha256').update(readFileSync(path.join(root, file))).digest('hex')];
}));
const report = {cases: names, checks, observations, sourcesSha256, fullSuiteRun: false, benchmarksRun: false};
mkdirSync(path.join(root, 'build/async-dependencies'), {recursive: true});
writeFileSync(path.join(root, 'build/async-dependencies/javascript-report.json'), JSON.stringify(report, null, 2) + '\n');
console.log(`PASS JavaScript async dependencies: ${checks.length} checks`);

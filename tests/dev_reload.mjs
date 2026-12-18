import assert from 'node:assert/strict';
import { replaceScalarRoot } from '../packages/browser/dev-reload.js';

const calls = [];
let liveCount = 7n;
const current = { accepted: true, exports: { read: id => id === 0 ? liveCount : 0n }, dispose: () => calls.push('old-dispose') };
const candidate = {
  accepted: true,
  exports: {
    dev_seed: (id, value) => { calls.push(`seed:${id}:${value}`); return id === 4 && value === 8n; },
    flush: () => calls.push('flush'),
  },
  bind: () => calls.push('bind'),
  dispose: () => calls.push('candidate-dispose'),
};
const descriptor = { format: 1, profile: 'dev-state-scalar-v1', root: 'App', sources: [{ id: 0, name: 'count', type: 'i64' }] };
const next = await replaceScalarRoot(current, descriptor, { ...descriptor, sources: [{ id: 4, name: 'count', type: 'i64' }] }, async () => { await new Promise(resolve => setTimeout(resolve, 5)); liveCount = 8n; return candidate; });
current.dispose();
assert.equal(next, candidate);
assert.deepEqual(calls, ['seed:4:8', 'flush', 'bind', 'old-dispose']);
await assert.rejects(() => replaceScalarRoot(current, descriptor, { format: 1, profile: 'other', root: 'App', sources: [] }, async () => candidate));
console.log('development scalar replacement checks passed');

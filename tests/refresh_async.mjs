import assert from 'node:assert/strict';
import {fileURLToPath} from 'node:url';
import {profilePlan,writeProfileEvidence} from './profile_evidence.mjs';
import { readFileSync, writeFileSync } from 'node:fs';
import { createGooseImports } from '../packages/browser/vendor/runtime.js';
import { createMemoryAccess } from '../packages/browser/vendor/memory.js';
import { createSolid } from '../packages/browser/solid-bridge.js';

const root=fileURLToPath(new URL('../',import.meta.url));
const captured=profilePlan(root,'async-refresh');
const dir = new URL('../'+captured.plan.out+'/', import.meta.url);
const native = readFileSync(new URL('native-output.txt', dir), 'utf8');
const conformance = new WebAssembly.Module(readFileSync(new URL('conformance.wasm', dir)));
let wasmOutput = '';
const memory = { memory: null, memory64: false, reserve: null };
const goose = createGooseImports(createMemoryAccess(memory), {
  writeStdout: bytes => { wasmOutput += new TextDecoder().decode(bytes); },
  writeStderr: bytes => { throw Error(new TextDecoder().decode(bytes)); },
});
const result = await WebAssembly.instantiate(conformance, {
  goose,
  env: {
    gs_os_arg_count: () => 0n,
    gs_os_arg: () => { throw Error('unexpected argument read'); },
    gs_os_write_file: () => { throw Error('unexpected file write'); },
  },
});
const instance = result.instance || result;
memory.memory = instance.exports.memory;
memory.reserve = instance.exports['goose.reserve'];
instance.exports._start();
assert.equal(wasmOutput, native);

const dependentDir = new URL('../build/refresh_async_dependent/', import.meta.url);
const dependentModule = new WebAssembly.Module(readFileSync(new URL('conformance.wasm', dependentDir)));
let dependentOutput = '';
const dependentMemory = { memory: null, memory64: false, reserve: null };
const dependentGoose = createGooseImports(createMemoryAccess(dependentMemory), {
  writeStdout: bytes => { dependentOutput += new TextDecoder().decode(bytes); },
  writeStderr: bytes => { throw Error(new TextDecoder().decode(bytes)); },
});
const dependentInstanceResult = await WebAssembly.instantiate(dependentModule, {
  goose: dependentGoose,
  env: { gs_os_arg_count: () => 0n, gs_os_arg: () => { throw Error('unexpected argument read'); }, gs_os_write_file: () => { throw Error('unexpected file write'); } },
});
const dependentInstance = dependentInstanceResult.instance || dependentInstanceResult;
dependentMemory.memory = dependentInstance.exports.memory;
dependentMemory.reserve = dependentInstance.exports['goose.reserve'];
dependentInstance.exports._start();
assert.equal(dependentOutput, readFileSync(new URL('native-output.txt', dependentDir), 'utf8'));

const targets = new Map();
const dom = { querySelector(selector) {
  if (!targets.has(selector)) targets.set(selector, { textContent: '', setAttribute() {}, removeAttribute() {}, remove() {} });
  return targets.get(selector);
} };
const requests = [];
let holdDefaults = false;
let releaseDefaults;
let output = '';
let app;
const effects = [];
app = await createSolid(new WebAssembly.Module(readFileSync(new URL('../'+captured.plan.publicWasm, import.meta.url))), readFileSync(new URL('state.bin', dir)), {
  document: dom,
  fetch: async url => {
    const value = new URL(url, 'http://127.0.0.1').pathname.split('/').pop();
    requests.push(Number(value));
    if (holdDefaults && value === '9') {
      holdDefaults = false;
      return new Promise(resolve => { releaseDefaults = resolve; });
    }
    return new Response(value);
  },
  writeStdout: bytes => {
    output += new TextDecoder().decode(bytes);
    while (output.includes('\n')) {
      const at = output.indexOf('\n');
      effects.push({ line: output.slice(0, at).trim(), writes: app?.metrics.textWrites.length ?? 0 });
      output = output.slice(at + 1);
    }
  },
});
assert(app.accepted);
assert.equal(requests.length, 0);
assert.equal(app.metrics.textWrites.length, 0);
assert.equal(app.tasks.trace.length, 0);
assert.deepEqual([0, 1, 2].map(i => Number(app.exports.read(i))), [3, 7, 9]);
assert.deepEqual(effects.map(effect => effect.line), ['pair=7', 'defaults=9']);

app.exports.event(0);
await new Promise(resolve => setTimeout(resolve, 10));
assert.equal(app.tasks.pending(), 0);
assert.equal(app.exports.status(), 2);
assert.equal(requests.length, 2);
assert.equal(app.metrics.textWrites.length, 0);
assert.deepEqual([0, 1, 2].map(i => Number(app.exports.read(i))), [3, 7, 9]);

app.exports.event(1);
await new Promise(resolve => setTimeout(resolve, 10));
assert.equal(app.tasks.pending(), 0);
assert.equal(requests.length, 3);
assert.equal(app.metrics.textWrites.length, 0);

const before = app.metrics.textWrites.length;
app.exports.event(2);
await new Promise(resolve => setTimeout(resolve, 10));
for (let i = 0; i < 100 && (app.exports.status() === 1 || app.tasks.pending() !== 0); i++) await new Promise(resolve => setTimeout(resolve, 5));
assert.equal(app.exports.status(), 2);
assert.deepEqual([0, 1, 2].map(i => Number(app.exports.read(i))), [4, 9, 9]);
assert(requests.includes(4) && requests.includes(5));
assert(app.metrics.textWrites.length > before);
assert(app.metrics.textWrites.some(write => write.text === '9'));
assert(effects.some(effect => effect.line === 'pair=9' && effect.writes > before));

// A combined source-write + refresh action remains staged until the host
// microtask. A second event can extend the queued input, but neither event
// may publish state, request work, or write the DOM synchronously.
const writesBeforeCombined = app.metrics.textWrites.length;
const requestsBeforeCombined = requests.length;
app.exports.event(3);
app.exports.event(3);
assert.deepEqual([0, 1, 2].map(i => Number(app.exports.read(i))), [4, 9, 9]);
assert.equal(app.metrics.textWrites.length, writesBeforeCombined);
assert.equal(requests.length, requestsBeforeCombined);
await new Promise(resolve => setTimeout(resolve, 10));
for (let i = 0; i < 100 && (app.exports.status() === 1 || app.tasks.pending() !== 0); i++) await new Promise(resolve => setTimeout(resolve, 5));
assert.equal(app.exports.status(), 2);
assert.deepEqual([0, 1, 2].map(i => Number(app.exports.read(i))), [6, 13, 9]);
assert.deepEqual(requests.slice(requestsBeforeCombined), [6, 7]);
assert(app.metrics.textWrites.length > writesBeforeCombined);

const writesBeforeIndependent = app.metrics.textWrites.length;
holdDefaults = true;
app.exports.event(1);
await new Promise(resolve => setTimeout(resolve, 10));
assert.equal(typeof releaseDefaults, 'function');
const defaults = app.tasks.trace.at(-1);
app.exports.event(2);
await new Promise(resolve => setTimeout(resolve, 10));
for (let i = 0; i < 100 && app.tasks.pending() > 1; i++) await new Promise(resolve => setTimeout(resolve, 5));
assert.equal(app.tasks.pending(), 1);
assert(!defaults.cancelled);
assert.deepEqual([0, 1, 2].map(i => Number(app.exports.read(i))), [6, 13, 9]);
assert.equal(app.metrics.textWrites.length, writesBeforeIndependent);
releaseDefaults(new Response('12'));
for (let i = 0; i < 100 && app.exports.status() !== 2; i++) await new Promise(resolve => setTimeout(resolve, 5));
assert.equal(app.exports.status(), 2);
assert(defaults.accepted);
assert.deepEqual([0, 1, 2].map(i => Number(app.exports.read(i))), [7, 15, 12]);
assert.deepEqual(effects.slice(-2), [
  {line: 'pair=15', writes: app.metrics.textWrites.length},
  {line: 'defaults=12', writes: app.metrics.textWrites.length},
]);
app.dispose();

writeFileSync(process.env.GANDR_REFRESH_RESULTS || new URL('../build/refresh_async/refresh-async-checks.json', import.meta.url), JSON.stringify({
  source: 'examples/async/Refresh.gsx',
  checks: [
    'native and Wasm refresh owner fixtures agree',
    'completed SSR state resumes in the Wasm host without an initial refetch or DOM rewrite',
    'same-input pair refresh is quiet and preserves the current DOM',
    'same-input zero-argument refresh is quiet and preserves the current DOM',
    'a source update refreshes only the dependent async signal',
    'combined source-write and refresh events remain atomic until one microtask flush',
    'an input edit retains the original independent host request and publishes both results together',
    'DOM writes precede the dependent refresh effect in the Wasm host bridge',
  ],
  initialValues: [3, 7, 9],
  refreshedValues: [4, 9, 9],
  requests,
  effects,
}, null, 2) + '\n');
console.log('refresh async Wasm/host checks passed');

writeProfileEvidence(root,captured,['native-owner-parity','dependent-cancellation','resumption-no-refetch','quiet-zeroarg-refresh','atomic-staging','supersession-disposal','dom-before-effects','retained-independent-refresh'],[`${captured.plan.out}/conformance`,`${captured.plan.out}/conformance.wasm`,`${captured.plan.out}/state.bin`,'build/refresh_async_dependent/conformance','build/refresh_async_dependent/conformance.wasm']);

import assert from 'node:assert/strict';
import { readFileSync, writeFileSync } from 'node:fs';
import { createGooseImports } from '../packages/browser/vendor/runtime.js';
import { createMemoryAccess } from '../packages/browser/vendor/memory.js';
import { createSolid } from '../packages/browser/solid-bridge.js';

const root = new URL('../', import.meta.url);
const dir = new URL('../build/static_async_components/', import.meta.url);
const native = readFileSync(new URL('native-output.txt', dir), 'utf8');
const module = new WebAssembly.Module(readFileSync(new URL('conformance.wasm', dir)));
let wasmOutput = '';
const memory = { memory: null, memory64: false, reserve: null };
const goose = createGooseImports(createMemoryAccess(memory), {
  writeStdout: bytes => { wasmOutput += new TextDecoder().decode(bytes); },
  writeStderr: bytes => { throw Error(new TextDecoder().decode(bytes)); },
});
const instantiated = await WebAssembly.instantiate(module, {
  goose,
  env: {
    gs_os_arg_count: () => 0n,
    gs_os_arg: () => { throw Error('unexpected argument read'); },
    gs_os_write_file: () => { throw Error('unexpected file write'); },
  },
});
const instance = instantiated.instance || instantiated;
memory.memory = instance.exports.memory;
memory.reserve = instance.exports['goose.reserve'];
instance.exports._start();
assert.equal(wasmOutput, native);

const targets = new Map();
const dom = { querySelector(selector) {
  if (!targets.has(selector)) targets.set(selector, { textContent: '', setAttribute() {}, removeAttribute() {}, remove() {} });
  return targets.get(selector);
} };
let effectOutput = '';
const effectWriteCounts = [];
let app;
app = await createSolid(
  new WebAssembly.Module(readFileSync(new URL('client.wasm', dir))),
  readFileSync(new URL('state.bin', dir)),
  {
    document: dom,
    writeStdout: bytes => {
      effectOutput += new TextDecoder().decode(bytes);
      if (app) effectWriteCounts.push(app.metrics.textWrites.length);
    },
    fetch: async url => new Response(new URL(url, 'http://127.0.0.1').pathname.split('/').pop()),
  },
);
assert(app.accepted);
assert.equal(app.metrics.copies, 1);
assert.equal(app.metrics.textWrites.length, 0);
assert.equal(app.tasks.trace.length, 0);
assert.equal(app.exports.pending(), 0n);
assert.deepEqual([0, 1, 2, 3].map(i => Number(app.exports.read(i))), [3, 14, 17, 70]);
const effects = effectOutput.trim().split('\n').filter(Boolean);
assert.deepEqual(effects, ['child=14', 'independent=70']);
app.exports.event(0);
await new Promise(resolve => setTimeout(resolve, 10));
for (let i = 0; i < 100 && (app.exports.status() === 1 || app.tasks.pending() !== 0); i++) await new Promise(resolve => setTimeout(resolve, 5));
assert.equal(app.exports.status(), 2);
assert.equal(app.tasks.pending(), 0);
assert.equal(app.exports.read(0), 4n);
assert.equal(app.exports.read(1), 18n);
assert.equal(app.exports.read(2), 17n);
assert.equal(app.exports.read(3), 70n);
assert(app.metrics.textWrites.some(write => write.id === 0 && write.text === '18'));
assert(!app.metrics.textWrites.some(write => write.id === 1));
assert(effectWriteCounts.some(count => count >= 1), 'DOM writes must precede the refresh effect');
app.dispose();

writeFileSync(process.env.GANDR_STATIC_RESULTS || new URL('../results/static-async-components-checks.json', import.meta.url), JSON.stringify({
  source: 'examples/async/StaticComponents.gsx',
  checks: [
    'native and Wasm owner fixtures produce identical static-composition results',
    'completed initial state resumes in Wasm without refetch or initial DOM writes',
    'initial effects run after the completed state is restored',
    'two static instances use distinct lifetimes and a coherent shared-input state image',
  ],
  fields: ['App.input', 'Child.pair', 'Independent.input', 'Independent.pair'],
  initialValues: [3, 14, 17, 70],
  nativeOutput: native.trim().split('\n'),
  effects,
}, null, 2) + '\n');
console.log('static async component Wasm execution checks passed');

import assert from 'node:assert/strict';
import {readFileSync, writeFileSync} from 'node:fs';
import {createGooseImports} from '../packages/browser/vendor/runtime.js';
import {createMemoryAccess} from '../packages/browser/vendor/memory.js';

const out = new URL('../build/dec23-release/B006/proof/', import.meta.url);
const expected = JSON.parse(readFileSync(new URL('expected.json', out), 'utf8'));
const state = {memory: null, memory64: false, reserve: null};
const memory = createMemoryAccess(state);
let stdout = '';
const imports = {goose: createGooseImports(memory, {
  writeStdout(bytes) { stdout += new TextDecoder().decode(bytes); },
  writeStderr(bytes) { throw Error(new TextDecoder().decode(bytes)); },
})};
const instance = new WebAssembly.Instance(new WebAssembly.Module(readFileSync(new URL('probe.wasm', out))), imports);
state.memory = instance.exports.memory;
state.reserve = instance.exports['goose.reserve'];
instance.exports._start();
writeFileSync(new URL('wasm-output.log', out), stdout);
const chunks = stdout.split('observation\n').slice(0, -1);
assert.equal(chunks.length, expected.counts.length);
assert.equal(stdout.split('\n').filter(line => line === 'selector').length, expected.selectorCalls);
chunks.forEach((chunk, index) => {
  assert.deepEqual([...chunk.matchAll(/count\d+=(-?\d+)/g)].map(match => Number(match[1])), expected.counts[index]);
  assert.deepEqual([...chunk.matchAll(/value\d+=(-?\d+)/g)].map(match => Number(match[1])), expected.values[index]);
});
console.log('PASS executed Wasm wrapped memo evaluation counts and opaque helper calls');

const frame = readFileSync(new URL('state.bin', out));
const clientState = {memory: null, memory64: false, reserve: null};
const clientMemory = createMemoryAccess(clientState);
let clientOutput = '';
const api = new WebAssembly.Instance(new WebAssembly.Module(readFileSync(new URL('client.wasm', out))), {
  goose: createGooseImports(clientMemory, {
    writeStdout(bytes) { clientOutput += new TextDecoder().decode(bytes); },
    writeStderr(bytes) { throw Error(new TextDecoder().decode(bytes)); },
  }),
  env: {
    host_copy_frame_v1(...args) {
      const destination = clientMemory.readSliceView(args);
      if (frame.length > destination.len) return 0n;
      destination.view.set(frame);
      return BigInt(frame.length);
    },
    host_text() {}, host_attribute() {}, host_property() {}, host_remove() {}, host_schedule_flush() {},
  },
}).exports;
clientState.memory = api.memory;
clientState.reserve = api['goose.reserve'];
api._start();
assert.equal(api.resume(), 1);
assert.equal(clientOutput, '');
const observeClient = index => {
  assert.deepEqual(expected.fields.map(field => Number(api.read(field))), expected.values[index]);
  assert.deepEqual(expected.counts[index].map((_, field) => Number(api.evaluations(field))), expected.counts[index]);
};
observeClient(0);
expected.steps.forEach((step, index) => { api.event(expected.events[step]); api.flush(); observeClient(index + 1); });
api.event(expected.events.useLeft);
api.event(expected.events.left);
api.flush();
observeClient(expected.counts.length - 1);
assert.equal(clientOutput.split('\n').filter(line => line === 'selector').length, expected.selectorCalls - 1);
api.dispose();
const previousOutput = clientOutput;
api.event(expected.events.right);
api.flush();
observeClient(expected.counts.length - 1);
assert.equal(clientOutput, previousOutput);
console.log('PASS generated client Wasm frame resume, queued switch, selected masks and disposal');

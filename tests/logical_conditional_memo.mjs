import assert from 'node:assert/strict';
import {readFileSync, writeFileSync} from 'node:fs';
import {join} from 'node:path';
import {createGooseImports} from '../packages/browser/vendor/runtime.js';
import {createMemoryAccess} from '../packages/browser/vendor/memory.js';

const out = process.env.GANDR_LOGICAL_CONDITIONAL_OUT || join(process.cwd(), 'build/logical-conditional-memo');
const plan = JSON.parse(readFileSync(join(out, 'expected.json'), 'utf8'));
const native = readFileSync(join(out, 'native-output.log'), 'utf8');
const decoder = new TextDecoder();
function load(file, extraEnv) {
  const state = {memory: null, memory64: false, reserve: null};
  const memory = createMemoryAccess(state);
  let stdout = '';
  const imports = {goose: createGooseImports(memory, {
    writeStdout(bytes) { stdout += decoder.decode(bytes); },
    writeStderr(bytes) { throw Error(decoder.decode(bytes)); },
  })};
  if (extraEnv) imports.env = extraEnv(memory);
  const api = new WebAssembly.Instance(new WebAssembly.Module(readFileSync(join(out, file))), imports).exports;
  state.memory = api.memory;
  state.reserve = api['goose.reserve'];
  api._start();
  return {api, output: () => stdout};
}
const probe = load('probe.wasm');
assert.equal(probe.output(), native, 'portable Wasm must match the native trace exactly');
writeFileSync(join(out, 'wasm-output.log'), probe.output());
assert.equal(plan.values.length, plan.steps.length + 2);
assert.equal(plan.counts.length, plan.values.length);
assert.equal(plan.selectorCalls.length, plan.values.length);
assert.equal(new Set(plan.fieldIds).size, plan.fieldIds.length);
assert.equal(plan.memoIds.length, plan.counts[0].length);
assert(plan.textBindings.length > 0);
const frame = readFileSync(join(out, 'state.bin'));
const nodes = new Map(plan.textBindings.map(({id}) => [String(id), {textContent: plan.initialTexts[String(id)]}]));
const callbacks = [];
const client = load('client.wasm', memory => ({
  host_copy_frame_v1(...args) {
    const destination = memory.readSliceView(args);
    assert(destination.len >= frame.length);
    destination.view.set(frame);
    return BigInt(frame.length);
  },
  host_text(id, ...args) {
    const node = nodes.get(String(id));
    assert(node, `unknown text binding ${id}`);
    node.textContent = memory.readSliceUtf8(args).text;
    callbacks.push({id: String(id), text: node.textContent});
  },
  host_attribute() { assert.fail('unexpected attribute update'); },
  host_property() { assert.fail('unexpected property update'); },
  host_class() { assert.fail('unexpected class update'); },
  host_remove() { callbacks.push({remove: true}); },
  host_schedule_flush() {},
}));
const api = client.api;
assert.equal(api.resume(), 1);
assert.equal(client.output(), '', 'resumption must not execute opaque helpers');
assert.deepEqual(callbacks, [], 'checked SSR resume must not rewrite text');
function observe(index) {
  assert.deepEqual(plan.fieldIds.map(id => Number(api.read(id))), plan.values[index], `fields at ${index}`);
  assert.deepEqual(plan.memoIds.map((_, i) => Number(api.evaluations(i))), plan.counts[index], `memo evaluation counts at ${index}`);
  const calls = client.output().split('\n').filter(line => line === 'selector').length;
  assert.equal(calls, plan.selectorCalls[index] - plan.selectorCalls[0], `opaque calls at ${index}`);
  for (const {id, field} of plan.textBindings) {
    const value = plan.values[index][plan.fieldIds.indexOf(field)];
    assert.notEqual(value, undefined);
    assert.equal(nodes.get(String(id)).textContent, (value ? 'true' : 'false'), `DOM binding ${id} at ${index}`);
  }
}
observe(0);
for (const [index, event] of plan.steps.entries()) {
  assert.notEqual(api.event(plan.events[event]), 0n);
  api.flush();
  observe(index + 1);
}
for (const event of plan.queued) assert.notEqual(api.event(plan.events[event]), 0n);
const beforeQueuedFlush = plan.steps.length;
observe(beforeQueuedFlush);
api.flush();
observe(plan.values.length - 1);
api.dispose();
const afterDispose = JSON.stringify({callbacks, nodes: [...nodes], stdout: client.output()});
assert.equal(api.event(plan.events.left), 0n);
api.flush();
assert.equal(JSON.stringify({callbacks, nodes: [...nodes], stdout: client.output()}), afterDispose);
console.log('PASS logical masks: native/O2 Wasm trace parity, SSR resume, exact values/evaluations/DOM, lazy nested RHS, untrack/prop/context/opaque guards, queued publication and disposal');

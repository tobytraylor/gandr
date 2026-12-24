import assert from 'node:assert/strict';
import {readFileSync} from 'node:fs';
import {createHash} from 'node:crypto';
import path from 'node:path';
import {createSolid} from '../packages/browser/solid-bridge.js';

const plan = JSON.parse(readFileSync(process.argv[2], 'utf8'));
const read = file => readFileSync(path.resolve(file));
const hash = bytes => createHash('sha256').update(bytes).digest('hex');
const metricArrays = metrics => Object.fromEntries(Object.entries(metrics).filter(([, value]) => Array.isArray(value)).map(([key, value]) => [key, JSON.parse(JSON.stringify(value))]));
const waitFor = async predicate => { for (let i = 0; i < 300; i++) { if (predicate()) return; await new Promise(resolve => setTimeout(resolve, 5)); } assert(predicate(), 'timed out waiting for generated publication'); };
const bodyBytes = body => { if (typeof body === 'string') return Buffer.from(body); if (body instanceof ArrayBuffer) return Buffer.from(body); if (ArrayBuffer.isView(body)) return Buffer.from(body.buffer, body.byteOffset, body.byteLength); throw Error(`unsupported generated request body ${Object.prototype.toString.call(body)}`); };
const assertArtifacts = () => {
  assert(plan.artifacts && Object.keys(plan.artifacts).length >= 4, 'complete artifact hash map required');
  for (const [file, expected] of Object.entries(plan.artifacts)) {
    assert.equal(typeof expected, 'string', `${file}: artifact hash`);
    assert.equal(hash(read(file)), expected, file);
  }
};
const assertTextMap = (nodes, expected, label) => { assert(expected && typeof expected === 'object' && !Array.isArray(expected), `${label}: text map required`); assert.deepEqual([...nodes.keys()].sort(), Object.keys(expected).map(String).sort(), `${label}: binding set`); for (const [id, value] of Object.entries(expected)) assert.equal(nodes.get(String(id)).textContent, String(value), `${label}: text ${id}`); };
const newApp = async () => {
  assert(Array.isArray(plan.textBindingIds) && plan.textBindingIds.length === 3, 'three record text bindings required');
  assert.deepEqual([...plan.textBindingIds].map(String).sort(), ['0', '1', '2'], 'exact text binding IDs required');
  assertTextMap(new Map(plan.textBindingIds.map(id => [String(id), {textContent: String(plan.initialTexts[String(id)]), setAttribute() {}, removeAttribute() {}, remove() {}}])), plan.initialTexts, 'SSR seed');
  const nodes = new Map(plan.textBindingIds.map(id => [String(id), {textContent: String(plan.initialTexts[String(id)]), setAttribute() {}, removeAttribute() {}, remove() {}}]));
  const document = {querySelector(selector) { const match = /^\[data-gs-text="([^\"]+)"\]$/.exec(selector); return match ? nodes.get(match[1]) || null : null; }};
  const pending = [];
  const app = await createSolid(new WebAssembly.Module(read(plan.appWasm)), read(plan.image), {document, fetch: (url, options) => new Promise(resolve => pending.push({url, options, resolve}))});
  assert(app.accepted); assert.equal(pending.length, 0, 'SSR resumption must not refetch');
  assert.equal(app.tasks.trace.length, 0);
  assert(Object.values(metricArrays(app.metrics)).every(values=>values.length===0), 'SSR resumption has no publication callbacks');
  assertTextMap(nodes, plan.initialTexts, 'initial'); assert.equal(Number(app.exports.read(plan.scalarFieldId)), plan.initialValue); return {app, nodes, pending};
};
const start = async instance => { instance.app.exports.event(plan.eventId); instance.app.exports.flush(); await waitFor(() => instance.pending.length === 1); assert.equal(instance.pending[0].url, plan.endpoint); assert.deepEqual(bodyBytes(instance.pending[0].options.body), read(plan.requestBodyPath)); return instance.pending.shift(); };
const settle = async (instance, request, responsePath, status) => {
  request.resolve(new Response(read(responsePath), {status: 200, headers: {'content-type': 'application/octet-stream'}}));
  await waitFor(() => Number(instance.app.exports.status()) === status && (status !== 2 || (Number(instance.app.exports.read(plan.scalarFieldId)) === plan.expectedValue && Object.entries(plan.expectedTexts).every(([id,text])=>instance.nodes.get(String(id)).textContent === text))));
};

assert(plan.appWasm && plan.image && plan.manifest && plan.endpoint && plan.requestBodyPath && plan.successResponsePath, 'complete round-trip plan required');
assert(Number.isInteger(plan.scalarFieldId) && plan.initialValue === 3, 'scalar seed contract required');
assert(Number.isInteger(plan.expectedValue) && plan.expectedValue === 4, 'success scalar contract required');
assert(Number.isInteger(plan.decodeError), 'native DECODE error constant required');
assert(plan.initialTexts && plan.expectedTexts && plan.initialTexts !== plan.expectedTexts, 'record text checkpoints required');
assert(Array.isArray(plan.malformed)); assert.deepEqual(plan.malformed.map(item=>item.name).sort(), ['bool','trailing','utf8'], 'three distinct malformed response variants required'); assertArtifacts();

let instance = await newApp();
const successRequest = await start(instance); assert.equal(Number(instance.app.exports.read(plan.scalarFieldId)), plan.initialValue); assertTextMap(instance.nodes, plan.initialTexts, 'pending');
await settle(instance, successRequest, plan.successResponsePath, 2); assert.equal(Number(instance.app.exports.read(plan.scalarFieldId)), plan.expectedValue); assertTextMap(instance.nodes, plan.expectedTexts, 'success'); instance.app.dispose();

for (const malformed of plan.malformed) {
  instance = await newApp(); const beforeValue = Number(instance.app.exports.read(plan.scalarFieldId)); const beforeTexts = new Map([...instance.nodes].map(([id, node]) => [id, node.textContent])); const beforeMetrics = metricArrays(instance.app.metrics);
  const badRequest = await start(instance); await settle(instance, badRequest, malformed.responsePath, 3);
  assert.equal(Number(instance.app.exports.error()), plan.decodeError, `${malformed.name}: wrong error kind`);
  assert.equal(Number(instance.app.exports.read(plan.scalarFieldId)), beforeValue, `${malformed.name}: scalar changed`); assert.deepEqual(new Map([...instance.nodes].map(([id, node]) => [id, node.textContent])), beforeTexts, `${malformed.name}: DOM changed`); assert.deepEqual(metricArrays(instance.app.metrics), beforeMetrics, `${malformed.name}: partial host writes`);
  instance.app.exports.event(plan.retryEventId); instance.app.exports.flush(); await waitFor(() => instance.pending.length === 1); assert.deepEqual(bodyBytes(instance.pending[0].options.body), read(plan.requestBodyPath), `${malformed.name}: retry bytes`); await settle(instance, instance.pending.shift(), plan.successResponsePath, 2); assert.equal(Number(instance.app.exports.read(plan.scalarFieldId)), plan.expectedValue, `${malformed.name}: retry value`); assertTextMap(instance.nodes, plan.expectedTexts, `${malformed.name}: retry`); instance.app.dispose();
}

instance = await newApp(); const lateRequest = await start(instance); const beforeDispose = new Map([...instance.nodes].map(([id, node]) => [id, node.textContent])); instance.app.dispose(); assert.equal(lateRequest.options.signal?.aborted, true, 'dispose must abort RPC'); const afterDisposeMetrics = metricArrays(instance.app.metrics); const afterDisposeTexts = new Map([...instance.nodes].map(([id, node]) => [id, node.textContent])); instance.app.exports.event(plan.eventId); instance.app.exports.flush(); lateRequest.resolve(new Response(read(plan.successResponsePath), {status: 200, headers: {'content-type': 'application/octet-stream'}})); await new Promise(resolve => setTimeout(resolve, 20)); assert.deepEqual(metricArrays(instance.app.metrics), afterDisposeMetrics, 'late response produced callbacks'); assert.deepEqual(new Map([...instance.nodes].map(([id, node]) => [id, node.textContent])), afterDisposeTexts, 'late response changed DOM'); assert.deepEqual(afterDisposeTexts, beforeDispose, 'dispose changed DOM');
console.log('PASS Profile -> Profile v5 round trip, malformed recovery and disposal suppression');
